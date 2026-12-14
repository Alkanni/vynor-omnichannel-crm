# Data model and persistence boundaries

Schema baseline: 112 table declarations, 12 explicit `add_foreign_key` statements. These are source facts, not database introspection. The [coverage index](generated/coverage.md) assigns every table to a domain; each linked dictionary includes columns, types, nullability, defaults/options, indexes, check constraints and outgoing physical FKs.

## Conceptual relationship overview (ORM)

![Core conceptual ERD](diagrams/erd-conceptual.svg)

[Editable source](diagrams/erd-conceptual.mmd). Solid ER relationships here describe the selected ActiveRecord/business associations, **not physical foreign-key enforcement**. Required model associations and nullable legacy schema columns can differ. AccountUser connects users to accounts. Inbox.channel, Message.sender and KnowledgeChunk.chunkable are polymorphic and cannot be represented as one physical FK to every possible target.

## Domain relationship views (ORM)

![AI knowledge relationships](diagrams/erd-ai-knowledge.svg)

[Editable source](diagrams/erd-ai-knowledge.mmd). Dashed chunkable candidate edges are alternatives: one chunk references exactly one supported record through chunkable_type/chunkable_id, not all three at once. They are not physical FKs.

![Catalog and booking relationships](diagrams/erd-catalog-bookings.svg)

[Editable source](diagrams/erd-catalog-bookings.mmd). The option edge summarizes three independent optional references (brand/category/price unit); the dictionary and model distinguish them. Product/promotion join rows implement the many-to-many relationship. Booking agent/reviewer references are optional.

![Content and operational relationships](diagrams/erd-content-operations.svg)

[Editable source](diagrams/erd-content-operations.mmd). Selected ownership/association view for publishing, campaign tracking and reporting. Consult the association catalog for additional scopes and relationships.

## Per-domain physical schema diagrams and dictionaries

Physical diagrams below include every table. Edges show only explicit database FKs. Boxes without edges are intentionally not joined by guessed `*_id` relationships. Diagrams show the implicit primary key plus up to five identity/status/content fields; dictionaries contain every column and its exact type/options. The diagram uses a generic integer for generated numeric primary keys; consult table options for serial/bigint distinctions. End cardinality comes from schema nullability; no UNIQUE FK at this baseline narrows the child side of the displayed physical edges.

| Domain | Dictionary | Physical ERD |
|---|---|---|
| ai | [Columns and constraints](generated/data-ai.md) | [SVG](diagrams/erd-physical-ai.svg) · [Mermaid](diagrams/erd-physical-ai.mmd) |
| automation | [Columns and constraints](generated/data-automation.md) | [SVG](diagrams/erd-physical-automation.svg) · [Mermaid](diagrams/erd-physical-automation.mmd) |
| bookings | [Columns and constraints](generated/data-bookings.md) | [SVG](diagrams/erd-physical-bookings.svg) · [Mermaid](diagrams/erd-physical-bookings.mmd) |
| catalog | [Columns and constraints](generated/data-catalog.md) | [SVG](diagrams/erd-physical-catalog.svg) · [Mermaid](diagrams/erd-physical-catalog.mmd) |
| channels | [Columns and constraints](generated/data-channels.md) | [SVG](diagrams/erd-physical-channels.svg) · [Mermaid](diagrams/erd-physical-channels.mmd) |
| content | [Columns and constraints](generated/data-content.md) | [SVG](diagrams/erd-physical-content.svg) · [Mermaid](diagrams/erd-physical-content.mmd) |
| conversations | [Columns and constraints](generated/data-conversations.md) | [SVG](diagrams/erd-physical-conversations.svg) · [Mermaid](diagrams/erd-physical-conversations.mmd) |
| framework | [Columns and constraints](generated/data-framework.md) | [SVG](diagrams/erd-physical-framework.svg) · [Mermaid](diagrams/erd-physical-framework.mmd) |
| identity | [Columns and constraints](generated/data-identity.md) | [SVG](diagrams/erd-physical-identity.svg) · [Mermaid](diagrams/erd-physical-identity.mmd) |
| imports | [Columns and constraints](generated/data-imports.md) | [SVG](diagrams/erd-physical-imports.svg) · [Mermaid](diagrams/erd-physical-imports.mmd) |
| legacy | [Columns and constraints](generated/data-legacy.md) | [SVG](diagrams/erd-physical-legacy.svg) · [Mermaid](diagrams/erd-physical-legacy.mmd) |
| platform | [Columns and constraints](generated/data-platform.md) | [SVG](diagrams/erd-physical-platform.svg) · [Mermaid](diagrams/erd-physical-platform.mmd) |
| reporting | [Columns and constraints](generated/data-reporting.md) | [SVG](diagrams/erd-physical-reporting.svg) · [Mermaid](diagrams/erd-physical-reporting.mmd) |

The legacy bucket includes removed Enterprise/Captain/Copilot tables and related remnants; it does not instruct anyone to delete them. Framework tables are supplied by Rails libraries even when no local model file exists. `audits` is used by current Booking/Product history despite historical Enterprise association. Table classification is manually maintained; a new unclassified table makes generation fail until its domain is reviewed.

## ORM, integrity and lifecycle

The [association catalog](generated/associations.md) preserves `belongs_to`, `has_many`, `has_one` and HABTM declarations with source locations. It intentionally does not guess inverse classes, through joins or dynamic scopes. Consult model declarations for optionality and callbacks, dictionary nullability for persistence guarantees, and policies/controllers for authorization. Presence validation is not a physical FK.

- `Conversation` references account, contact, contact_inbox, inbox and optional assignee/team/campaign. Messages carry account/inbox/conversation references and a polymorphic sender. Attachments reference messages and ActiveStorage blobs through their storage associations.
- `AiAgentInbox` has a unique inbox index; model validation checks account ownership and competing bot connections. AI runtime state also uses conversation fields, messages' additional attributes, takeover records and Redis coordination.
- `AiAgent::KnowledgeChunk` has polymorphic chunkable ownership (source, product or promotion), content, embedding/model/version metadata. Search/index state is not a second authoritative product database.
- Products use self-reference `parent_id` for variants and FK-protected option references. Active-sibling name uniqueness uses a partial index. Archived products remain stored. Migration `20261212000000` removes `weight` (#242).
- `ai_agent_product_imports` stores account and agent ownership, optional user, status, JSONB preview rows/groups/results and timing. Account, agent and user links are ORM associations. The schema declares indexes and format/status checks for this table.
- Booking mutations use locking and versions, application rules and a booking-slot index/constraints from schema. `reviewed_version` is distinct from business status. See the [booking sequence](flows.md) before interpreting status numbers.
- JSON/JSONB columns (provider configs, attributes, booking details, request log payloads) are flexible shapes, not undocumented extra tables. Their semantics come from consuming source and validation schemas.
- `dependent: destroy`, `destroy_async` and `delete_all` have different side effects. This atlas records declarations rather than claiming all deletes cascade in PostgreSQL.

## Limits

Migration history can explain retained tables and defaults; only the checked-in schema describes this source baseline's database shape. Trigger/function SQL and migration code remain inventoried in [data sources](generated/source-data.md); no migration was executed. Production migrations applied, data volume, backups, replication, encryption configuration and orphan records are UNKNOWN.
