# Runtime topology and C4 decomposition

## C4 level 2: runtime containers

![Containers](diagrams/c4-containers.svg)

[Editable source](diagrams/c4-containers.mmd). “Container” means a running application/data store in C4, not necessarily a Docker container. The browser Vue dashboard/widget and Rails-served portal have different delivery surfaces. Rails web and Sidekiq load the same application/domain code. PostgreSQL persists business records; Redis supports queues, ActionCable and operational coordination. ActiveStorage can use local disk or a configured object store.

Evidence: [Procfile](../../Procfile), [Procfile.dev](../../Procfile.dev), [application config](../../config/application.rb), [Sidekiq](../../config/sidekiq.yml), [ActionCable](../../config/cable.yml), [storage](../../config/storage.yml), [Gemfile](../../Gemfile), [package](../../package.json).

## C4 level 3: components inside the application

![Messaging components](diagrams/c4-messaging.svg)

[Editable source](diagrams/c4-messaging.mmd). REST controllers and webhook/mail handlers enter different paths. Builders/services normalize commands and data. Model callbacks dispatch events and schedule delivery; synchronous and asynchronous listeners have different execution contexts. Do not infer transactional ordering between all background effects.

![AI and business components](diagrams/c4-ai-business.svg)

[Editable source](diagrams/c4-ai-business.mmd). The two diagrams decompose the busiest application areas; supporting domains and their components are cataloged in [domains](domains.md) and [code map](code-map.md), not implied to be independent services.

![Supporting components](diagrams/c4-supporting.svg)

[Editable source](diagrams/c4-supporting.mmd). Cross-cutting identity/configuration and supporting content, search, reporting, import, notification and integration components share the Rails runtime.

## Frontend composition

