# Data dictionary: ai

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `ai_agent_inboxes` | [db/schema.rb](../../../db/schema.rb#L179) | `force: :cascade` |
| `ai_agent_integrations` | [db/schema.rb](../../../db/schema.rb#L190) | `force: :cascade` |
| `ai_agent_knowledge_chunks` | [db/schema.rb](../../../db/schema.rb#L203) | `force: :cascade` |
| `ai_agent_knowledge_sources` | [db/schema.rb](../../../db/schema.rb#L220) | `force: :cascade` |
| `ai_agent_reply_traces` | [db/schema.rb](../../../db/schema.rb#L308) | `force: :cascade` |
| `ai_agent_request_logs` | [db/schema.rb](../../../db/schema.rb#L346) | `force: :cascade` |
| `ai_agent_takeovers` | [db/schema.rb](../../../db/schema.rb#L365) | `force: :cascade` |
| `ai_agents` | [db/schema.rb](../../../db/schema.rb#L381) | `force: :cascade` |

## ai_agent_inboxes

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `generation` | `integer` | no | `default: 0, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["ai_agent_id"], name: "index_ai_agent_inboxes_on_ai_agent_id"
t.index ["inbox_id"], name: "index_ai_agent_inboxes_on_inbox_id", unique: true
```

## ai_agent_integrations

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `integration_type` | `string` | no | `null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `settings` | `jsonb` | no | `default: {}, null: false` |
| `credentials` | `text` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_ai_agent_integrations_on_account_id"
t.index ["ai_agent_id", "integration_type"], name: "index_ai_agent_integrations_on_agent_and_type", unique: true
```

## ai_agent_knowledge_chunks

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `chunkable_type` | `string` | no | `null: false` |
| `chunkable_id` | `bigint` | no | `null: false` |
| `chunkable_updated_at` | `datetime` | no | `null: false` |
| `content` | `text` | no | `null: false` |
| `embedding` | `vector` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `embedding_model` | `string` | yes | `` |
| `section` | `integer` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_ai_agent_knowledge_chunks_on_account_id"
t.index ["ai_agent_id"], name: "index_ai_agent_knowledge_chunks_on_ai_agent_id"
t.index ["chunkable_type", "chunkable_id"], name: "index_ai_agent_knowledge_chunks_on_chunkable"
```

## ai_agent_knowledge_sources

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `source_type` | `integer` | no | `null: false` |
| `title` | `string` | no | `null: false` |
| `content` | `text` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `external_url` | `text` | yes | `` |
| `status` | `integer` | no | `default: 0, null: false` |
| `error_message` | `string` | yes | `` |
| `metadata` | `jsonb` | no | `default: {}, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_ai_agent_knowledge_sources_on_account_id"
t.index ["ai_agent_id", "source_type"], name: "index_ai_agent_knowledge_sources_on_agent_and_type"
```

## ai_agent_reply_traces

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `message_id` | `bigint` | no | `null: false` |
| `status` | `integer` | no | `null: false` |
| `model` | `string` | no | `null: false` |
| `retrieval_mode` | `string` | yes | `` |
| `embedding_model` | `string` | yes | `` |
| `retrieved` | `jsonb` | no | `default: [], null: false` |
| `labels` | `jsonb` | no | `default: [], null: false` |
| `input_tokens` | `integer` | yes | `` |
| `output_tokens` | `integer` | yes | `` |
| `latency_ms` | `integer` | yes | `` |
| `error_class` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `scope_policy_version` | `integer` | no | `default: 0, null: false` |
| `scope_decision` | `string` | yes | `` |
| `scope_latency_ms` | `integer` | yes | `` |
| `reply_decision` | `string` | yes | `` |
| `cited_ranks` | `jsonb` | no | `default: [], null: false` |
| `blocked_reason` | `string` | yes | `` |
| `scope_input_tokens` | `integer` | yes | `` |
| `scope_output_tokens` | `integer` | yes | `` |
| `cached_input_tokens` | `integer` | yes | `` |
| `watcher_input_tokens` | `integer` | yes | `` |
| `watcher_output_tokens` | `integer` | yes | `` |
| `watcher_cached_input_tokens` | `integer` | yes | `` |
| `web_search_status` | `string` | yes | `` |
| `web_results` | `jsonb` | no | `default: [], null: false` |
| `web_latency_ms` | `integer` | yes | `` |
| `web_cost_usd` | `decimal` | yes | `precision: 10, scale: 6` |
| `invalid_outputs` | `jsonb` | no | `default: [], null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["ai_agent_id", "created_at"], name: "index_ai_agent_reply_traces_on_ai_agent_id_and_created_at"
t.index ["conversation_id"], name: "index_ai_agent_reply_traces_on_conversation_id"
```

## ai_agent_request_logs

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `source` | `string` | no | `null: false` |
| `conversation_id` | `bigint` | yes | `` |
| `message_id` | `bigint` | yes | `` |
| `reply_trace_id` | `bigint` | yes | `` |
| `status` | `string` | no | `null: false` |
| `error_class` | `string` | yes | `` |
| `latency_ms` | `integer` | yes | `` |
| `input` | `jsonb` | no | `default: {}, null: false` |
| `output` | `jsonb` | no | `default: {}, null: false` |
| `steps` | `jsonb` | no | `default: [], null: false` |
| `created_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["ai_agent_id", "created_at"], name: "index_ai_agent_request_logs_on_ai_agent_id_and_created_at"
t.index ["conversation_id"], name: "index_ai_agent_request_logs_on_conversation_id"
t.index ["created_at"], name: "index_ai_agent_request_logs_on_created_at"
```

## ai_agent_takeovers

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `generation` | `integer` | no | `null: false` |
| `previous_assignee_id` | `bigint` | yes | `` |
| `user_id` | `bigint` | no | `null: false` |
| `taken_at` | `datetime` | no | `null: false` |
| `restored_at` | `datetime` | yes | `` |
| `skip_reason` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["conversation_id"], name: "index_ai_agent_takeovers_active_on_conversation", unique: true, where: "(restored_at IS NULL)"
t.index ["inbox_id"], name: "index_ai_agent_takeovers_active_on_inbox", where: "(restored_at IS NULL)"
```

## ai_agents

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `name` | `string` | no | `null: false` |
| `behavior` | `text` | yes | `` |
| `welcome_message` | `text` | yes | `` |
| `transfer_conditions` | `text` | yes | `` |
| `label_conditions` | `text` | yes | `` |
| `pending_assigned_message` | `string` | yes | `` |
| `pending_unassigned_message` | `string` | yes | `` |
| `stop_ai_after_handoff` | `boolean` | no | `default: true, null: false` |
| `silent_handoff` | `boolean` | no | `default: false, null: false` |
| `watcher_enabled` | `boolean` | no | `default: false, null: false` |
| `session_only_memory` | `boolean` | no | `default: false, null: false` |
| `ignore_team_handoff` | `boolean` | no | `default: false, null: false` |
| `allowed_label_ids` | `jsonb` | no | `default: [], null: false` |
| `model` | `string` | no | `null: false` |
| `temperature` | `string` | no | `default: "balanced", null: false` |
| `timezone` | `string` | no | `default: "Asia/Jakarta", null: false` |
| `history_limit` | `integer` | no | `default: 30, null: false` |
| `read_file_limit` | `integer` | no | `default: 3, null: false` |
| `context_limit` | `integer` | no | `default: 8, null: false` |
| `message_await` | `integer` | no | `default: 10, null: false` |
| `message_limit` | `integer` | no | `default: 10, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `trained_at` | `datetime` | yes | `` |
| `training_error` | `string` | yes | `` |
| `training_failed_at` | `datetime` | yes | `` |
| `scope_mode` | `string` | no | `default: "off", null: false` |
| `business_description` | `text` | yes | `` |
| `allowed_topics` | `text` | yes | `` |
| `disallowed_topics` | `text` | yes | `` |
| `scope_policy_version` | `integer` | no | `default: 0, null: false` |
| `off_topic_message` | `text` | yes | `` |
| `clarification_message` | `text` | yes | `` |
| `knowledge_gap_message` | `text` | yes | `` |
| `web_search_enabled` | `boolean` | no | `default: false, null: false` |
| `web_search_domains` | `text` | yes | `` |
| `context_expansion_radius` | `integer` | no | `default: 0, null: false` |
| `booking_enabled` | `boolean` | no | `default: false, null: false` |
| `booking_conditions` | `text` | yes | `` |
| `booking_label_id` | `bigint` | yes | `` |
| `booking_fields` | `jsonb` | no | `default: [], null: false` |
| `booking_confirmed_message` | `text` | yes | `` |
| `booking_cancelled_message` | `text` | yes | `` |
| `booking_summary_template` | `text` | yes | `` |
| `promotion_offers_enabled` | `boolean` | no | `default: false, null: false` |
| `booking_services` | `jsonb` | no | `default: [], null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_ai_agents_on_account_id"
```
