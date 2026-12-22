/* Navigation bench harness (#341, see README.md).
 *
 * Paste this whole file into the DevTools console of a signed-in dashboard tab (Chromium), then run one scenario at a
 * time, e.g. `await navbench.backToConversations()`, and read `navbench.summary()`. Scenarios drive the app's own Vue
 * router (what a sidebar link does), so they time the app, not mouse travel.
 *
 * A leg is timed from the navigation to the last DOM change or API response before the page stays quiet for QUIET_MS
 * with no API request pending. Its requests are the /api/ responses during the leg; duplicates are repeats of the same
 * URL in that leg. Long tasks come from the Long Tasks API. Keep the tab visible: hidden tabs throttle timers. */
/* eslint-disable no-console */
(() => {
  const QUIET_MS = 500;
  const TIMEOUT_MS = 30_000;
  const QA_TIMEOUT_MS = 15 * 60_000;

  // eslint-disable-next-line no-underscore-dangle
  const vueApp = document.querySelector('#app')?.__vue_app__;
  if (!vueApp)
    throw new Error(
      'navbench: open a signed-in dashboard page (/app/...) first.'
    );
  const {
    $router: router,
    $store: store,
    $t: t,
  } = vueApp.config.globalProperties;
  const { axios } = window;
  window.navbench?.dispose();

  const state = {
    pending: 0,
    lastActivity: performance.now(),
    holds: [],
    responses: [],
    longTasks: [],
    resources: [],
    results: [],
  };
  // The running leg's content check (see leg) and when it first passed.
  const readiness = { check: null, at: null };
  const checkReady = () => {
    if (readiness.check && readiness.at === null && readiness.check())
      readiness.at = performance.now();
  };
  const touch = () => {
    state.lastActivity = performance.now();
    checkReady();
  };
  const sleep = ms =>
    new Promise(resolve => {
      setTimeout(resolve, ms);
    });
  const median = values => {
    const sorted = [...values].sort((a, b) => a - b);
    const middle = Math.floor(sorted.length / 2);
    return sorted.length % 2
      ? sorted[middle]
      : Math.round((sorted[middle - 1] + sorted[middle]) / 2);
  };
  const apiPath = url =>
    new URL(url, window.location.origin).pathname.replace(
      /\/\d+(?=\/|$)/g,
      '/:id'
    );

  performance.setResourceTimingBufferSize(10_000);
  const mutations = new MutationObserver(touch);
  mutations.observe(document.body, {
    childList: true,
    subtree: true,
    characterData: true,
  });
  const longTasks = new PerformanceObserver(list =>
    state.longTasks.push(...list.getEntries())
  );
  longTasks.observe({ type: 'longtask' });
  const resources = new PerformanceObserver(list => {
    state.resources.push(...list.getEntries());
    touch();
  });
  resources.observe({ type: 'resource' });

  // Every API request counts as pending until the app receives its response; a matching hold delays that by its ms.
  // Requests already on their way when the harness was pasted were never counted, so they are left alone.
  const deliver = async config => {
    const url = axios.getUri(config);
    if (!config.navbenchTracked) return { url, held: false };
    const hold = state.holds.find(candidate => candidate.test(url));
    if (hold) {
      state.holds.splice(state.holds.indexOf(hold), 1);
      await sleep(hold.ms);
    }
    state.pending -= 1;
    touch();
    return { url, held: Boolean(hold) };
  };
  const requestInterceptor = axios.interceptors.request.use(config => {
    state.pending += 1;
    touch();
    config.navbenchTracked = true;
    return config;
  });
  const responseInterceptor = axios.interceptors.response.use(
    async response => {
      const { url, held } = await deliver(response.config);
      state.responses.push({
        url,
        held,
        data: response.data,
        at: performance.now(),
      });
      return response;
    },
    async error => {
      if (error.config) await deliver(error.config);
      throw error;
    }
  );

  // The quiet time counts from the call at the earliest: a navigation resolves before the page renders or requests.
  const settle = (timeoutMs = TIMEOUT_MS) =>
    new Promise((resolve, reject) => {
      const startedAt = performance.now();
      const check = () => {
        const now = performance.now();
        if (
          state.pending === 0 &&
          now - Math.max(state.lastActivity, startedAt) >= QUIET_MS
        )
          resolve(state.lastActivity);
        else if (now - startedAt > timeoutMs)
          reject(
            new Error(`navbench: the page was not quiet within ${timeoutMs} ms`)
          );
        else setTimeout(check, 50);
      };
      check();
    });

  const accountPath = path =>
    `/app/accounts/${router.currentRoute.value.params.accountId}/${path}`;
  // Navigates without recording, for the starting point of a leg.
  const visit = async path => {
    await router.push(accountPath(path));
    await settle();
  };

  // ready, when given, is a check of the content the leg is for; readyMs is when it first passed after the navigation.
  const leg = async (
    scenario,
    label,
    action,
    { timeoutMs = TIMEOUT_MS, ready } = {}
  ) => {
    await settle(timeoutMs);
    if (document.visibilityState !== 'visible')
      console.warn('navbench: the tab is hidden, so timers are throttled.');
    const from = performance.now();
    state.lastActivity = from;
    const firstResource = state.resources.length;
    const firstLongTask = state.longTasks.length;
    Object.assign(readiness, { check: ready ?? null, at: null });
    await action();
    checkReady();
    const end = await settle(timeoutMs);
    readiness.check = null;
    const apis = state.resources
      .slice(firstResource)
      .filter(entry => entry.startTime >= from && entry.name.includes('/api/'));
    const tasks = state.longTasks
      .slice(firstLongTask)
      .filter(entry => entry.startTime >= from);
    const row = {
      scenario,
      leg: label,
      ...(ready && {
        readyMs: readiness.at === null ? null : Math.round(readiness.at - from),
      }),
      ms: Math.round(end - from),
      requests: apis.length,
      duplicates: apis.length - new Set(apis.map(entry => entry.name)).size,
      longTasks: tasks.length,
      longestTaskMs: Math.round(
        Math.max(0, ...tasks.map(task => task.duration))
      ),
      hidden: document.visibilityState !== 'visible',
      apis: apis.map(entry => apiPath(entry.name)).join(' '),
    };
    state.results.push(row);
    return row;
  };

  // Results per scenario and leg; races, the Q&A tab, and loads are listed run by run.
  const summary = scenario => {
    const rows = state.results.filter(
      row => !scenario || row.scenario === scenario
    );
    const groups = Map.groupBy(rows, row => `${row.scenario}\u0000${row.leg}`);
    const table = [...groups.values()].flatMap(group => {
      const [first] = group;
      if ('reproduced' in first || 'domNodes' in first || !('ms' in first))
        return group.map(row => ({ ...row, apis: undefined }));
      const ready = group.map(row => row.readyMs).filter(ms => ms != null);
      return {
        scenario: first.scenario,
        leg: first.leg,
        runs: group.length,
        ...(ready.length && {
          readyP50Ms: median(ready),
          readyMaxMs: Math.max(...ready),
        }),
        p50Ms: median(group.map(row => row.ms)),
        maxMs: Math.max(...group.map(row => row.ms)),
        requestsP50: median(group.map(row => row.requests)),
        requestsMax: Math.max(...group.map(row => row.requests)),
        duplicatesMax: Math.max(...group.map(row => row.duplicates)),
        longTasksMax: Math.max(...group.map(row => row.longTasks)),
        longestTaskMs: Math.max(...group.map(row => row.longestTaskMs)),
        hidden: group.some(row => row.hidden),
      };
    });
    console.table(table);
    return table;
  };

  const MENUS = [
    ['Conversations', 'dashboard'],
    ['Contacts', 'contacts'],
    ['Bookings', 'bookings'],
    ['AI Agents', 'ai-agents'],
    ['Reports', 'reports/overview'],
  ];
  const go = path => () => router.push(accountPath(path));

  // Every menu to the next, in a circle that starts and ends at Conversations.
  const menus = async ({ runs = 3 } = {}) => {
    await visit('dashboard');
    for (let run = 0; run < runs; run += 1) {
      for (let index = 0; index < MENUS.length; index += 1) {
        const [fromLabel] = MENUS[index];
        const [toLabel, toPath] = MENUS[(index + 1) % MENUS.length];
        // eslint-disable-next-line no-await-in-loop
        await leg('menus', `${fromLabel} → ${toLabel}`, go(toPath));
      }
    }
    return summary('menus');
  };

  // Back to Conversations from Contacts, Bookings, and AI Agents in turn.
  const backToConversations = async ({ runs = 6 } = {}) => {
    const others = MENUS.slice(1, 4);
    for (let run = 0; run < runs; run += 1) {
      // eslint-disable-next-line no-await-in-loop
      await visit(others[run % others.length][1]);
      // eslint-disable-next-line no-await-in-loop
      await leg(
        'back to Conversations',
        'other menu → Conversations',
        go('dashboard')
      );
    }
    return summary('back to Conversations');
  };

  // Conversations not opened yet by earlier calls in this tab, in list order.
  let opened = 0;
  const unopenedConversations = async count => {
    await visit('dashboard');
    const ids = store.getters.getAllConversations
      .map(conversation => conversation.id)
      .slice(opened, opened + count);
    if (ids.length < count)
      throw new Error(
        'navbench: not enough conversations in the list; reload the tab.'
      );
    opened += count;
    return ids;
  };

  // Opens a conversation; it is ready once it is the selected one and its latest message is on the page.
  const conversationLeg = (scenario, label, id) =>
    leg(scenario, label, go(`conversations/${id}`), {
      ready: () => {
        const chat = store.getters.getSelectedChat;
        const latest = chat?.id === id && chat.messages?.at(-1);
        return Boolean(
          latest && document.querySelector(`[data-message-id="${latest.id}"]`)
        );
      },
    });

  // Each run opens two conversations for the first time, then the first one again.
  const openConversation = async ({ runs = 5 } = {}) => {
    const ids = await unopenedConversations(runs * 2);
    for (let run = 0; run < runs; run += 1) {
      const [first, second] = ids.slice(run * 2, run * 2 + 2);
      // eslint-disable-next-line no-await-in-loop
      await conversationLeg('open conversation', 'first open', first);
      // eslint-disable-next-line no-await-in-loop
      await conversationLeg('open conversation', 'first open', second);
      // eslint-disable-next-line no-await-in-loop
      await conversationLeg('open conversation', 'reopen', first);
    }
    return summary('open conversation');
  };

  // Back to the conversation that was open before going to Bookings.
  const bookingsToConversation = async ({ runs = 3 } = {}) => {
    const [id] = await unopenedConversations(1);
    await visit(`conversations/${id}`);
    for (let run = 0; run < runs; run += 1) {
      // eslint-disable-next-line no-await-in-loop
      await visit('bookings');
      // eslint-disable-next-line no-await-in-loop
      await conversationLeg(
        'Bookings → conversation',
        'Bookings → open conversation',
        id
      );
    }
    return summary('Bookings → conversation');
  };

  // Which names of the held (stale) response, absent from the other responses, the page shows. A name must not run on
  // into more digits, so "Produk 1" is not found in "Produk 12".
  const staleNamesShown = (held, others, field) => {
    const fresh = new Set(
      others.flatMap(response => response.data.payload.map(item => item[field]))
    );
    const stale = held.data.payload
      .map(item => item[field])
      .filter(name => !fresh.has(name));
    const text = document.body.innerText;
    const escape = name => name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    return stale.filter(name =>
      new RegExp(`(^|\\D)${escape(name)}(\\D|$)`).test(text)
    );
  };

  // Holds the first response matching hold for holdMs, runs start then (after 150 ms) switchTo, and checks whether the
  // page ends up showing rows of the held response.
  const race = async ({
    scenario,
    label,
    hold,
    holdMs,
    start,
    switchTo,
    freshUrl,
    field,
  }) => {
    const firstResponse = state.responses.length;
    state.holds.push({ test: url => hold.test(url), ms: holdMs });
    const row = await leg(scenario, label, async () => {
      await start();
      await sleep(150);
      await switchTo();
    });
    const responses = state.responses.slice(firstResponse);
    const held = responses.find(response => response.held);
    if (!held) throw new Error(`navbench: no response matched ${hold}`);
    const fresh = responses.filter(
      response => !response.held && freshUrl.test(response.url)
    );
    const shown = staleNamesShown(held, fresh, field);
    Object.assign(row, {
      reproduced: shown.length > 0,
      staleRowsShown: shown.length,
      freshResponses: fresh.length,
    });
    return row;
  };

  // A tab of a TabBar, by the i18n key of its label in the page's language.
  const tabButton = label => {
    // eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys
    const text = t(label);
    const button = [...document.querySelectorAll('button')].find(
      candidate =>
        candidate.textContent.trim().replace(/\s*\(\d+\)$/, '') === text &&
        candidate.parentElement.querySelectorAll(':scope > button').length > 2
    );
    if (!button) throw new Error(`navbench: no tab "${text}"`);
    return button;
  };

  // Booked shown after the Cancel tab's response arrived late: reproduced when the Booked tab lists cancelled bookings.
  const raceBookings = async ({ holdMs = 1500 } = {}) => {
    await visit('bookings');
    return race({
      scenario: 'race Bookings',
      label: `Cancel held ${holdMs} ms, then Booked`,
      hold: /\/bookings\?.*status=cancelled/,
      holdMs,
      start: () => tabButton('BOOKINGS.STATUS.CANCELLED').click(),
      switchTo: () => tabButton('BOOKINGS.STATUS.CONFIRMED').click(),
      freshUrl: /\/bookings\?.*status=confirmed/,
      field: 'customer_name',
    });
  };

  const agentId = async name => {
    const { data } = await axios.get(
      `/api/v1/accounts/${router.currentRoute.value.params.accountId}/ai_agents`
    );
    const agent = data.payload.find(candidate => candidate.name === name);
    if (!agent) throw new Error(`navbench: no AI agent named ${name}`);
    return agent.id;
  };

  // Products of agent `from` held, then straight to agent `to` (no products): reproduced when `to` lists `from`'s products.
  const raceProducts = async ({
    from = 'CS Bench',
    to = 'QA Bench',
    holdMs = 2000,
  } = {}) => {
    const [fromId, toId] = [await agentId(from), await agentId(to)];
    await visit('ai-agents');
    return race({
      scenario: 'race AI agent switch',
      label: `${from} products held ${holdMs} ms, then ${to} products`,
      hold: new RegExp(`/ai_agents/${fromId}/products(\\?|$)`),
      holdMs,
      start: go(`ai-agents/${fromId}/knowledge-sources/products`),
      switchTo: go(`ai-agents/${toId}/knowledge-sources/products`),
      freshUrl: new RegExp(`/ai_agents/${toId}/products(\\?|$)`),
      field: 'name',
    });
  };

  // The Q&A tab of an agent with many Q&A (#337). Before the #337 fix it freezes the tab for minutes: run it on purpose.
  const qaTab = async ({ agent = 'QA Bench' } = {}) => {
    const id = await agentId(agent);
    await visit(`ai-agents/${id}/knowledge-sources/text`);
    const row = await leg(
      'Q&A tab',
      `${agent}: Text → Q&A`,
      go(`ai-agents/${id}/knowledge-sources/qa`),
      { timeoutMs: QA_TIMEOUT_MS }
    );
    Object.assign(row, {
      domNodes: document.getElementsByTagName('*').length,
      heapMB: performance.memory
        ? Math.round(performance.memory.usedJSHeapSize / 1e6)
        : null,
    });
    return row;
  };

  // This tab's own load: run right after opening the dashboard on an origin this browser has not loaded before.
  const coldLoad = async () => {
    const entries = performance.getEntriesByType('resource');
    const scripts = entries.filter(entry =>
      /\.js(\?|$)/.test(new URL(entry.name).pathname)
    );
    const lcp = await new Promise(resolve => {
      new PerformanceObserver(list =>
        resolve(list.getEntries().at(-1).startTime)
      ).observe({ type: 'largest-contentful-paint', buffered: true });
      setTimeout(() => resolve(null), 1000);
    });
    const [navigation] = performance.getEntriesByType('navigation');
    const row = {
      scenario: 'load without cache',
      leg: window.location.origin,
      fcpMs: Math.round(
        performance.getEntriesByName('first-contentful-paint')[0]?.startTime ??
          NaN
      ),
      lcpMs: lcp && Math.round(lcp),
      loadMs: Math.round(navigation.loadEventEnd),
      jsFiles: scripts.length,
      jsFromCache: scripts.filter(entry => entry.transferSize === 0).length,
      jsWireKB: Math.round(
        scripts.reduce((sum, entry) => sum + entry.transferSize, 0) / 1024
      ),
      jsDecodedKB: Math.round(
        scripts.reduce((sum, entry) => sum + entry.decodedBodySize, 0) / 1024
      ),
      requests: entries.length,
      hidden: document.visibilityState !== 'visible',
    };
    state.results.push(row);
    return row;
  };

  const all = async ({ runs = 5 } = {}) => {
    await menus({ runs: 2 });
    await backToConversations({ runs });
    await openConversation({ runs });
    await bookingsToConversation({ runs: 3 });
    await raceBookings();
    await raceProducts();
    return summary();
  };

  const dispose = () => {
    axios.interceptors.request.eject(requestInterceptor);
    axios.interceptors.response.eject(responseInterceptor);
    [mutations, longTasks, resources].forEach(observer =>
      observer.disconnect()
    );
  };

  window.navbench = {
    all,
    menus,
    backToConversations,
    openConversation,
    bookingsToConversation,
    raceBookings,
    raceProducts,
    qaTab,
    coldLoad,
    summary,
    results: state.results,
    json: () => JSON.stringify(state.results, null, 2),
    reset: () => state.results.splice(0),
    dispose,
  };
  console.log(
    'navbench ready: await navbench.all(), then navbench.summary(); see scripts/perf/navbench/README.md.'
  );
})();
