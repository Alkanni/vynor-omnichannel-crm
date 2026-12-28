# Actors, use cases and access boundaries

VERIFIED-SOURCE from controllers, policies and channel authentication. This is a capability map, not a certification that every path is secure.

![Use case view](diagrams/use-cases.svg)

[Editable source](diagrams/use-cases.mmd). UML use-case semantics are expressed with actor stereotypes, use-case ellipses and undirected associations in Mermaid flowchart syntax. This is not an executable UML model or a claim of formal UML interchange support. AI is an internal component; external model/provider services are supporting actors.

| Actor | Use cases | Enforcement / important scope |
|---|---|---|
| Customer / visitor | Send message, read permitted replies, submit booking details through chat, browse public help center | Widget website token/contact context; public inbox/contact identifiers; channel-specific provider authentication |
| Agent | Read/reply to permitted conversations, notes, assignment actions, review permitted bookings | Account membership; ConversationPolicy; BookingPolicy feature check and scope |
| Account administrator | Manage AI, knowledge, catalog, promotions and account configuration | AiAgentPolicy requires administrator; children authorize through their controllers; account scope retained |
| Super admin | Installation configuration, global/account feature management, AI request diagnostics | Separate super-admin sign-in and controllers: password, then an authenticator or backup code when 2FA is on ([sessions controller](../../app/controllers/super_admin/devise/sessions_controller.rb)), throttled per IP and per email in [Rack::Attack](../../config/initializers/rack_attack.rb); Devise password, registration and confirmation routes are skipped. Not an AccountUser role |
| AgentBot / platform client | API work according to token and permitted account/inbox | AccessTokenAuthHelper, bot validation, platform app permissibles |
| Channel provider / integration | Inbound events and delivery status; outbound delivery or hooks | Provider-specific signature/token checks; do not assume one shared webhook auth scheme |

## Request boundaries

- [Api::BaseController](../../app/controllers/api/base_controller.rb) selects API access token or authenticated user handling. [Account BaseController](../../app/controllers/api/v1/accounts/base_controller.rb) establishes the account and checks token API availability.
- [EnsureCurrentAccountHelper](../../app/controllers/concerns/ensure_current_account_helper.rb) loads the account, checks active state and user membership or bot access. Tenant isolation is principally application scoping; this guide does not assert PostgreSQL row-level security.
- [ConversationPolicy](../../app/policies/conversation_policy.rb) allows administrators/bots and checks inbox **or team** membership for `show?`. In contrast, [PermissionFilterService](../../app/services/conversations/permission_filter_service.rb), used by booking scope, filters non-admins by inbox membership. These are intentionally documented as different code paths, not collapsed into one generic permission rule.
- [BookingPolicy](../../app/policies/booking_policy.rb) gates actions on `bookings` and filters records by accessible conversation IDs. Controller fetches use that scope; optimistic `version` and slot conflicts return errors instead of silently overwriting changes.
- [AiAgentPolicy](../../app/policies/ai_agent_policy.rb) is administrator-only, including lifecycle actions, spreadsheet import/export, history and product option management. An unconfirmed import preview is visible to its uploader. Confirmed import history is visible to authorized administrators of the agent.
- [RoomChannel](../../app/channels/room_channel.rb) resolves a contact via ContactInbox pubsub token or a User via id/token, then the account. Redis-backed ActionCable streams/presence are a distinct boundary from REST access.

![Account request sequence](diagrams/sequence-auth.svg)

[Editable source](diagrams/sequence-auth.mmd).

## API and UI navigation

| Surface | Entry / client | Contract |
|---|---|---|
| Dashboard | `/app/*`, Vue routes and `dashboard/api` | Session/token auth; account-scoped JSON APIs |
| Account APIs | `/api/v1/accounts/:account_id/*` | Contacts, inboxes, conversations, AI, bookings, campaign; jbuilder/JSON output |
| Reporting | `/api/v2/accounts/:account_id/*` | Reporting controllers/builders; verify metric semantics before changing |
| Widget | `/api/v1/widget/*`, widget/SDK entrypoints | Website/contact context, widget token/JWT helpers |
| Public client API | `/public/api/v1/*` | Inbox/contact/conversation identifiers; not equivalent to admin API |
| Platform | `/platform/api/v1/*` | Platform tokens and permissibles |
| Provider hooks/mail | `/webhooks/*`, provider routes, ActionMailbox | Per-provider validation before job/service processing |
| Help center | `/hc/*`, public portal APIs | Public content plus separate authoring access |
| Super admin | `/super_admin/*` | Installation-level administration |

The complete [static route DSL](generated/routes.md) preserves namespaces and constraints; it is not expanded Rails route output. The [frontend catalog](generated/source-frontend.md) includes dormant legacy pages as well as active routes. A component filename alone proves neither routing nor feature availability.
