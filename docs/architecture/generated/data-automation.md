# Data dictionary: automation

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `agent_bot_inboxes` | [db/schema.rb](../../../db/schema.rb#L117) | `force: :cascade` |
| `agent_bots` | [db/schema.rb](../../../db/schema.rb#L126) | `force: :cascade` |
| `automation_rule_pending_executions` | [db/schema.rb](../../../db/schema.rb#L543) | `force: :cascade` |
| `automation_rules` | [db/schema.rb](../../../db/schema.rb#L562) | `force: :cascade` |
| `campaign_recipients` | [db/schema.rb](../../../db/schema.rb#L628) | `force: :cascade` |
| `campaigns` | [db/schema.rb](../../../db/schema.rb#L655) | `force: :cascade` |
| `canned_responses` | [db/schema.rb](../../../db/schema.rb#L682) | `id: :serial, force: :cascade` |
| `csat_survey_responses` | [db/schema.rb](../../../db/schema.rb#L1217) | `force: :cascade` |
| `email_templates` | [db/schema.rb](../../../db/schema.rb#L1366) | `force: :cascade` |
| `macros` | [db/schema.rb](../../../db/schema.rb#L1499) | `force: :cascade` |

## agent_bot_inboxes

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `inbox_id` | `integer` | yes | `` |
| `agent_bot_id` | `integer` | yes | `` |
| `status` | `integer` | yes | `default: 0` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `account_id` | `integer` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
```

## agent_bots

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | yes | `` |
| `description` | `string` | yes | `` |
| `outgoing_url` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `account_id` | `bigint` | yes | `` |
| `bot_type` | `integer` | yes | `default: 0` |
| `bot_config` | `jsonb` | yes | `default: {}` |
| `secret` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_agent_bots_on_account_id"
```

## automation_rule_pending_executions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `automation_rule_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `message_id` | `bigint` | yes | `` |
| `due_at` | `datetime` | no | `null: false` |
| `episode_key` | `string` | no | `null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `skip_reason` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_automation_rule_pending_executions_on_account_id"
t.index ["automation_rule_id", "conversation_id", "episode_key"], name: "uniq_automation_pending_execution_episode", unique: true
t.index ["automation_rule_id"], name: "index_automation_rule_pending_executions_on_automation_rule_id"
t.index ["conversation_id"], name: "index_automation_rule_pending_executions_on_conversation_id"
t.index ["status", "due_at"], name: "index_automation_rule_pending_executions_on_status_and_due_at"
t.index ["status", "updated_at"], name: "index_automation_pending_executions_on_status_and_updated_at"
```

## automation_rules

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `name` | `string` | no | `null: false` |
| `description` | `text` | yes | `` |
| `event_name` | `string` | no | `null: false` |
| `conditions` | `jsonb` | no | `default: "{}", null: false` |
| `actions` | `jsonb` | no | `default: "{}", null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `active` | `boolean` | no | `default: true, null: false` |
| `execution_delay` | `integer` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_automation_rules_on_account_id"
```

## campaign_recipients

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `campaign_id` | `bigint` | no | `null: false` |
| `contact_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `source_id` | `string` | yes | `` |
| `status` | `integer` | no | `default: 0, null: false` |
| `error_code` | `string` | yes | `` |
| `error_title` | `string` | yes | `` |
| `error_message` | `text` | yes | `` |
| `message_content` | `text` | yes | `` |
| `sent_at` | `datetime` | yes | `` |
| `delivered_at` | `datetime` | yes | `` |
| `read_at` | `datetime` | yes | `` |
| `failed_at` | `datetime` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "campaign_id"], name: "index_campaign_recipients_on_account_id_and_campaign_id"
t.index ["account_id"], name: "index_campaign_recipients_on_account_id"
t.index ["campaign_id", "contact_id"], name: "index_campaign_recipients_on_campaign_id_and_contact_id", unique: true
t.index ["campaign_id", "status"], name: "index_campaign_recipients_on_campaign_id_and_status"
t.index ["campaign_id"], name: "index_campaign_recipients_on_campaign_id"
t.index ["contact_id"], name: "index_campaign_recipients_on_contact_id"
t.index ["inbox_id"], name: "index_campaign_recipients_on_inbox_id"
t.index ["source_id"], name: "index_campaign_recipients_on_source_id", unique: true, where: "(source_id IS NOT NULL)"
add_foreign_key "campaign_recipients", "accounts", on_delete: :cascade
add_foreign_key "campaign_recipients", "campaigns", on_delete: :cascade
add_foreign_key "campaign_recipients", "contacts", on_delete: :cascade
add_foreign_key "campaign_recipients", "inboxes", on_delete: :cascade
```

## campaigns

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `display_id` | `integer` | no | `null: false` |
| `title` | `string` | no | `null: false` |
| `description` | `text` | yes | `` |
| `message` | `text` | no | `null: false` |
| `sender_id` | `integer` | yes | `` |
| `enabled` | `boolean` | yes | `default: true` |
| `account_id` | `bigint` | no | `null: false` |
| `inbox_id` | `bigint` | no | `null: false` |
| `trigger_rules` | `jsonb` | yes | `default: {}` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `campaign_type` | `integer` | no | `default: 0, null: false` |
| `campaign_status` | `integer` | no | `default: 0, null: false` |
| `audience` | `jsonb` | yes | `default: []` |
| `scheduled_at` | `datetime` | yes | `precision: nil` |
| `trigger_only_during_business_hours` | `boolean` | yes | `default: false` |
| `template_params` | `jsonb` | yes | `` |
| `started_at` | `datetime` | yes | `` |
| `completed_at` | `datetime` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_campaigns_on_account_id"
t.index ["campaign_status"], name: "index_campaigns_on_campaign_status"
t.index ["campaign_type"], name: "index_campaigns_on_campaign_type"
t.index ["inbox_id"], name: "index_campaigns_on_inbox_id"
t.index ["scheduled_at"], name: "index_campaigns_on_scheduled_at"
```

## canned_responses

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `short_code` | `string` | yes | `` |
| `content` | `text` | yes | `` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
```

## csat_survey_responses

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `message_id` | `bigint` | no | `null: false` |
| `rating` | `integer` | no | `null: false` |
| `feedback_message` | `text` | yes | `` |
| `contact_id` | `bigint` | no | `null: false` |
| `assigned_agent_id` | `bigint` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `csat_review_notes` | `text` | yes | `` |
| `review_notes_updated_at` | `datetime` | yes | `` |
| `review_notes_updated_by_id` | `bigint` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_csat_survey_responses_on_account_id"
t.index ["assigned_agent_id"], name: "index_csat_survey_responses_on_assigned_agent_id"
t.index ["contact_id"], name: "index_csat_survey_responses_on_contact_id"
t.index ["conversation_id"], name: "index_csat_survey_responses_on_conversation_id"
t.index ["message_id"], name: "index_csat_survey_responses_on_message_id", unique: true
t.index ["review_notes_updated_by_id"], name: "index_csat_survey_responses_on_review_notes_updated_by_id"
```

## email_templates

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `body` | `text` | no | `null: false` |
| `account_id` | `integer` | yes | `` |
| `template_type` | `integer` | yes | `default: 1` |
| `locale` | `integer` | no | `default: 0, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `inbox_id` | `integer` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "name", "template_type", "locale"], name: "index_email_templates_on_account_scope", unique: true, where: "((account_id IS NOT NULL) AND (inbox_id IS NULL))"
t.index ["inbox_id", "name", "template_type", "locale"], name: "index_email_templates_on_inbox_scope", unique: true, where: "(inbox_id IS NOT NULL)"
t.index ["inbox_id"], name: "index_email_templates_on_inbox_id"
t.index ["name", "template_type", "locale"], name: "index_email_templates_on_installation_scope", unique: true, where: "((account_id IS NULL) AND (inbox_id IS NULL))"
```

## macros

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `name` | `string` | no | `null: false` |
| `visibility` | `integer` | yes | `default: 0` |
| `created_by_id` | `bigint` | yes | `` |
| `updated_by_id` | `bigint` | yes | `` |
| `actions` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_macros_on_account_id"
```