Vue entrypoints deliver dashboard, widget, SDK, portal, authentication and super-admin assets. Dashboard routing lives under `app/javascript/dashboard/routes`; API wrappers under `dashboard/api`; state is split between Vuex `store` and Pinia `stores`. ActionCable updates feed frontend state after server events. `components-next/` is the development target for message bubbles. Brand-aware labels use the shared branding composable. The dashboard and login entrypoints bundle only English messages; [`dashboard/i18n`](../../app/javascript/dashboard/i18n/index.js) loads any other language as its own chunk before switching to it, and the dashboard holds its first render until the user's or account's language is applied (#339). Route metadata/feature flags control exposure, while backend policies remain authoritative. Locale and UI presence are not proof of a backend implementation.

Navigation state (#338): the conversation list stays in the Vuex store when the user leaves Conversations, and ActionCable keeps updating it. A return with the same filters, folder and advanced filters shows it at once and replaces it with its first page in the background, keeping the open conversation's loaded messages ([ChatList](../../app/javascript/dashboard/components/ChatList.vue)). Other filters reload it from scratch, and a websocket reconnect away from the conversation screens empties it ([ReconnectService](../../app/javascript/dashboard/helper/ReconnectService.js)). Agents, portals and dashboard apps load once per page load. Bookings, Products and Promotions keep their filters, search and page in the URL query ([useFiltersQuery](../../app/javascript/dashboard/composables/useFiltersQuery.js)). Those pages, the other knowledge pages, the knowledge stats and Integrations cancel a superseded list request with `useAbortableRequest`, so a late response, including one for another AI agent, never replaces the current list. The AI agent detail page loads the agent on open and on each return to General, which asks before leaving unsaved changes. It shows "not found" only for a 404 (the aiAgents store's `show` keeps the axios error for that) and a retryable error otherwise; a failed refresh keeps the agent shown and says the details may be out of date (#365).

Inbox members (#358): Update on the inbox Collaborators page sends the whole member list, and [the inbox members controller](../../app/controllers/api/v1/accounts/inbox_members_controller.rb) removes every member missing from it. The [page](../../app/javascript/dashboard/routes/dashboard/settings/inbox/settingsPage/CollaboratorsPage.vue) therefore clears its list on each fetch, keeps only the latest fetch through `useAbortableRequest`, shows an error when the fetch fails, and disables Update until the open inbox's list has loaded.

Conversation actions (#359): the store actions that assign an agent, team or priority, change the status, or mute a conversation ([actions](../../app/javascript/dashboard/store/modules/conversations/actions.js)) reject when the API refuses the change. Their callers show the success message only after the server accepts it; on a rejection they show an error and restore the assignee, team or priority they had set optimistically. Store state for status and mute changes only after a successful response.

Notifications (#361): the inbox actions that read, unread, snooze or delete notifications ([actions](../../app/javascript/dashboard/store/modules/notifications/actions.js)) reject when the API refuses them, and the inbox views then show an error instead of a success message. Deleting one notification lowers the unread badge count only when the stored record was unread; ActionCable `notification.deleted` events still set the count the server sends.
UI settings (#362): `updateUISettings` applies the change locally first and ignores a failed save, which suits background preferences such as sidebar state. A page that reports the result uses `saveUISettings` ([auth store](../../app/javascript/dashboard/store/modules/auth.js)), which changes the settings only after the server saves them and rejects otherwise; the profile send hotkey uses it.

Widget failures (#363): starting a conversation from the pre-chat form, saving a contact or a message response (email, form, CSAT) reject on API errors, and the widget shows an alert in its banner. When the SDK's set or delete of contact or conversation custom attributes or labels fails on an active conversation, the widget posts an `error` event to the host page with a distinct `errorType` (as `setUser` does), carrying only the server's error body or message.

Conversation history (#387): when the history of a conversation fails to load on open, or the message sync after a websocket reconnect fails ([actions](../../app/javascript/dashboard/store/modules/conversations/actions.js)), the conversation is flagged (`historyLoadFailed`, `messageSyncFailed`, kept across list refreshes of the open conversation) and [MessagesView](../../app/javascript/dashboard/components/widgets/conversation/MessagesView.vue) shows a banner with Reload instead of an endless spinner; background sync shows no alert. A failed sync keeps its marker, so the next disconnect does not move it past the missed messages; the widget keeps its sync marker the same way until a sync succeeds. Marking a conversation read or unread from the card context menu, and loading earlier messages on scroll in the dashboard or the widget, show an error; a scroll load is retried after scrolling away from the top. Read receipts sent in the background stay silent.

CSAT report (#389): a failed metrics or responses request in the [csat store](../../app/javascript/dashboard/store/modules/csat.js) resets that part (metrics to zero, rows to none) and sets `hasMetricsError` or `hasResponsesError`, so numbers from the previous filter never pass for the new one. [CsatResponses](../../app/javascript/dashboard/routes/dashboard/settings/reports/CsatResponses.vue) shows a load error with Try again in place of the metric cards or the table, and awaits the CSV download so a failed download shows its alert. The download always asks the server for the current filters.

## Events, jobs and operational dependencies

[SyncDispatcher](../../app/dispatchers/sync_dispatcher.rb) publishes to ActionCableListener and AgentBotListener in-process. [AsyncDispatcher](../../app/dispatchers/async_dispatcher.rb) enqueues EventDispatcherJob and supplies AI, automation, campaigns, CSAT, hooks, notification, participation, unread counts, reporting and webhook listeners. A synchronous listener may itself enqueue further work (for example a broadcast), so “sync” describes listener invocation, not guaranteed immediate client delivery.

Sidekiq queues are ordered in `config/sidekiq.yml`: critical/high precede lower queues. Reply delivery and AI reply jobs use high; knowledge processing/indexing and campaign trigger jobs use low. Defaults in the file include concurrency 10 and max retries 3, but jobs can override retry policies and environment values can override concurrency. On stop, Sidekiq waits up to its `:timeout:` of 25 seconds for running jobs, then puts the unfinished ones back in Redis; a process killed before that loses its running jobs, because the open-source fetch keeps no in-progress copy. The Sidekiq initializer sets `poll_interval_average` to 1, so each process checks scheduled jobs and retries every 0.5–1.5 seconds instead of an interval scaled by the processes registered in Redis. `config/schedule.yml` declares periodic maintenance, reporting, assignment and cleanup. The ActiveRecord pool of each process is twice its thread count (`SIDEKIQ_CONCURRENCY` in Sidekiq, `RAILS_MAX_THREADS` elsewhere; `config/database.yml`), so the second thread an AI reply starts for knowledge retrieval (#308) finds a connection even when every job thread holds one; connections open only when used. These defaults are not measured throughput or a production SLA.

| Dependency | Responsibility | Configuration / evidence | Runtime certainty |
|---|---|---|---|
| PostgreSQL | Accounts, conversation history, catalog, bookings, knowledge chunks | schema, database.yml; vector/pg_trgm extensions | Required by source; production size unknown |
| Redis | Sidekiq, cable, presence, locks, AI coordination | cable.yml, Redis::Alfred, Sidekiq initializers | Required paths; topology/HA unknown |
| ActiveStorage | Attachments, source files, product images | storage.yml; Disk/S3/GCS/Azure/S3-compatible choices | Selected provider unknown |
| LLM / embedding gateway | AI scope/reply/watcher calls and optional embeddings | AiAgents::LlmClient; installation config | Provider/model/availability unknown |
| Web search | External evidence for eligible strict-agent turns | WebSearch/provider classes: Exa, Tavily, Brave, Perplexity | Optional and configured; no live request made |
| Channel APIs | Message ingress/egress and status | channel models, webhook controllers, send services | Enabled channels unknown |
| Mail / push / outbound webhook | Notification and integration effects | mailers/jobs/integration registry | Credential-dependent |
| Google Sheets | AI-triggered row writes | GoogleSheetsClient / AppendSheetRowJob | Optional; failure and credentials require operational follow-up |

## Hosting and observability

![VYNOR deployment kit](diagrams/deployment-vynor.svg)

[Editable deployment view](diagrams/deployment-vynor.mmd). The [VYNOR compose kit](../../deploy/vynor/docker-compose.yaml) runs Caddy in front of Rails, with Rails and Sidekiq sharing the configured VYNOR image and local attachment volume. Sidekiq gets a 40-second `stop_grace_period`, so a restart lets it finish or requeue running jobs instead of Docker killing it after the default 10 seconds. It provisions PostgreSQL with pgvector and Redis on the compose network. The [publish workflow](../../.github/workflows/publish_vynor_image.yml) builds the image for `linux/amd64`, checks its embedded commit and pushes to GHCR on `main` or manual dispatch. A current `main` build publishes both its commit tag and `latest`. Follow the [deployment runbook](../../deploy/vynor/README.md) for install/upgrade and health checks. Actual VPS state is UNKNOWN.

The [install preset](../../deploy/vynor/preset/README.md) transfers selected settings, features, labels, canned responses, AI agents, knowledge and catalog content. [Rake tasks](../../lib/tasks/vynor_preset.rake) expose export/import. Import refuses an existing agent with the same name, writes in one database transaction and indexes imported knowledge after commit. Inboxes, credentials and operational customer records are outside the preset contract.

For performance comparisons, the [navigation bench](../../scripts/perf/navbench/README.md) runs a published image the same way (Caddy compressing in front of Rails and Sidekiq with the kit's process settings) on localhost ports, with fixed synthetic data and a browser console harness that also runs in headless Chromium (#341). It is developer tooling: the application never loads it, CI does not run it, and its numbers come from one local machine.

The [CE workflow](../../.github/workflows/run_foss_spec.yml) runs on GitHub-hosted runners. Its docs-only filter skips heavy checks for eligible changes and preserves required check results. On PRs and main pushes, Brakeman fails on any warning not triaged with a note in [brakeman.ignore](../../config/brakeman.ignore), and the dependency audit compares lockfiles and fails for new advisories introduced by the change. Backend tests run with test-only Active Record encryption keys, as production sets them, so MFA and encrypted-credential specs run instead of being skipped. The [daily audit](../../.github/workflows/security_audit.yml) checks the full `main` Gemfile lock and the production JavaScript dependencies at high severity (`pnpm audit --prod`, with accepted advisories in `pnpm.auditConfig.ignoreGhsas`).

ReplyTrace provides status, retrieved references, policy version, latency and token fields; RequestRecorder/RequestLog can store request inputs, step outputs and content. [Request-log cleanup](../../app/jobs/ai_agents/remove_old_request_logs_job.rb) is scheduled; settings determine actual retention. Rails logs, exception tracking and optional APM integrations exist in source; their live enablement is UNKNOWN. Failure paths include extraction/indexing failure, model error leading to handoff, provider delivery failure and job retries. Do not equate a successfully saved outgoing Message with successful delivery to a provider.
