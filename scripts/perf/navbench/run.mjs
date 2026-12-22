#!/usr/bin/env node
/* Runs harness.js in headless Chromium over the Chrome DevTools Protocol (#341, see README.md), as if it were pasted
 * into the console of a signed-in dashboard tab, for measuring without a visible browser.
 *
 *   node scripts/perf/navbench/run.mjs 'navbench.all()' 'navbench.qaTab()' cold
 *
 * Each argument is a harness call evaluated in the dashboard tab, or `cold` for a load without cache on each of the
 * stack's other origins. NAVBENCH_PROJECT picks the stack (default navbench); CHROME the Chromium or Chrome binary
 * (default: the newest Chromium in ~/.cache/ms-playwright). Every run starts the browser with a new profile, signs in
 * once with state/<project>/credentials.txt, prints each call's result, and saves them all to state/<project>/results/.
 * Needs Node 22 or newer (built-in WebSocket). */
/* eslint-disable no-console, no-await-in-loop */
import { spawn } from 'node:child_process';
import {
  existsSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const WINDOW = '1440,900';
const dir = dirname(fileURLToPath(import.meta.url));
const project = process.env.NAVBENCH_PROJECT || 'navbench';
const state = join(dir, 'state', project);
const calls = process.argv.slice(2);
if (!calls.length) {
  console.error(
    "Usage: node scripts/perf/navbench/run.mjs 'navbench.all()' ['navbench.qaTab()'] [cold]"
  );
  process.exit(1);
}
if (typeof WebSocket !== 'function')
  throw new Error('navbench run: Node 22 or newer is needed.');

const readEnv = file =>
  Object.fromEntries(
    readFileSync(join(state, file), 'utf8')
      .split('\n')
      .filter(line => line.includes('='))
      .map(line => [
        line.slice(0, line.indexOf('=')),
        line.slice(line.indexOf('=') + 1),
      ])
  );
const login = readEnv('credentials.txt');
const stack = readEnv('stack.env');
const harness = readFileSync(join(dir, 'harness.js'), 'utf8');

const newestPlaywrightChromium = () => {
  const root = join(homedir(), '.cache/ms-playwright');
  if (!existsSync(root)) return null;
  const [newest] = readdirSync(root)
    .filter(name => /^chromium-\d+$/.test(name))
    .sort((a, b) => Number(b.split('-')[1]) - Number(a.split('-')[1]));
  return newest && join(root, newest, 'chrome-linux64/chrome');
};
const chromePath = process.env.CHROME || newestPlaywrightChromium();
if (!chromePath || !existsSync(chromePath))
  throw new Error('navbench run: set CHROME to a Chromium or Chrome binary.');

const sleep = ms =>
  new Promise(resolve => {
    setTimeout(resolve, ms);
  });

const profile = mkdtempSync(join(tmpdir(), 'navbench-chrome-'));
const chrome = spawn(chromePath, [
  '--headless=new',
  '--remote-debugging-port=0',
  `--user-data-dir=${profile}`,
  `--window-size=${WINDOW}`,
  '--no-first-run',
  '--enable-precise-memory-info',
  'about:blank',
]);

// The DevTools Protocol over the browser's WebSocket: commands by id, events to the listeners.
const pending = new Map();
const listeners = [];
let nextId = 1;
let socket;
const send = (method, params = {}, sessionId = undefined) =>
  new Promise((resolve, reject) => {
    const id = nextId;
    nextId += 1;
    pending.set(id, { resolve, reject });
    socket.send(JSON.stringify({ id, method, params, sessionId }));
  });

const run = async () => {
  const url = await new Promise((resolve, reject) => {
    chrome.stderr.on('data', data => {
      const match = String(data).match(/ws:\/\/\S+/);
      if (match) resolve(match[0]);
    });
    chrome.on('exit', code =>
      reject(new Error(`navbench run: the browser exited (${code})`))
    );
  });
  socket = new WebSocket(url);
  await new Promise(resolve => {
    socket.addEventListener('open', resolve);
  });
  socket.addEventListener('message', event => {
    const message = JSON.parse(event.data);
    const request = pending.get(message.id);
    if (request) {
      pending.delete(message.id);
      if (message.error) request.reject(new Error(message.error.message));
      else request.resolve(message.result);
    } else if (message.method) {
      listeners.forEach(listener => listener(message));
    }
  });

  const { targetId } = await send('Target.createTarget', {
    url: 'about:blank',
  });
  const { sessionId } = await send('Target.attachToTarget', {
    targetId,
    flatten: true,
  });
  const page = (method, params) => send(method, params, sessionId);
  await page('Runtime.enable');
  listeners.push(({ method, params }) => {
    if (
      method === 'Runtime.consoleAPICalled' &&
      ['warning', 'error'].includes(params.type)
    )
      console.error(
        `[page ${params.type}]`,
        params.args.map(arg => arg.value ?? arg.description).join(' ')
      );
  });
  const evaluate = async expression => {
    const { result, exceptionDetails } = await page('Runtime.evaluate', {
      expression,
      awaitPromise: true,
      returnByValue: true,
    });
    if (exceptionDetails)
      throw new Error(
        exceptionDetails.exception?.description ?? exceptionDetails.text
      );
    return result.value;
  };
  // Waits until the page is complete and the check passes (a page in the middle of navigating is not), then lets its
  // first requests finish.
  const waitFor = async (check, what) => {
    for (let attempt = 0; attempt < 120; attempt += 1) {
      await sleep(500);
      const ready = await evaluate(
        `document.readyState === 'complete' && (${check})`
      ).catch(() => false);
      if (ready) {
        await sleep(3000);
        return;
      }
    }
    throw new Error(`navbench run: ${what} did not load`);
  };
  const open = async (target, check) => {
    await page('Page.navigate', { url: target });
    await waitFor(check, target);
  };
  const dashboard = `Boolean(document.querySelector('#app')?.__vue_app__) && location.pathname.startsWith('/app/accounts/') && document.querySelectorAll('a, button').length > 10`;

  await open(
    `${login.URL}/app/login`,
    "document.querySelector('input[type=password]')"
  );
  await evaluate(`(() => {
    const fill = (input, value) => {
      Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(input, value);
      input.dispatchEvent(new Event('input', { bubbles: true }));
    };
    fill(document.querySelector('input[type=email], input[type=text]'), ${JSON.stringify(login.EMAIL)});
    fill(document.querySelector('input[type=password]'), ${JSON.stringify(login.PASSWORD)});
    document.querySelector('button[type=submit]').click();
  })()`);
  await waitFor(dashboard, 'the dashboard after signing in');
  await evaluate(harness);
  const home = async () => {
    await open(`${login.URL}/app/`, dashboard);
    await evaluate(harness);
  };

  // One table per kind of row (timed legs, conversation legs, races, loads), without the request lists.
  const print = (title, value) => {
    console.log(title);
    const rows = (Array.isArray(value) ? value : [value]).map(
      ({ apis, ...row }) => row
    );
    Map.groupBy(rows, row =>
      Object.keys(row)
        .filter(key => row[key] !== undefined)
        .join()
    ).forEach(group => console.table(group));
  };

  const results = [];
  for (let index = 0; index < calls.length; index += 1) {
    const call = calls[index];
    if (call === 'cold') {
      const ports = [2, 3, 4].map(n => stack[`NAVBENCH_WEB_PORT_${n}`]);
      for (let port = 0; port < ports.length; port += 1) {
        await open(`http://127.0.0.1:${ports[port]}/app/`, dashboard);
        await evaluate(harness);
        const value = await evaluate('navbench.coldLoad()');
        results.push({ call: `cold ${ports[port]}`, value });
        print(`cold ${ports[port]}`, value);
      }
      await home();
    } else {
      const value = await evaluate(call);
      results.push({
        call,
        value,
        results: await evaluate('navbench.results'),
      });
      await evaluate('navbench.reset()');
      print(call, value);
    }
  }
  return results;
};

const startedAt = new Date().toISOString();
try {
  const results = await run();
  const folder = join(state, 'results');
  mkdirSync(folder, { recursive: true });
  const file = join(folder, `${startedAt.replace(/[:.]/g, '-')}.json`);
  writeFileSync(
    file,
    JSON.stringify(
      {
        image: stack.NAVBENCH_IMAGE,
        browser: chromePath,
        window: WINDOW,
        startedAt,
        finishedAt: new Date().toISOString(),
        results,
      },
      null,
      2
    )
  );
  console.log(`Saved ${file}`);
} finally {
  socket?.close();
  chrome.kill();
  await sleep(300);
  rmSync(profile, { recursive: true, force: true });
}
