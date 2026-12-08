# Data dictionary: conversations

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `attachments` | [db/schema.rb](../../../db/schema.rb#L501) | `id: :serial, force: :cascade` |
| `contact_inboxes` | [db/schema.rb](../../../db/schema.rb#L1054) | `force: :cascade` |
| `contacts` | [db/schema.rb](../../../db/schema.rb#L1069) | `id: :serial, force: :cascade` |
| `conversation_participants` | [db/schema.rb](../../../db/schema.rb#L1132) | `force: :cascade` |
| `conversations` | [db/schema.rb](../../../db/schema.rb#L1144) | `id: :serial, force: :cascade` |
| `mentions` | [db/schema.rb](../../../db/schema.rb#L1511) | `force: :cascade` |
| `messages` | [db/schema.rb](../../../db/schema.rb#L1524) | `id: :serial, force: :cascade` |
| `notes` | [db/schema.rb](../../../db/schema.rb#L1558) | `force: :cascade` |

## attachments

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `file_type` | `integer` | yes | `default: 0` |
| `external_url` | `string` | yes | `` |
| `coordinates_lat` | `float` | yes | `default: 0.0` |
| `coordinates_long` | `float` | yes | `default: 0.0` |
| `message_id` | `integer` | no | `null: false` |
| `account_id` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `fallback_title` | `string` | yes | `` |
| `extension` | `string` | yes | `` |
| `meta` | `jsonb` | yes | `default: {}` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_attachments_on_account_id"
t.index ["message_id"], name: "index_attachments_on_message_id"
```

## contact_inboxes

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `contact_id` | `bigint` | yes | `` |
| `inbox_id` | `bigint` | yes | `` |
| `source_id` | `text` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `hmac_verified` | `boolean` | yes | `default: false` |
| `pubsub_token` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["contact_id"], name: "index_contact_inboxes_on_contact_id"
t.index ["inbox_id", "source_id"], name: "index_contact_inboxes_on_inbox_id_and_source_id", unique: true
t.index ["inbox_id"], name: "index_contact_inboxes_on_inbox_id"
t.index ["pubsub_token"], name: "index_contact_inboxes_on_pubsub_token", unique: true
t.index ["source_id"], name: "index_contact_inboxes_on_source_id"
```

## contacts

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | yes | `default: ""` |
| `email` | `string` | yes | `` |
| `phone_number` | `string` | yes | `` |
| `account_id` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `additional_attributes` | `jsonb` | yes | `default: {}` |
| `identifier` | `string` | yes | `` |
| `custom_attributes` | `jsonb` | yes | `default: {}` |
| `last_activity_at` | `datetime` | yes | `precision: nil` |
| `contact_type` | `integer` | yes | `default: 0` |
| `middle_name` | `string` | yes | `default: ""` |
| `last_name` | `string` | yes | `default: ""` |
| `location` | `string` | yes | `default: ""` |
| `country_code` | `string` | yes | `default: ""` |
| `blocked` | `boolean` | no | `default: false, null: false` |
| `company_id` | `bigint` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index "lower((email)::text), account_id", name: "index_contacts_on_lower_email_account_id"
t.index ["account_id", "contact_type"], name: "index_contacts_on_account_id_and_contact_type"
t.index ["account_id", "email", "phone_number", "identifier"], name: "index_contacts_on_nonempty_fields", where: "(((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text))"
t.index ["account_id", "last_activity_at"], name: "index_contacts_on_account_id_and_last_activity_at", order: { last_activity_at: "DESC NULLS LAST" }
t.index ["account_id"], name: "index_contacts_on_account_id"
t.index ["account_id"], name: "index_resolved_contact_account_id", where: "(((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text))"
t.index ["blocked"], name: "index_contacts_on_blocked"
t.index ["company_id"], name: "index_contacts_on_company_id"
t.index ["email", "account_id"], name: "uniq_email_per_account_contact", unique: true
t.index ["identifier", "account_id"], name: "uniq_identifier_per_account_contact", unique: true
t.index ["name", "email", "phone_number", "identifier"], name: "index_contacts_on_name_email_phone_number_identifier", opclass: :gin_trgm_ops, using: :gin
t.index ["phone_number", "account_id"], name: "index_contacts_on_phone_number_and_account_id"
```

## conversation_participants

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_conversation_participants_on_account_id"
t.index ["conversation_id"], name: "index_conversation_participants_on_conversation_id"
t.index ["user_id", "conversation_id"], name: "index_conversation_participants_on_user_id_and_conversation_id", unique: true
t.index ["user_id"], name: "index_conversation_participants_on_user_id"
```

## conversations

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `inbox_id` | `integer` | no | `null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `assignee_id` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `contact_id` | `bigint` | yes | `` |
| `display_id` | `integer` | no | `null: false` |
| `contact_last_seen_at` | `datetime` | yes | `precision: nil` |
| `agent_last_seen_at` | `datetime` | yes | `precision: nil` |
| `additional_attributes` | `jsonb` | yes | `default: {}` |
| `contact_inbox_id` | `bigint` | yes | `` |
| `uuid` | `uuid` | no | `default: -> { "gen_random_uuid()" }, null: false` |
| `identifier` | `string` | yes | `` |
| `last_activity_at` | `datetime` | no | `precision: nil, default: -> { "CURRENT_TIMESTAMP" }, null: false` |
| `team_id` | `bigint` | yes | `` |
| `campaign_id` | `bigint` | yes | `` |
| `snoozed_until` | `datetime` | yes | `precision: nil` |
| `custom_attributes` | `jsonb` | yes | `default: {}` |
| `assignee_last_seen_at` | `datetime` | yes | `precision: nil` |
| `first_reply_created_at` | `datetime` | yes | `precision: nil` |
| `priority` | `integer` | yes | `` |
| `sla_policy_id` | `bigint` | yes | `` |
| `waiting_since` | `datetime` | yes | `` |
| `cached_label_list` | `text` | yes | `` |
| `assignee_agent_bot_id` | `bigint` | yes | `` |
| `ai_assignee_type` | `string` | yes | `` |
| `status_changed_at` | `datetime` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "display_id"], name: "index_conversations_on_account_id_and_display_id", unique: true
t.index ["account_id", "id"], name: "index_conversations_on_id_and_account_id"
t.index ["account_id", "inbox_id", "status", "assignee_id"], name: "conv_acid_inbid_stat_asgnid_idx"
t.index ["account_id", "status", "created_at"], name: "index_conversations_on_account_id_status_created_at"
t.index ["account_id"], name: "index_conversations_on_account_id"
t.index ["assignee_id", "account_id"], name: "index_conversations_on_assignee_id_and_account_id"
t.index ["campaign_id"], name: "index_conversations_on_campaign_id"
t.index ["contact_id"], name: "index_conversations_on_contact_id"
t.index ["contact_inbox_id"], name: "index_conversations_on_contact_inbox_id"
t.index ["created_at"], name: "index_conversations_on_created_at"
t.index ["first_reply_created_at"], name: "index_conversations_on_first_reply_created_at"
t.index ["identifier", "account_id"], name: "index_conversations_on_identifier_and_account_id"
t.index ["inbox_id"], name: "index_conversations_on_inbox_id"
t.index ["priority"], name: "index_conversations_on_priority"
t.index ["status", "account_id"], name: "index_conversations_on_status_and_account_id"
t.index ["status", "priority"], name: "index_conversations_on_status_and_priority"
t.index ["team_id"], name: "index_conversations_on_team_id"
t.index ["uuid"], name: "index_conversations_on_uuid", unique: true
t.index ["waiting_since"], name: "index_conversations_on_waiting_since"
```

## mentions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `user_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `mentioned_at` | `datetime` | no | `precision: nil, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_mentions_on_account_id"
t.index ["conversation_id"], name: "index_mentions_on_conversation_id"
t.index ["user_id", "conversation_id"], name: "index_mentions_on_user_id_and_conversation_id", unique: true
t.index ["user_id"], name: "index_mentions_on_user_id"
```

## messages

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `content` | `text` | yes | `` |
| `account_id` | `integer` | no | `null: false` |
| `inbox_id` | `integer` | no | `null: false` |
| `conversation_id` | `integer` | no | `null: false` |
| `message_type` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `private` | `boolean` | no | `default: false, null: false` |
| `status` | `integer` | yes | `default: 0` |
| `source_id` | `text` | yes | `` |
| `content_type` | `integer` | no | `default: 0, null: false` |
| `content_attributes` | `json` | yes | `default: {}` |
| `sender_type` | `string` | yes | `` |
| `sender_id` | `bigint` | yes | `` |
| `external_source_ids` | `jsonb` | yes | `default: {}` |
| `additional_attributes` | `jsonb` | yes | `default: {}` |
| `processed_message_content` | `text` | yes | `` |
| `sentiment` | `jsonb` | yes | `default: {}` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index "((additional_attributes -> 'campaign_id'::text))", name: "index_messages_on_additional_attributes_campaign_id", using: :gin
t.index ["account_id", "content_type", "created_at"], name: "idx_messages_account_content_created"
t.index ["account_id", "created_at", "message_type"], name: "index_messages_on_account_created_type"
t.index ["account_id", "inbox_id"], name: "index_messages_on_account_id_and_inbox_id"
t.index ["account_id"], name: "index_messages_on_account_id"
t.index ["content"], name: "index_messages_on_content", opclass: :gin_trgm_ops, using: :gin
t.index ["conversation_id", "account_id", "message_type", "created_at"], name: "index_messages_on_conversation_account_type_created"
t.index ["conversation_id"], name: "index_messages_on_conversation_id"
t.index ["created_at"], name: "index_messages_on_created_at"
t.index ["inbox_id"], name: "index_messages_on_inbox_id"
t.index ["sender_type", "sender_id", "created_at"], name: "index_messages_on_sender_and_created"
t.index ["sender_type", "sender_id"], name: "index_messages_on_sender_type_and_sender_id"
t.index ["source_id"], name: "index_messages_on_source_id"
```

## notes

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `content` | `text` | no | `null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `contact_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_notes_on_account_id"
t.index ["contact_id"], name: "index_notes_on_contact_id"
t.index ["user_id"], name: "index_notes_on_user_id"
```
