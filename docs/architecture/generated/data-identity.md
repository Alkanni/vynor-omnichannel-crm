# Data dictionary: identity

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `access_tokens` | [db/schema.rb](../../../db/schema.rb#L21) | `force: :cascade` |
| `account_users` | [db/schema.rb](../../../db/schema.rb#L43) | `force: :cascade` |
| `accounts` | [db/schema.rb](../../../db/schema.rb#L62) | `id: :serial, force: :cascade` |
| `agent_sessions` | [db/schema.rb](../../../db/schema.rb#L149) | `force: :cascade` |
| `leaves` | [db/schema.rb](../../../db/schema.rb#L1481) | `force: :cascade` |
| `team_members` | [db/schema.rb](../../../db/schema.rb#L1769) | `force: :cascade` |
| `teams` | [db/schema.rb](../../../db/schema.rb#L1779) | `force: :cascade` |
| `user_sessions` | [db/schema.rb](../../../db/schema.rb#L1792) | `force: :cascade` |
| `users` | [db/schema.rb](../../../db/schema.rb#L1812) | `id: :serial, force: :cascade` |

## access_tokens

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `owner_type` | `string` | yes | `` |
| `owner_id` | `bigint` | yes | `` |
| `token` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["owner_type", "owner_id"], name: "index_access_tokens_on_owner_type_and_owner_id"
t.index ["token"], name: "index_access_tokens_on_token", unique: true
```

## account_users

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | yes | `` |
| `user_id` | `bigint` | yes | `` |
| `role` | `integer` | yes | `default: 0` |
| `inviter_id` | `bigint` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `active_at` | `datetime` | yes | `precision: nil` |
| `availability` | `integer` | no | `default: 0, null: false` |
| `auto_offline` | `boolean` | no | `default: true, null: false` |
| `custom_role_id` | `bigint` | yes | `` |
| `agent_capacity_policy_id` | `bigint` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "user_id"], name: "uniq_user_id_per_account_id", unique: true
t.index ["account_id"], name: "index_account_users_on_account_id"
t.index ["agent_capacity_policy_id"], name: "index_account_users_on_agent_capacity_policy_id"
t.index ["custom_role_id"], name: "index_account_users_on_custom_role_id"
t.index ["user_id"], name: "index_account_users_on_user_id"
```

## accounts

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `locale` | `integer` | yes | `default: 0` |
| `domain` | `string` | yes | `limit: 100` |
| `support_email` | `string` | yes | `limit: 100` |
| `feature_flags` | `bigint` | no | `default: 0, null: false` |
| `auto_resolve_duration` | `integer` | yes | `` |
| `limits` | `jsonb` | yes | `default: {}` |
| `custom_attributes` | `jsonb` | yes | `default: {}` |
| `status` | `integer` | yes | `default: 0` |
| `internal_attributes` | `jsonb` | no | `default: {}, null: false` |
| `settings` | `jsonb` | yes | `default: {}` |
| `feature_flags_ext_1` | `bigint` | no | `default: 0, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["status"], name: "index_accounts_on_status"
```

## agent_sessions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `session_type` | `integer` | no | `null: false` |
| `subject_type` | `string` | no | `null: false` |
| `subject_id` | `bigint` | no | `null: false` |
| `result_type` | `string` | yes | `` |
| `result_id` | `bigint` | yes | `` |
| `account_id` | `bigint` | no | `null: false` |
| `assistant_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | yes | `` |
| `llm_model` | `string` | yes | `` |
| `credits_consumed` | `float` | yes | `` |
| `faq_ids` | `jsonb` | yes | `default: []` |
| `document_ids` | `jsonb` | yes | `default: []` |
| `scenario_ids` | `jsonb` | yes | `default: []` |
| `run_context` | `jsonb` | yes | `default: {}` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `cited_document_ids` | `jsonb` | no | `default: [], null: false` |
| `used_faq_ids` | `jsonb` | no | `default: [], null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "result_type", "result_id"], name: "idx_on_account_id_result_type_result_id_ca66c00cd7"
t.index ["account_id", "session_type", "created_at"], name: "idx_on_account_id_session_type_created_at_c20a14bd4e"
t.index ["account_id", "subject_type", "subject_id"], name: "idx_on_account_id_subject_type_subject_id_6d60963b3d"
t.index ["account_id"], name: "index_agent_sessions_on_account_id"
t.index ["assistant_id"], name: "index_agent_sessions_on_assistant_id"
t.index ["cited_document_ids"], name: "index_agent_sessions_on_cited_document_ids", using: :gin
t.index ["document_ids"], name: "index_agent_sessions_on_document_ids", using: :gin
t.index ["used_faq_ids"], name: "index_agent_sessions_on_used_faq_ids", using: :gin
t.index ["user_id"], name: "index_agent_sessions_on_user_id"
```

## leaves

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |
| `start_date` | `date` | no | `null: false` |
| `end_date` | `date` | no | `null: false` |
| `leave_type` | `integer` | no | `default: 0, null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `reason` | `text` | yes | `` |
| `approved_by_id` | `bigint` | yes | `` |
| `approved_at` | `datetime` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "status"], name: "index_leaves_on_account_id_and_status"
t.index ["account_id"], name: "index_leaves_on_account_id"
t.index ["approved_by_id"], name: "index_leaves_on_approved_by_id"
t.index ["user_id"], name: "index_leaves_on_user_id"
```

## team_members

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `team_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["team_id", "user_id"], name: "index_team_members_on_team_id_and_user_id", unique: true
t.index ["team_id"], name: "index_team_members_on_team_id"
t.index ["user_id"], name: "index_team_members_on_user_id"
```

## teams

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `description` | `text` | yes | `` |
| `allow_auto_assign` | `boolean` | yes | `default: true` |
| `account_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `icon` | `string` | yes | `default: ""` |
| `icon_color` | `string` | yes | `default: ""` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_teams_on_account_id"
t.index ["name", "account_id"], name: "index_teams_on_name_and_account_id", unique: true
```

## user_sessions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `user_id` | `bigint` | no | `null: false` |
| `client_id` | `string` | no | `null: false` |
| `ip_address` | `string` | yes | `` |
| `user_agent` | `string` | yes | `` |
| `browser_name` | `string` | yes | `` |
| `browser_version` | `string` | yes | `` |
| `device_name` | `string` | yes | `` |
| `platform_name` | `string` | yes | `` |
| `platform_version` | `string` | yes | `` |
| `city` | `string` | yes | `` |
| `country` | `string` | yes | `` |
| `country_code` | `string` | yes | `` |
| `last_activity_at` | `datetime` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["user_id", "client_id"], name: "index_user_sessions_on_user_id_and_client_id", unique: true
t.index ["user_id"], name: "index_user_sessions_on_user_id"
add_foreign_key "user_sessions", "users"
```

## users

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `provider` | `string` | no | `default: "email", null: false` |
| `uid` | `string` | no | `default: "", null: false` |
| `encrypted_password` | `string` | no | `default: "", null: false` |
| `reset_password_token` | `string` | yes | `` |
| `reset_password_sent_at` | `datetime` | yes | `precision: nil` |
| `remember_created_at` | `datetime` | yes | `precision: nil` |
| `sign_in_count` | `integer` | no | `default: 0, null: false` |
| `current_sign_in_at` | `datetime` | yes | `precision: nil` |
| `last_sign_in_at` | `datetime` | yes | `precision: nil` |
| `current_sign_in_ip` | `string` | yes | `` |
| `last_sign_in_ip` | `string` | yes | `` |
| `confirmation_token` | `string` | yes | `` |
| `confirmed_at` | `datetime` | yes | `precision: nil` |
| `confirmation_sent_at` | `datetime` | yes | `precision: nil` |
| `unconfirmed_email` | `string` | yes | `` |
| `name` | `string` | no | `null: false` |
| `display_name` | `string` | yes | `` |
| `email` | `string` | yes | `` |
| `tokens` | `json` | yes | `` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `pubsub_token` | `string` | yes | `` |
| `availability` | `integer` | yes | `default: 0` |
| `ui_settings` | `jsonb` | yes | `default: {}` |
| `custom_attributes` | `jsonb` | yes | `default: {}` |
| `type` | `string` | yes | `` |
| `message_signature` | `text` | yes | `` |
| `otp_secret` | `string` | yes | `` |
| `consumed_timestep` | `integer` | yes | `` |
| `otp_required_for_login` | `boolean` | yes | `default: false` |
| `otp_backup_codes` | `text` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["email"], name: "index_users_on_email"
t.index ["otp_required_for_login"], name: "index_users_on_otp_required_for_login"
t.index ["otp_secret"], name: "index_users_on_otp_secret", unique: true
t.index ["pubsub_token"], name: "index_users_on_pubsub_token", unique: true
t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
t.index ["uid", "provider"], name: "index_users_on_uid_and_provider", unique: true
```
