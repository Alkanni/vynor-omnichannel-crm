# Domains, capabilities and glossary

Status: VERIFIED-SOURCE for named code locations; proposed domain boundaries and core/supporting classifications are INFERRED. These are candidate DDD bounded contexts in one application and shared database, not strict context isolation already implemented in code.

## Business vocabulary

| Term | Meaning here | Important distinction |
|---|---|---|
| Account | Tenant owning operational records and feature configuration | A User can belong to more than one account through AccountUser |
| Agent | Human user with the agent membership role | Distinct from AiAgent and external AgentBot |
| Inbox | Configured entry point backed by a polymorphic Channel | An inbox is not a conversation |
| Contact / ContactInbox | Customer identity / identity on one inbox and provider | Provider source IDs are not global customer IDs |
| Conversation | Thread with contact, inbox, account, assignment and status | `display_id` used in conversation APIs differs from primary key |
| Message | Incoming, outgoing, activity or template item, possibly private | A private note must not be treated as a customer-visible reply |
| AI session | Session/history/limits interpreted by ConversationSession | Not an authentication session; resolution and handoff affect its boundaries |
| Knowledge source / chunk | Authoring record / searchable indexed text unit | A saved source need not be ready or indexed successfully |
| Product / variant | Simple product, variable parent, or purchasable variant | A variant owns price/stock; parent identity is not a variant price |
| Promotion | Time-bounded offer optionally linked to products | Eligibility and per-session mention limits affect retrieval |
| Booking | Customer's requested or recorded service/time and review state | Business status and staff review condition are different dimensions |
| ReplyTrace / RequestLog | Structured response provenance / recorded request steps | Request logs can contain input/output content; traces are not equivalent payloads |
| Feature flag | Account feature availability | Code existence does not imply enabled UI or authorization |

## Capability and responsibility map

Each location below is a navigation anchor; the generated inventory supplies all source files and declarations. “Conditional” means source exists but actual availability depends on configuration or provider setup.

