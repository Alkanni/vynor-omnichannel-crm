# Navigation bench

A throwaway stack, fixed test data, and measuring scripts for timing dashboard navigation before and after a change
(issue #341, for the sub-issues of epic #336). Everything runs locally in Docker on `127.0.0.1`; nothing here is loaded
by the application or run in CI.

| File | What it does |
|---|---|
| `setup.sh` | One command: creates the stack for an image tag, prepares the database, and seeds it. |
| `compose.sh` | `docker compose` for one stack (logs, exec, down). |
| `docker-compose.yaml`, `Caddyfile` | Rails, Sidekiq, Postgres, Redis, and Caddy compressing with `encode zstd gzip` like `deploy/vynor/Caddyfile`. Rails and Sidekiq use the VPS process settings of `deploy/vynor/.env.example` (5 threads, 10 Sidekiq workers, `LOG_LEVEL=info`). |
| `seed.rb` | The bench data, the same on every empty database (`Random.new(42)`). |
| `harness.js` | Browser console harness: timed navigation scenarios and races with held responses. |
| `run.mjs` | Runs `harness.js` in headless Chromium, for measuring without a visible browser. |
| `rails_log_summary.py` | Server time, Views, ActiveRecord, and SQL queries per endpoint from the Rails log. |

## Data

| | |
|---|---|
| Account | `Navbench`, locale `id`, Bookings enabled |
| Users | `admin@navbench.test` (administrator) and `agent1`–`agent9@navbench.test`, all members of every inbox |
| Inboxes | 3 API inboxes `WhatsApp Cabang 1–3` and the website inbox `Website` |
| Contacts | 3,000 (`Pelanggan 1`–`3000`) |
| Conversations | 4,000: 800 open, 100 pending, 3,100 resolved; one in five without assignee |
| Messages | 65,165: 6–24 per conversation, and 800 in each of the first 5 open conversations |
| AI agent `CS Bench` | Linked to every inbox; 12 categories, 600 simple and 20 variable products with 3 variants each (680 listed rows); 500 bookings spread over two months back and ahead (318 confirmed, 101 rescheduled, 81 cancelled) |
| AI agent `QA Bench` | 1,544 Q&A (the size of the largest agent on the VPS, #337) and no products |

The epic #336 baseline was measured on an earlier seed with the same shape (64,077 messages; bookings 297/111/92).
Timestamps count back from the moment the seed runs, so the conversation list order and "today" in Bookings are
stable relative to that moment.

## Start a stack

Needs Docker with Compose v2, `openssl`, and `python3`. From the repository root:

```sh
scripts/perf/navbench/setup.sh main-d6c0d06
```

The argument is a tag of `ghcr.io/alkanni/vynor-omnichannel-crm` (`main-<sha7>` exists for every commit on `main`) or a
full image name. It takes about two minutes and ends by printing the seed's counts; two runs on empty databases print
the same counts. It takes five localhost ports from `NAVBENCH_PORT` (default 3351):

| Port | |
|---|---|
| 3351 | Rails directly (no compression) |
| 3352 | The dashboard through Caddy (`FRONTEND_URL`) |
| 3353–3355 | The same site on other origins, for loads without cache |

The admin login is in `state/<project>/credentials.txt` and the stack's secrets in `state/<project>/stack.env`, both
created by `setup.sh` with random values and ignored by git. Set `NAVBENCH_PROJECT` (default `navbench`) to keep several
stacks side by side, each with its own `NAVBENCH_PORT`, and pass the same `NAVBENCH_PROJECT` to `compose.sh`.

To compare two images on the same data, run `setup.sh` again on the stack with the other tag: it switches the image,
runs its migrations, and leaves the data alone. To compare them side by side instead, create two stacks.

## Run the scenarios

1. Open `http://127.0.0.1:3352`, sign in with the credentials file, and open Conversations. Use a Chromium-based
   browser and keep the tab visible and in front: background tabs throttle timers.
2. Paste the whole of `harness.js` into the DevTools console. Pasting it again replaces the previous copy.
3. Run a scenario and read its table:

| Command | Measures |
|---|---|
| `await navbench.all()` | Every scenario below except `qaTab` and `coldLoad`, then the summary (about a minute) |
| `await navbench.menus()` | Each menu to the next: Conversations → Contacts → Bookings → AI Agents → Reports → Conversations |
| `await navbench.backToConversations()` | Back to Conversations from Contacts, Bookings, and AI Agents in turn |
| `await navbench.openConversation()` | Conversations opened for the first time, and one opened again |
| `await navbench.bookingsToConversation()` | Back from Bookings to the conversation that was open |
| `await navbench.raceBookings()` | Holds the Cancel tab's response 1.5 s and clicks Booked meanwhile |
| `await navbench.raceProducts()` | Holds the products of `CS Bench` 2 s and goes straight to the products of `QA Bench` |
| `await navbench.qaTab()` | Opens the Q&A tab of `QA Bench`. **Before the #337 fix it freezes the tab for minutes.** |
| `await navbench.coldLoad()` | The load of the current tab (see below) |
| `navbench.summary()` | The table of every result so far; `navbench.reset()` clears them |

Each scenario takes options, e.g. `navbench.openConversation({ runs: 10 })` or `navbench.raceBookings({ holdMs: 3000 })`.
`openConversation` and `bookingsToConversation` always pick conversations not opened yet in this tab; reload the tab to
start over.

What the columns mean:

- `ms`: from the router navigation (what a sidebar link does) to the last DOM change or API response before the page
  stays quiet for 500 ms with no API request pending. `p50Ms`/`maxMs` summarise the runs of a leg.
- `readyMs` (conversation legs only): until the conversation is the selected one and its latest message is on the page.
  The rest of `ms` is the side panel and `update_last_seen`.
- `requests`: `/api/` responses during the leg; the raw rows in `navbench.results` list them in `apis`.
- `duplicates`: responses in the leg for a URL already requested in that leg.
- `longTasks`, `longestTaskMs`: main-thread tasks over 50 ms (Long Tasks API).
- Races: `reproduced` is true when the page ends up showing rows of the held, outdated response (`staleRowsShown`).
  Before #338 both races reproduce on this data.
- `qaTab` also reports `domNodes` and `heapMB`.

To save results, run `copy(navbench.json())` in the console and paste into a file under `state/<project>/`.

### Load without cache

Each of the ports 3353–3355 starts with an empty browser cache, IndexedDB, and localStorage; the sign-in cookie ignores
ports, so they are already signed in. Open `http://127.0.0.1:3353/app/accounts/1/dashboard` in a new tab, wait until the
page is complete, paste `harness.js`, and run `await navbench.coldLoad()`. It reports FCP, LCP, the load event, and the
JavaScript files with their bytes on the wire and decoded; `jsFromCache` above 0 means the origin was not cold. Each
origin gives one cold load per browser profile; for more, use a new profile or clear that origin's site data.

### Without a visible browser

`run.mjs` does the same in headless Chromium through the Chrome DevTools Protocol: it starts the browser with a new
profile, signs in once with the credentials file, evaluates `harness.js` as if pasted, and runs each argument as a
harness call. `cold` loads the dashboard on each of the three other origins, which are cold in every run:

```sh
node scripts/perf/navbench/run.mjs 'navbench.all()' 'navbench.qaTab()' cold
```

It prints a table per call and saves every result, with the image tag, to `state/<project>/results/<time>.json`. It
needs Node 22 or newer and a Chromium or Chrome binary in `CHROME`; without it, it takes the newest Chromium that
Playwright installed in `~/.cache/ms-playwright`. The window is 1440×900. Headless timings differ from a desktop browser,
so compare headless runs with headless runs only.

## Server timings

Every Rails request logs its total time, Views, ActiveRecord, and query count. Summarise the requests of the last
minutes per endpoint:

```sh
scripts/perf/navbench/compose.sh logs --no-log-prefix --since 10m rails | scripts/perf/navbench/rails_log_summary.py
```

Columns: requests, p50/max total ms, p50 Views and ActiveRecord ms, and p50/max SQL queries. Numeric path segments read
`:id`; `--all` also lists non-API requests. Start the time window right before a scenario to keep other traffic out.

## Comparing

- Compare the same scenario on the same stack and data, the image before the change against the image after it, with
  the browser and window size unchanged. Run each timed scenario at least 5 times and compare `p50Ms`; on localhost,
  differences of a few tens of milliseconds are within run-to-run noise.
- Request counts, duplicates, query counts, and race verdicts are exact and should match between runs of one image.
- The epic #336 baseline tables were measured on `main-d6c0d06` with an earlier script whose end points were not kept.
  For a before/after, run both images with this harness instead of comparing with those tables; the run of this harness
  on `main-d6c0d06` is recorded in #341.

## Measuring on the VPS

The harness also runs in the console of the production dashboard, but every navigation there acts as the signed-in
user. Keep it read-only:

- `menus`, `backToConversations`, and the two races only read. The dashboard itself saves UI settings (`PUT /profile`)
  during navigation.
- Opening a conversation marks it read for every agent (`update_last_seen`), so `openConversation` and
  `bookingsToConversation` are only for lists whose first conversations are already read.
- Do not run `qaTab` on an image before the #337 fix.
- For server timings, read the Started and Completed lines on the VPS without query strings, so search terms and tokens
  stay on the server, and pipe them into `rails_log_summary.py` locally:

  ```sh
  ssh <vps> "docker logs --since 1h vynor-pilot-rails-1 2>&1 | grep -E 'Started (GET|POST|PUT|PATCH|DELETE) \"/api/|Completed [0-9]+ ' | sed -E 's/\?[^\"]*\"/\"/; s/ for [0-9a-f.:]+ at .*$//'" \
    | scripts/perf/navbench/rails_log_summary.py
  ```

## Limitations

- Localhost has no network latency or bandwidth limit, one user, and no other load; the VPS adds about 40 ms per request
  from the office PC and real traffic. DevTools network throttling narrows the gap for loads.
- Navigation goes through `router.push`, not mouse clicks, and the end of a leg is a quiet page, not a visual check.
  Requests the app sends on a timer can land inside a leg.
- The data is synthetic: plain text messages, no attachments, and no conversations without messages.
- Timings depend on the host and browser; compare only runs made on the same machine. Other work on the host (builds,
  test suites, another stack's seed) slows every leg: check that `uptime` shows a low load before a run, and give
  Sidekiq a minute after `setup.sh` to finish the jobs the seed queued.

## Clean up

```sh
scripts/perf/navbench/compose.sh down -v
rm -r scripts/perf/navbench/state/navbench
```

`down -v` removes the containers and the database and storage volumes; the state folder holds the stack's secrets and
login. The pulled images stay until `docker image rm`.
