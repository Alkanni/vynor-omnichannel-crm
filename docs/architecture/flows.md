# Processes, sequences and state

VERIFIED-SOURCE for the described main paths; diagrams deliberately collapse low-level helper calls. Arrows crossing job boundaries are asynchronous and do not establish a global transaction. Flowcharts use actor swimlanes where useful; **they are not BPMN 2.0 diagrams**.

## 1. Account authentication and scope

See [access boundary sequence](access.md). Account context, role, feature availability and record visibility are separate checks. Booking scope and conversation show policy are not identical. A successful login does not authorize every account resource.

## 2. Inbound customer message

![Inbound sequence](diagrams/sequence-inbound.svg)

[Editable sequence](diagrams/sequence-inbound.mmd). This sequence traces the WhatsApp path: provider authentication policy, inactive/tracking-only handling, accepted event enqueue, channel lookup and incoming/echo/status branches. The worker can serialize events by inbox/sender. Widget creation enters through `Api::V1::Widget::MessagesController`; a widget text carries its temporary id as `echo_id`, stored as `source_id` `widget:<echo_id>` under a conversation row lock, so a retry whose first response was lost returns the saved message instead of creating and dispatching a second one. Before that, it refuses (422) content that is not text, holds a NUL byte, or is blank without an attachment, so a refused message opens no conversation (#413). Verified inbound email routes through `ApplicationMailbox` to `ReplyMailbox`, with default routing for other mail. Those paths share conversation/message effects but not identical auth or normalization.

Evidence: [WhatsApp controller](../../app/controllers/webhooks/whatsapp_controller.rb), [events job](../../app/jobs/webhooks/whatsapp_events_job.rb), [incoming base](../../app/services/whatsapp/incoming_message_base_service.rb), [widget](../../app/controllers/api/v1/widget/messages_controller.rb), [mailbox](../../app/mailboxes/application_mailbox.rb).

## 3. Staff reply and external delivery

![Outbound sequence](diagrams/sequence-outbound.svg)

[Editable sequence](diagrams/sequence-outbound.mmd). The account conversation controller first refuses (422) content that is not text, and a blank text message without an attachment or WhatsApp template; other content types such as bot cards and forms may come without text (#413). It then delegates construction to MessageBuilder. Committed model behavior emits events and schedules delivery. SendReplyJob selects the channel service; base validation excludes private notes and source-identified external echoes to avoid loops. The widget/API channel uses its own delivery/realtime behavior, not a remote provider call identical to WhatsApp.

Evidence: [messages controller](../../app/controllers/api/v1/accounts/conversations/messages_controller.rb), [builder](../../app/builders/messages/message_builder.rb), [Message callbacks](../../app/models/message.rb), [channel base](../../app/services/base/send_on_channel_service.rb).

## 4. AI reply, refusal and handoff

![AI sequence](diagrams/sequence-ai.svg)

[Editable sequence](diagrams/sequence-ai.mmd). Incoming events schedule only when the conversation's AI session is active; otherwise the session may send its configured pending message. Each message's job runs after the agent's Message Await, but no later than 15 seconds (or the Message Await, when longer) after the first message of the turn; the turn start is a Redis key per conversation that the replying job clears. Sidekiq checks scheduled jobs every 0.5–1.5 seconds per process. ReplyJob checks that the message is still newest, that the session remains answerable, and that no reply marked for that message (`ai_agent_reply_to`) exists yet, both before generation and before delivery. A job that Sidekiq puts back in the queue when it stops therefore does not answer twice. A message limit triggers handoff and a trace. Strict agents use ScopeGuard while knowledge retrieval (query embedding and search) runs at the same time in a second thread (`AiAgents::ParallelTask`), which has its own database connection and adds its steps to the run's request log. Only turns that use the retrieval result wait for it before the reply is made. A refused, ambiguous or greeting turn makes its reply, and ReplyJob delivers it, while the thread may still run; the generator then waits for the thread, in every outcome including errors, so the thread never outlives the job, the playground request or the request log run. Refused/ambiguous turns return configured text without the retrieval result or the reply model. Greeting turns (greetings, thanks, goodbyes) go to the reply model with the behavior and actions but without the retrieval result or web search, so a thank-you that confirms a booking still books. A retrieval error matters only to turns that use the result. Other turns use retrieved knowledge, optionally eligible web results, structured model output and strict reply validation.

A strict reply blocked by `invalid_decision`, `missing_sources`, or `unsupported_number` can get one more model attempt within the reply deadline (14 seconds for the synchronous playground, 45 seconds for live replies). For missing sources or unsupported numbers, the retry prompt includes the rejected reply and targeted feedback. If the gateway fails during that repair, the first block and its structured actions determine the fallback. The validator uses the original conversation and the last completed attempt's cited evidence. The agent's business scope (Business Description and topics) is in every strict prompt and needs no rank: a reply that states only its facts is `conversational`, and its numbers count as known (#334). A final block or `knowledge_gap` decision uses the configured knowledge-gap message, hands the conversation off with the reason `knowledge_gap` whatever the model decided (#334), and skips the booking summary; a silent handoff sends no message, as for any handoff. The last completed attempt supplies the structured actions even when its text is blocked.

When enabled, the request log records each `reply_check` separately. The log and feedback collect unsupported numbers from both numeric checks. The request recorder applies configured PII masking to the diagnostic values and to each field of the structured retry arguments. The provider receives the arguments as JSON text. The reply trace records retryable block reasons, invalid decision shapes, and `retry_request_failed` for a failed repair request. Deliver applies labels, Sheets/booking commands and handoff, records trace/log, then optionally queues WatchJob. Each chat model call (scope check, reply, Watcher) times out after 30 seconds and is retried once at the client level. A failed scope check, initial reply request, or invalid-decision retry request hands off with an `error` trace.

Evidence: [listener](../../app/listeners/ai_agent_listener.rb), [ReplyJob](../../app/jobs/ai_agents/reply_job.rb), [ReplyGenerator](../../app/services/ai_agents/reply_generator.rb), [ConversationSession](../../app/services/ai_agents/conversation_session.rb).

![Customer service flowchart](diagrams/flow-service.svg)

[Editable flowchart](diagrams/flow-service.mmd). Human handoff ultimately uses `Conversation#bot_handoff!`; assignment/availability still determines which staff member responds. `Conversation.status` values are open, resolved, pending and snoozed. Pending can belong to AI/bot handling; open does not by itself prove an agent has replied.

### Inbox ON/OFF and takeover

`AiAgentInbox#switch!` locks the connection and increments generation. Turning ON can enqueue TakeoverJob for none/unassigned/all according to the command; OFF enqueues RestoreJob. Generation checks stop work from an older switch. OFF stops taking new/reopened work but does not simply suppress every pre-existing pending conversation: ConversationSession handles ordinary pending versus takeover-owned work. After handoff, continued AI answers depend on stop/silent settings and whether a human has answered. Review [AiAgentInbox](../../app/models/ai_agent_inbox.rb), [TakeoverJob](../../app/jobs/ai_agents/takeover_job.rb), [RestoreJob](../../app/jobs/ai_agents/restore_job.rb) before simplifying these rules.

## 5. Knowledge processing and retrieval

![Knowledge sequence](diagrams/sequence-knowledge.svg)

[Editable sequence](diagrams/sequence-knowledge.mmd). Text/Q&A can be ready immediately; file/website inputs are processed asynchronously and record ready/failed state. Indexing uses a per-agent lock and schedules a later attempt if the lock is held. Ready sources, effectively active products and eligible nonexpired promotions form the index input. Embedding configuration selects vector-capable versus keyword-only storage/search. Retrieval searches only the latest customer message, fuses its vector and keyword rankings and can expand neighboring context. A reply (live or playground) sends its query embedding once with a 5-second timeout. When it fails or times out, the reply is ranked by keywords on the same chunks (`retrieval_mode` `keyword_fallback` in the trace and request log) instead of ending in an error handoff, and it makes no proactive promotion offer while an offer distance limit is configured. The Retrieval Test keeps RubyLLM's timeout and retries and reports the error. It filters eligible catalog/promotion hits and refreshes product text from current product records.

This current-facts refresh applies to **matched product hits**; it does not guarantee immediate discoverability of a newly created product before indexing. Indexing failure and extraction failure are separate conditions exposed in source/agent status.

**Product list by category (#322).** When the latest customer message names one of the agent's product categories, matched by whole words with the keyword search's `indonesian` text search configuration (so "olinya" names "Oli") and without a model call, the retriever adds one product list by category as the last hit. A category name is matched by parts (#448): it is split at `&`, `/`, a comma, `+`, and the whole words "dan" and "and", and naming any part names the category, so "Oli & Pelumas" is named by "oli" or "pelumas", while a name without these, such as "Suku Cadang", needs its words in order. It takes one Context Limit place, so the search returns one chunk fewer. The list is rendered from the effectively active simple and variable products of those categories at reply time, so new products, renamed categories and price changes appear without reindexing, even before any chunk exists. It names each product with its price (a variable product with its active variants), up to 30 products in all, and says how many of each category are not listed. It is an unsaved chunk with no source record. The reply prompt adds a rule for it after the knowledge, and a strict agent must cite its rank for the prices and counts it gives. A message that names no category gets the same hits and prompt as before. The Retrieval Test shows it as type `category`, the request log and reply trace record its categories, and [CategoryListing](../../app/services/ai_agents/category_listing.rb) documents the format.

Evidence: [processing job](../../app/jobs/ai_agents/process_knowledge_source_job.rb), [index job](../../app/jobs/ai_agents/index_knowledge_job.rb), [indexer](../../app/services/ai_agents/knowledge_indexer.rb), [retriever](../../app/services/ai_agents/knowledge_retriever.rb), [category listing](../../app/services/ai_agents/category_listing.rb).

## 6. Booking request, review, change and cancellation

![Booking sequence](diagrams/sequence-booking.svg)

[Editable sequence](diagrams/sequence-booking.mmd). The AI validates structured fields and, when configured, renders a system booking summary for customer confirmation. ConversationSession locks the conversation when applying commands and records either a booking or a staff-visible rejection. Staff commands pass feature/scope checks and expected version to Booking mutation methods. Slot conflicts and stale versions are explicit errors. The staff bookings controller refuses malformed input with 422 before it reaches the model (#412): a `page` outside 1–10,000, `from`/`to`/`scheduled_at` outside 2000–2100, text with a NUL byte, more than 50 `details` or detail names/texts over 255/5,000 characters, and a `conversation_id` that is not a single value. These limits apply to the staff API only; AI booking commands keep their own validation.

| State dimension | Meaning in current source |
|---|---|
| `status = nil` | New AI booking that no staff member has booked yet; holds no confirmed slot |
| `confirmed = 1` | Booked; slot rules apply |
| `cancelled = 2` | Cancelled; review condition is not applicable |
| `rescheduled = 5` | AI moved the time; staff should check it again |
| `reviewed_version = nil` | Unchecked |
| `reviewed_version == version` | Checked current version |
| Different reviewed/current version | Recheck required |

A staff-created booking starts confirmed and reviewed. Staff record one from a conversation's Booking panel or from the Bookings page, which first picks a contact and one of the contact's conversations the user can open (#209); both send `POST /bookings` with that conversation, so the booking always belongs to one. A staff edit increments version and preserves a checked state when it was checked; an AI change increments version and can require recheck. Cancellation and notification behavior differ for staff versus AI commands. Do not use obsolete requested/completed/no_show enum values from historical migrations.

![Booking process flowchart](diagrams/flow-booking.svg)

[Editable flowchart](diagrams/flow-booking.mmd). Evidence: [controller](../../app/controllers/api/v1/accounts/bookings_controller.rb), [model](../../app/models/booking.rb), [ActionSchema](../../app/services/ai_agents/action_schema.rb), [BookingSummary](../../app/services/ai_agents/booking_summary.rb), [session](../../app/services/ai_agents/conversation_session.rb).

## 7. Product lifecycle and promotion knowledge

![Catalog sequence](diagrams/sequence-catalog.svg)

[Editable sequence](diagrams/sequence-catalog.mmd). Administrator mutations are scoped to an AI agent. Archive/restore locks the variable parent or product; the last active variant cannot be archived, an archived parent prevents independent variant lifecycle changes, and restore still obeys active-sibling name validation. Archiving a parent preserves variants' own archived flags, so restore does not resurrect individually archived variants. Audited history records mutations. Bulk archive returns per-item accepted/rejected outcomes rather than promising a single atomic batch. Bulk category change (#321) works the same way: each chosen simple or variable product is updated through the audited model path, which schedules training. Variants are rejected because they inherit the variable product's category, and archived products are rejected by the unchanged-while-archived rule.

Conversion keeps the simple product identity and promotion links, then transfers its sale fields to the first variant in a transaction. Invalid first variants roll back the conversion. A move locks both variable parents in ID order, rejects a last active variant or invalid target, and records a history entry. Both parents are touched for reindexing. See [Lifecycle](../../app/services/ai_agents/catalog/lifecycle.rb) and the [catalog rollout and evaluation guide](../ai-agent-product-catalog-rollout.md).

Promotion status follows its date range (inclusive) in the agent's timezone. AI retrieval and proactive offers also apply the session mention limit. Indexing, retrieval and offers accept a general promotion with no product links or a promotion with at least one effectively active linked product. When all linked products are archived, retrieval excludes the promotion immediately and indexing removes the stored chunk on the next run. Restoring a linked product makes the promotion eligible again. If its chunk was removed, the next indexing run recreates it. The product links and the promotion's dates remain stored.

![Knowledge/catalog process](diagrams/flow-knowledge-catalog.svg)

[Editable flowchart](diagrams/flow-knowledge-catalog.mmd). Evidence: [Product](../../app/models/ai_agent/product.rb), [Lifecycle](../../app/services/ai_agents/catalog/lifecycle.rb), [Promotion](../../app/models/ai_agent/promotion.rb), [products controller](../../app/controllers/api/v1/accounts/ai_agents/products_controller.rb), [PromotionPrompt](../../app/services/ai_agents/promotion_prompt.rb).

### Catalog spreadsheet exchange

![Catalog import sequence](diagrams/sequence-catalog-import.svg)

[Editable sequence](diagrams/sequence-catalog-import.mmd). The account admin uploads XLSX/CSV from the product list. The controller scopes by account and agent. SpreadsheetReader validates file limits, headers and cell shape. ImportPlanner groups rows by family and stores a preview with row errors and fingerprints. The file itself is discarded. The uploader can review, cancel or confirm the preview within 24 hours. Confirmation claims a queued state once and enqueues ProductImportJob.

ImportExecutor locks and rechecks each family. Concurrent changes or claimed SKUs produce conflicts. Accepted groups and their result are committed in individual transactions. Import History shows the row outcomes to authorized admins, and cleanup removes expired unconfirmed previews. See the [controller](../../app/controllers/api/v1/accounts/ai_agents/product_imports_controller.rb), [preview model](../../app/models/ai_agent/product_import.rb) and [executor](../../app/services/ai_agents/catalog/import_executor.rb).

Smart Export supports all, selected or filtered active products and uses the same column layout as import. Filtered applies the list's search and category filter (#321). Selecting a variable product includes all active variants. Selecting only specific variants includes their parent once and just those variants. The [export selector](../../app/services/ai_agents/catalog/export_selection.rb) excludes archived families and products outside the agent.

## 8. Campaign and delivery analytics

![Campaign sequence](diagrams/sequence-campaign.svg)

[Editable sequence](diagrams/sequence-campaign.mmd). One-off WhatsApp outreach validates campaign/provider/feature conditions, processes its audience, creates tracked outgoing template messages and marks campaign processing complete. `Campaign#trigger!` marks the campaign processing under a row lock. A processing WhatsApp campaign continues when its job runs again (a Sidekiq retry after an error, or a job put back when the worker stops; see [runtime](runtime.md)): the service holds a per-campaign PostgreSQL session advisory lock, so a run started meanwhile returns at once, skips contacts whose recipient was skipped or already has its campaign message, and saves each recipient with its message in one transaction (#411). A processing SMS campaign is not run again. A run lost without a later run (retries exhausted, or a process killed before Sidekiq puts the job back) leaves the campaign processing. SendReplyJob handles outbound delivery. Later provider status updates change Message; CampaignListener resolves the scoped recipient and synchronizes its status. “Campaign completed” is not a guarantee all recipients received the message.

![Campaign process](diagrams/flow-campaign.svg)

[Editable flowchart](diagrams/flow-campaign.mmd). Evidence: [Campaign](../../app/models/campaign.rb), [trigger job](../../app/jobs/campaigns/trigger_oneoff_campaign_job.rb), [WhatsApp campaign service](../../app/services/whatsapp/oneoff_campaign_service.rb), [listener](../../app/listeners/campaign_listener.rb), [recipient](../../app/models/campaign_recipient.rb).
