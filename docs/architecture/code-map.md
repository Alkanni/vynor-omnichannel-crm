# Code traceability and class structure

The [source inventory](generated/coverage.md) covers all in-scope tracked files and lexical Ruby class/module/method declarations. This page explains the highest-impact entry points. Method names below were checked in source; the inventory is not a replacement for a language-aware call graph.

![Core classes](diagrams/classes-core.svg)

[Editable core class diagram](diagrams/classes-core.mmd).

![AI and business classes](diagrams/classes-ai.svg)

[Editable AI class diagram](diagrams/classes-ai.mmd). Selected attributes/methods emphasize collaboration; inherited Rails methods, generated accessors and helpers are omitted. Multiplicity represents selected model associations, not all DB constraints.

| Trigger / input | Entry point and collaboration | Output / data / side effects | Navigation |
|---|---|---|---|
| Account request: auth headers, account_id | Api::BaseController → EnsureCurrentAccountHelper → controller policy | Current.account/member context or rejection; later reads/writes stay scoped | [API base](../../app/controllers/api/base_controller.rb), [helper](../../app/controllers/concerns/ensure_current_account_helper.rb) |
| Customer WhatsApp payload | Webhooks::WhatsappController#process_payload → WhatsappEventsJob#perform → incoming service | Contact/contact_inbox/conversation/message; delivery statuses or echo handled separately | [controller](../../app/controllers/webhooks/whatsapp_controller.rb), [job](../../app/jobs/webhooks/whatsapp_events_job.rb) |
| Widget text/contact | Widget::MessagesController#create → conversation/message creation | Persisted message, after-commit events, widget response | [widget controller](../../app/controllers/api/v1/widget/messages_controller.rb) |
| Inbound email | ApplicationMailbox routing → ReplyMailbox (verified address/channel) or DefaultMailbox | Contact/conversation or appended reply; attachments | [mailbox routing](../../app/mailboxes/application_mailbox.rb) |
| Staff content/attachments/private | Accounts::Conversations::MessagesController#create → Messages::MessageBuilder#perform | Message; callback schedules SendReplyJob, channel-specific service checks send eligibility | [controller](../../app/controllers/api/v1/accounts/conversations/messages_controller.rb), [builder](../../app/builders/messages/message_builder.rb) |
| Committed model event | Dispatcher#dispatch → SyncDispatcher + AsyncDispatcher | In-process listeners and EventDispatcherJob; updates, notifications, hooks, reports | [dispatcher](../../app/dispatchers/dispatcher.rb) |
| Incoming message for connected AI | AiAgentListener#message_created → ReplyJob#perform/#answerable? | Latest eligible turn only; stale generation avoided by rechecking before delivery | [listener](../../app/listeners/ai_agent_listener.rb), [job](../../app/jobs/ai_agents/reply_job.rb) |
| AI reply generation: history and session state | ReplyGenerator#perform → ScopeGuard → KnowledgeRetriever → LlmClient → ReplyValidator | Reply bubbles + structured actions + trace; strict-scope refusal, knowledge gap or error | [generator](../../app/services/ai_agents/reply_generator.rb) |
| Admin edits AI Behavior | General page → AiAgentsController → AiAgent validation | Behavior bypasses the generic text-length check; other columns delegate to ApplicationRecord; no UI character cap | [model](../../app/models/ai_agent.rb), [General page](../../app/javascript/dashboard/routes/dashboard/aiAgents/pages/AiAgentGeneralPage.vue) |
| Structured action / handoff | ConversationSession#apply!, #handoff!, #reply! | Message writes, labels, sheet job, booking writes; bot_handoff! and activity marker | [session](../../app/services/ai_agents/conversation_session.rb) |
| Admin source save / train | KnowledgeSource callbacks → ProcessKnowledgeSourceJob / AiAgent#schedule_training → IndexKnowledgeJob | Ready/failed source, chunk updates, trained/error state; embedding calls optional | [source](../../app/models/ai_agent/knowledge_source.rb), [indexer](../../app/services/ai_agents/knowledge_indexer.rb) |
| Customer query/history | KnowledgeRetriever#perform | Hybrid vector/keyword or keyword-only, rank fusion, context expansion, current product text, eligible promotion | [retriever](../../app/services/ai_agents/knowledge_retriever.rb) |
| Admin product mutation | ProductsController → Product / Catalog::Lifecycle#archive!/#restore!/#convert!/#move! | Scoped changes under locks, audit history and scheduled training | [products controller](../../app/controllers/api/v1/accounts/ai_agents/products_controller.rb), [lifecycle](../../app/services/ai_agents/catalog/lifecycle.rb) |
| Admin imports CSV/XLSX | ProductImportsController → SpreadsheetReader / ImportPlanner → ProductImportJob → ImportExecutor#perform | Preview and outcomes stored in ProductImport, valid families committed independently, conflicts surfaced in history | [controller](../../app/controllers/api/v1/accounts/ai_agents/product_imports_controller.rb), [executor](../../app/services/ai_agents/catalog/import_executor.rb) |
| Admin exports active catalog | ProductsController#export → ExportSelection → SpreadsheetWriter.products | Import-compatible file for all, selected or filtered families | [selection](../../app/services/ai_agents/catalog/export_selection.rb), [writer](../../app/services/ai_agents/catalog/spreadsheet_writer.rb) |
| Operator transfers an install preset | `vynor:preset:export` or `vynor:preset:import` → Vynor::Preset exporter/importer | Export writes a snapshot directory. Import writes installation and account configuration and agent content in one transaction, then schedules training | [tasks](../../lib/tasks/vynor_preset.rake), [importer](../../lib/vynor/preset/importer.rb) |
| Staff booking command + version | BookingsController → Booking#edit!/#review!/#cancel! | Scoped/versioned mutation, audit, activity/status message; 422 on handled conflicts | [controller](../../app/controllers/api/v1/accounts/bookings_controller.rb), [model](../../app/models/booking.rb) |
| AI booking proposal/change/cancel | ActionSchema parsing → ConversationSession → Booking customer methods | Requested details, slot/field validation, booking or staff-visible rejection; locked mutation | [action schema](../../app/services/ai_agents/action_schema.rb), [session](../../app/services/ai_agents/conversation_session.rb) |
| One-off campaign becomes due | TriggerOneoffCampaignJob → Campaign#trigger! → provider campaign service | Recipient/message creation, delivery/status tracking, analytics | [campaign](../../app/models/campaign.rb), [WhatsApp service](../../app/services/whatsapp/oneoff_campaign_service.rb) |
| Provider message status | Inbound channel service updates Message → CampaignListener#message_updated | CampaignRecipient#sync_with_message! updates recipient state | [listener](../../app/listeners/campaign_listener.rb), [recipient](../../app/models/campaign_recipient.rb) |
| AI diagnostic run | RequestRecorder.record / .step → RequestLog and ReplyTrace | Request/step evidence; cleanup jobs bound retention | [recorder](../../app/services/ai_agents/request_recorder.rb) |

## Change impact hotspots

Message and Conversation callbacks affect UI realtime, automation, AI, reports, delivery and integration webhooks. An API response change also affects jbuilder views, frontend API wrappers and event serializers. A catalog field change affects validation, form inputs, product text generation, retrieval, and AI answer checks. Booking changes affect staff commands, ActionSchema, session mutation, history and generated customer text. Review these shared dependencies before updating only one diagram.

The retained `prepend_mod_with`/`include_mod_with` hooks support extension loading, but there is no tracked Enterprise overlay at this baseline. Check for a newly introduced extension tree when updating the map; never infer premium behavior from the hook's name.