| Domain / classification | Actors and responsibility | Source anchor | Data and dependencies | Coverage |
|---|---|---|---|---|
| Identity / generic | User, administrator, super admin; authenticate, membership, roles | [AccountUser](../../app/models/account_user.rb), [auth boundary](../../app/controllers/api/base_controller.rb) | accounts/users/account_users; Devise, token auth, Pundit | Auth flow traced; provider login internals inventoried |
| Channel gateway / core | Customer/provider; normalize inbound, send outbound | [Inbox](../../app/models/inbox.rb), [SendReplyJob](../../app/jobs/send_reply_job.rb) | channel_* / inboxes; external APIs and mail | WhatsApp/widget/email entry points mapped; other adapters inventoried |
| Contacts / core | Staff/API; identify, merge, import, annotate customers | [Contact](../../app/models/contact.rb), [merge](../../app/actions/contact_merge_action.rb) | contacts/contact_inboxes/notes; shared by conversations/bookings | Domain mapped; merge internals not fully simulated |
| Conversation handling / core | Agent/customer; messages, notes, status, assignment | [Conversation](../../app/models/conversation.rb), [Message](../../app/models/message.rb) | conversations/messages/attachments; callbacks trigger event bus | Inbound/outbound/handoff traced |
| Assignment / supporting | Staff/system; agent selection, capacity, periodic assignment | [assignment service](../../app/services/auto_assignment/assignment_service.rb) | assignment_policies/inbox_assignment_policies, Redis state | Source topology; fairness and concurrency runtime UNKNOWN |
| AI assistance / core fork | Admin/customer; scope checks, generation, handoff, takeover | [ReplyJob](../../app/jobs/ai_agents/reply_job.rb), [AiAgentInbox](../../app/models/ai_agent_inbox.rb) | ai_agents/ai_agent_inboxes/takeovers/traces; LLM and conversation state | Main reply/takeover semantics traced |
| Knowledge / core fork | Admin; text/Q&A/file/website ingestion, indexing, retrieval | [indexer](../../app/services/ai_agents/knowledge_indexer.rb), [retriever](../../app/services/ai_agents/knowledge_retriever.rb) | sources/chunks; PostgreSQL text/vector search, embedding endpoint | Ingestion/retrieval traced; remote extraction success UNKNOWN |
| Catalog / supporting fork | Admin; SKU, options, simple/variable/variant, archive/history | [Product](../../app/models/ai_agent/product.rb), [Lifecycle](../../app/services/ai_agents/catalog/lifecycle.rb) | products/product_options/audits; knowledge projection | Lifecycle and retrieval interaction traced |
| Promotions / supporting fork | Admin/AI; author, qualify and mention offers | [Promotion](../../app/models/ai_agent/promotion.rb), [PromotionPrompt](../../app/services/ai_agents/promotion_prompt.rb) | promotions/promotion_products; catalog, time, session | Eligibility and knowledge path mapped |
| Bookings / core fork | Customer/AI/staff; create, edit, review, cancel; staff list, search and sort | [Booking](../../app/models/booking.rb), [controller](../../app/controllers/api/v1/accounts/bookings_controller.rb) | bookings/audits; contacts/conversations/AI; feature flag | Staff and AI mutations traced |
| Campaigns / supporting | Admin/provider; scheduled outreach and delivery analytics | [Campaign](../../app/models/campaign.rb), [recipient](../../app/models/campaign_recipient.rb) | campaigns/campaign_recipients/messages; provider templates | WhatsApp one-off/status path traced; others inventoried |
| Automation / supporting | Admin/system; rules, macros, bots, CSAT | [automation listener](../../app/listeners/automation_rule_listener.rb), [ActionService](../../app/services/automation_rules/action_service.rb) | automation_rules/macros/agent_bots/csat responses | Event topology mapped; each rule action not executed |
| Help center / supporting | Author/visitor; portal, category, article publishing | [Article](../../app/models/article.rb), [Portal](../../app/models/portal.rb) | portals/articles/categories/folders; public portal UI | Static inventory and relationships |
| Reporting / supporting | Staff/admin; workload, response/resolution, CSAT | [reporting listener](../../app/listeners/reporting_event_listener.rb) | reporting_events/rollups; conversation events | Event ownership mapped; metric accuracy not runtime-tested |
| Search / supporting | Staff; locate conversations, messages and contacts | [SearchService](../../app/services/search_service.rb) | account data; policy/scoping | Source presence; optional OpenSearch gate is not active EE capability |
| Integrations / supporting | External app/admin; hooks, API, Google Sheets | [integration registry](../../config/integration/apps.yml), [Sheets client](../../app/services/ai_agents/google_sheets_client.rb) | integrations_hooks/webhooks/platform apps; external credentials | Contract boundary; provider operation conditional |
| Notifications / supporting | Agent/system; in-app, push, email | [notification listener](../../app/listeners/notification_listener.rb), [mailboxes](../../app/mailboxes) | notifications/subscriptions/settings; mail/push | Listener topology and source inventory |
| Platform/configuration / generic | Super admin/platform client; installation and account settings | [app configs](../../app/controllers/super_admin/app_configs_controller.rb), [features](../../config/features.yml) | installation_configs/platform apps/flags | Config and exposure mapped; production values UNKNOWN |
| Import / supporting | Admin; import customer data and track errors | [DataImport](../../app/models/data_import.rb), [jobs](../../app/jobs/data_imports) | data_imports/items/mappings/errors | Existing data import; not future product XLSX import |
| Delivery surfaces / supporting | Agent, visitor, admin; dashboard/widget/SDK/portal | [entrypoints](../../app/javascript/entrypoints), [dashboard routes](../../app/javascript/dashboard/routes/dashboard) | Vuex/Pinia/API clients/ActionCable; backend contracts | Routes and components inventoried; not exhaustive UI UAT |

## Context relationships (DDD interpretation)

![Candidate domain map](diagrams/domain-context.svg)

[Editable diagram](diagrams/domain-context.mmd). Conversation Handling supplies customer/inbox/session context to AI and Bookings. Catalog and Knowledge provide a read projection to AI; the current implementation uses shared ActiveRecord access and callbacks. Channel services translate provider payloads into internal records (an adapter boundary, not a separate microservice). Identity and account scoping cut across all domains. Changes to Message callbacks have broad downstream effects.

## Availability and roadmap

Implemented in this baseline: AI Agent controls, strict scope/reply checks, knowledge and web search providers, request logs, booking review/history, products/variants/archive/history, promotions and campaign tracking. Bookings and WhatsApp campaign exposure depend on feature flags. AI also needs models/provider configuration and inbox linkage.

AI Agent Behavior has no application character-length validator or textarea input cap after #254/#255. [AiAgent](../../app/models/ai_agent.rb) exempts only `behavior` from ApplicationRecord's generic text-length validation; other fields retain their limits. The [General page](../../app/javascript/dashboard/routes/dashboard/aiAgents/pages/AiAgentGeneralPage.vue) removes that field's max-length and character counter. This is not a claim of unlimited provider context or request capacity. The reply pipeline and domain relationships are unchanged.

The catalog now includes [conversion, variant moves and spreadsheet exchange](flows.md#catalog-spreadsheet-exchange) (#239–#241). The product `weight` column was removed and a catalog evaluation gate was added (#242). The product list filters by category with per-category counts, a product added there starts in the category shown, and a bulk action changes the category of chosen products (#321). Categories remain the existing optional master data, variants still inherit the parent's category, and the AI's product text is unchanged. The repository provides a [VYNOR deployment kit and preset](runtime.md#hosting-and-observability) (#252 and #274). Production deployment remains UNKNOWN. The [data guide](data.md) identifies legacy Enterprise schema and frontend surfaces.
