# Data dictionary: legacy

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `account_saml_settings` | [db/schema.rb](../../../db/schema.rb#L31) | `force: :cascade` |
| `agent_capacity_policies` | [db/schema.rb](../../../db/schema.rb#L139) | `force: :cascade` |
| `applied_slas` | [db/schema.rb](../../../db/schema.rb#L432) | `force: :cascade` |
| `article_embeddings` | [db/schema.rb](../../../db/schema.rb#L446) | `force: :cascade` |
| `calls` | [db/schema.rb](../../../db/schema.rb#L603) | `force: :cascade` |
| `captain_assistant_responses` | [db/schema.rb](../../../db/schema.rb#L690) | `force: :cascade` |
| `captain_assistants` | [db/schema.rb](../../../db/schema.rb#L709) | `force: :cascade` |
| `captain_custom_tools` | [db/schema.rb](../../../db/schema.rb#L721) | `force: :cascade` |
| `captain_documents` | [db/schema.rb](../../../db/schema.rb#L740) | `force: :cascade` |
| `captain_faq_observations` | [db/schema.rb](../../../db/schema.rb#L761) | `force: :cascade` |
| `captain_faq_suggestions` | [db/schema.rb](../../../db/schema.rb#L777) | `force: :cascade` |
| `captain_inboxes` | [db/schema.rb](../../../db/schema.rb#L794) | `force: :cascade` |
| `captain_message_reports` | [db/schema.rb](../../../db/schema.rb#L804) | `force: :cascade` |
| `captain_scenarios` | [db/schema.rb](../../../db/schema.rb#L819) | `force: :cascade` |
| `companies` | [db/schema.rb](../../../db/schema.rb#L1038) | `force: :cascade` |
| `conversation_outcomes` | [db/schema.rb](../../../db/schema.rb#L1101) | `force: :cascade` |
| `copilot_messages` | [db/schema.rb](../../../db/schema.rb#L1194) | `force: :cascade` |
| `copilot_threads` | [db/schema.rb](../../../db/schema.rb#L1205) | `force: :cascade` |
| `custom_roles` | [db/schema.rb](../../../db/schema.rb#L1267) | `force: :cascade` |
| `inbox_capacity_limits` | [db/schema.rb](../../../db/schema.rb#L1398) | `force: :cascade` |
| `sla_events` | [db/schema.rb](../../../db/schema.rb#L1713) | `force: :cascade` |
| `sla_policies` | [db/schema.rb](../../../db/schema.rb#L1730) | `force: :cascade` |

## account_saml_settings

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `sso_url` | `string` | yes | `` |
| `certificate` | `text` | yes | `` |
| `sp_entity_id` | `string` | yes | `` |
| `idp_entity_id` | `string` | yes | `` |
| `role_mappings` | `json` | yes | `default: {}` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_account_saml_settings_on_account_id"
```

## agent_capacity_policies

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `name` | `string` | no | `limit: 255, null: false` |
| `description` | `text` | yes | `` |
| `exclusion_rules` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_agent_capacity_policies_on_account_id"
```

## applied_slas

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `sla_policy_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `sla_status` | `integer` | yes | `default: 0` |
| `completed_at` | `datetime` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "sla_policy_id", "conversation_id"], name: "index_applied_slas_on_account_sla_policy_conversation", unique: true
t.index ["account_id"], name: "index_applied_slas_on_account_id"
t.index ["conversation_id"], name: "index_applied_slas_on_conversation_id"
t.index ["sla_policy_id"], name: "index_applied_slas_on_sla_policy_id"
```

## article_embeddings

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `article_id` | `bigint` | no | `null: false` |
| `term` | `text` | no | `null: false` |
| `embedding` | `vector` | yes | `limit: 1536` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["embedding"], name: "index_article_embeddings_on_embedding", using: :ivfflat
```

## calls

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `contact_id` | `bigint` | no | `null: false` |
| `message_id` | `bigint` | yes | `` |
| `accepted_by_agent_id` | `bigint` | yes | `` |
| `provider_call_id` | `string` | no | `null: false` |
| `provider` | `integer` | no | `default: 0, null: false` |
| `direction` | `integer` | no | `null: false` |
| `status` | `string` | no | `default: "ringing", null: false` |
| `started_at` | `datetime` | yes | `` |
| `duration_seconds` | `integer` | yes | `` |
| `end_reason` | `string` | yes | `` |
| `meta` | `jsonb` | yes | `default: {}` |
| `transcript` | `text` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "contact_id"], name: "index_calls_on_account_id_and_contact_id"
t.index ["account_id", "conversation_id"], name: "index_calls_on_account_id_and_conversation_id"
t.index ["account_id", "created_at"], name: "index_calls_on_account_id_and_created_at"
t.index ["message_id"], name: "index_calls_on_message_id"
t.index ["provider", "provider_call_id"], name: "index_calls_on_provider_and_provider_call_id", unique: true
```

## captain_assistant_responses

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `question` | `string` | no | `null: false` |
| `answer` | `text` | no | `null: false` |
| `embedding` | `vector` | yes | `limit: 1536` |
| `assistant_id` | `bigint` | no | `null: false` |
| `documentable_id` | `bigint` | yes | `` |
| `account_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `status` | `integer` | no | `default: 1, null: false` |
| `documentable_type` | `string` | yes | `` |
| `edited` | `boolean` | no | `default: false, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_captain_assistant_responses_on_account_id"
t.index ["assistant_id"], name: "index_captain_assistant_responses_on_assistant_id"
t.index ["documentable_id", "documentable_type"], name: "idx_cap_asst_resp_on_documentable"
t.index ["embedding"], name: "vector_idx_knowledge_entries_embedding", using: :ivfflat
t.index ["status"], name: "index_captain_assistant_responses_on_status"
```

## captain_assistants

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `description` | `text` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `config` | `jsonb` | no | `default: {}, null: false` |
| `response_guidelines` | `jsonb` | yes | `default: []` |
| `guardrails` | `jsonb` | yes | `default: []` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_captain_assistants_on_account_id"
```

## captain_custom_tools

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `slug` | `string` | no | `null: false` |
| `title` | `string` | no | `null: false` |
| `description` | `text` | yes | `` |
| `http_method` | `string` | no | `default: "GET", null: false` |
| `endpoint_url` | `text` | no | `null: false` |
| `request_template` | `text` | yes | `` |
| `response_template` | `text` | yes | `` |
| `auth_type` | `string` | yes | `default: "none"` |
| `auth_config` | `jsonb` | yes | `default: {}` |
| `param_schema` | `jsonb` | yes | `default: []` |
| `enabled` | `boolean` | no | `default: true, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "slug"], name: "index_captain_custom_tools_on_account_id_and_slug", unique: true
t.index ["account_id"], name: "index_captain_custom_tools_on_account_id"
```

## captain_documents

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | yes | `` |
| `external_link` | `text` | no | `null: false` |
| `content` | `text` | yes | `` |
| `assistant_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `metadata` | `jsonb` | yes | `default: {}` |
| `sync_status` | `integer` | yes | `` |
| `last_synced_at` | `datetime` | yes | `` |
| `last_sync_attempted_at` | `datetime` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index "assistant_id, md5(external_link)", name: "idx_captain_documents_on_assistant_id_and_external_link_md5", unique: true
t.index ["account_id", "assistant_id", "sync_status", "last_synced_at"], name: "idx_captain_documents_on_account_assistant_sync_stats"
t.index ["account_id", "sync_status"], name: "index_captain_documents_on_account_id_and_sync_status"
t.index ["account_id"], name: "index_captain_documents_on_account_id"
t.index ["assistant_id"], name: "index_captain_documents_on_assistant_id"
t.index ["status"], name: "index_captain_documents_on_status"
```

## captain_faq_observations

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `faq_suggestion_id` | `bigint` | yes | `` |
| `generated_question` | `string` | no | `null: false` |
| `generated_answer` | `text` | no | `null: false` |
| `language` | `string` | no | `default: "en", null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_captain_faq_observations_on_account_id"
t.index ["conversation_id", "faq_suggestion_id"], name: "idx_captain_faq_observations_on_conversation_and_suggestion", unique: true, where: "(faq_suggestion_id IS NOT NULL)"
t.index ["conversation_id"], name: "index_captain_faq_observations_on_conversation_id"
t.index ["faq_suggestion_id"], name: "index_captain_faq_observations_on_faq_suggestion_id"
```

## captain_faq_suggestions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `question` | `string` | no | `null: false` |
| `answer` | `text` | no | `null: false` |
| `embedding` | `vector` | yes | `limit: 1536` |
| `assistant_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `language` | `string` | no | `default: "en", null: false` |
| `source_count` | `integer` | no | `default: 0, null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "assistant_id", "status", "language"], name: "idx_cap_faq_suggestions_on_account_assistant_status_language"
t.index ["account_id"], name: "index_captain_faq_suggestions_on_account_id"
t.index ["assistant_id"], name: "index_captain_faq_suggestions_on_assistant_id"
t.index ["embedding"], name: "vector_idx_captain_faq_suggestions_embedding", opclass: :vector_cosine_ops, using: :ivfflat
```

## captain_inboxes

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `captain_assistant_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["captain_assistant_id", "inbox_id"], name: "index_captain_inboxes_on_captain_assistant_id_and_inbox_id", unique: true
t.index ["captain_assistant_id"], name: "index_captain_inboxes_on_captain_assistant_id"
t.index ["inbox_id"], name: "index_captain_inboxes_on_inbox_id"
```

## captain_message_reports

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `message_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |
| `report_reason` | `string` | no | `null: false` |
| `description` | `text` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_captain_message_reports_on_account_id"
t.index ["conversation_id"], name: "index_captain_message_reports_on_conversation_id"
t.index ["message_id"], name: "index_captain_message_reports_on_message_id"
t.index ["user_id"], name: "index_captain_message_reports_on_user_id"
```

## captain_scenarios

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `title` | `string` | yes | `` |
| `description` | `text` | yes | `` |
| `instruction` | `text` | yes | `` |
| `tools` | `jsonb` | yes | `default: []` |
| `enabled` | `boolean` | no | `default: true, null: false` |
| `assistant_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_captain_scenarios_on_account_id"
t.index ["assistant_id", "enabled"], name: "index_captain_scenarios_on_assistant_id_and_enabled"
t.index ["assistant_id"], name: "index_captain_scenarios_on_assistant_id"
t.index ["enabled"], name: "index_captain_scenarios_on_enabled"
```

## companies

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `domain` | `string` | yes | `` |
| `description` | `text` | yes | `` |
| `account_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `contacts_count` | `integer` | yes | `` |
| `additional_attributes` | `jsonb` | yes | `default: {}` |
| `custom_attributes` | `jsonb` | yes | `default: {}` |
| `last_activity_at` | `datetime` | yes | `precision: nil` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "domain"], name: "index_companies_on_account_and_domain", unique: true, where: "(domain IS NOT NULL)"
t.index ["account_id"], name: "index_companies_on_account_id"
t.index ["name", "account_id"], name: "index_companies_on_name_and_account_id"
```

## conversation_outcomes

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `assistant_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `first_captain_reply_at` | `datetime` | yes | `` |
| `last_captain_reply_at` | `datetime` | yes | `` |
| `captain_reply_count` | `integer` | no | `default: 0, null: false` |
| `first_human_reply_at` | `datetime` | yes | `` |
| `handoff_at` | `datetime` | yes | `` |
| `handoff_reason_category` | `string` | yes | `` |
| `resolved_at` | `datetime` | yes | `` |
| `csat_rating` | `integer` | yes | `` |
| `csat_received_at` | `datetime` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `episode_trigger` | `string` | no | `default: "initial", null: false` |
| `started_at` | `datetime` | no | `null: false` |
| `ended_at` | `datetime` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "assistant_id", "handoff_at"], name: "idx_conversation_outcomes_on_assistant_handoff_at"
t.index ["account_id", "assistant_id", "resolved_at"], name: "idx_conversation_outcomes_on_assistant_resolved_at"
t.index ["account_id", "assistant_id", "started_at"], name: "idx_conversation_outcomes_on_assistant_started_at"
t.index ["account_id", "conversation_id", "started_at"], name: "idx_conversation_outcomes_unique_boundary", unique: true
t.index ["account_id", "conversation_id"], name: "idx_conversation_outcomes_initial_episode", unique: true, where: "((episode_trigger)::text = 'initial'::text)"
t.index ["account_id", "conversation_id"], name: "idx_conversation_outcomes_open_episode", unique: true, where: "(ended_at IS NULL)"
t.index ["account_id"], name: "index_conversation_outcomes_on_account_id"
t.index ["assistant_id"], name: "index_conversation_outcomes_on_assistant_id"
t.index ["conversation_id"], name: "index_conversation_outcomes_on_conversation_id"
t.index ["inbox_id"], name: "index_conversation_outcomes_on_inbox_id"
```

## copilot_messages

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `copilot_thread_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `message` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `message_type` | `integer` | yes | `default: 0` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_copilot_messages_on_account_id"
t.index ["copilot_thread_id"], name: "index_copilot_messages_on_copilot_thread_id"
```

## copilot_threads

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `title` | `string` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `assistant_id` | `integer` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_copilot_threads_on_account_id"
t.index ["assistant_id"], name: "index_copilot_threads_on_assistant_id"
t.index ["user_id"], name: "index_copilot_threads_on_user_id"
```

## custom_roles

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | yes | `` |
| `description` | `string` | yes | `` |
| `account_id` | `bigint` | no | `null: false` |
| `permissions` | `text` | yes | `default: [], array: true` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_custom_roles_on_account_id"
```

## inbox_capacity_limits

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `agent_capacity_policy_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `conversation_limit` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["agent_capacity_policy_id", "inbox_id"], name: "idx_on_agent_capacity_policy_id_inbox_id_71c7ec4caf", unique: true
t.index ["agent_capacity_policy_id"], name: "index_inbox_capacity_limits_on_agent_capacity_policy_id"
t.index ["inbox_id"], name: "index_inbox_capacity_limits_on_inbox_id"
```

## sla_events

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `applied_sla_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `sla_policy_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `event_type` | `integer` | yes | `` |
| `meta` | `jsonb` | yes | `default: {}` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_sla_events_on_account_id"
t.index ["applied_sla_id"], name: "index_sla_events_on_applied_sla_id"
t.index ["conversation_id"], name: "index_sla_events_on_conversation_id"
t.index ["inbox_id"], name: "index_sla_events_on_inbox_id"
t.index ["sla_policy_id"], name: "index_sla_events_on_sla_policy_id"
```

## sla_policies

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `first_response_time_threshold` | `float` | yes | `` |
| `next_response_time_threshold` | `float` | yes | `` |
| `only_during_business_hours` | `boolean` | yes | `default: false` |
| `account_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `description` | `string` | yes | `` |
| `resolution_time_threshold` | `float` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_sla_policies_on_account_id"
```
