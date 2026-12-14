# Data dictionary: channels

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `assignment_policies` | [db/schema.rb](../../../db/schema.rb#L504) | `force: :cascade` |
| `channel_api` | [db/schema.rb](../../../db/schema.rb#L876) | `force: :cascade` |
| `channel_email` | [db/schema.rb](../../../db/schema.rb#L890) | `force: :cascade` |
| `channel_facebook_pages` | [db/schema.rb](../../../db/schema.rb#L920) | `id: :serial, force: :cascade` |
| `channel_instagram` | [db/schema.rb](../../../db/schema.rb#L933) | `force: :cascade` |
| `channel_line` | [db/schema.rb](../../../db/schema.rb#L944) | `force: :cascade` |
| `channel_sms` | [db/schema.rb](../../../db/schema.rb#L954) | `force: :cascade` |
| `channel_telegram` | [db/schema.rb](../../../db/schema.rb#L964) | `force: :cascade` |
| `channel_tiktok` | [db/schema.rb](../../../db/schema.rb#L975) | `force: :cascade` |
| `channel_twilio_sms` | [db/schema.rb](../../../db/schema.rb#L988) | `force: :cascade` |
| `channel_twitter_profiles` | [db/schema.rb](../../../db/schema.rb#L1009) | `force: :cascade` |
| `channel_web_widgets` | [db/schema.rb](../../../db/schema.rb#L1020) | `id: :serial, force: :cascade` |
| `channel_whatsapp` | [db/schema.rb](../../../db/schema.rb#L1041) | `force: :cascade` |
| `inbox_assignment_policies` | [db/schema.rb](../../../db/schema.rb#L1409) | `force: :cascade` |
| `inbox_members` | [db/schema.rb](../../../db/schema.rb#L1429) | `id: :serial, force: :cascade` |
| `inboxes` | [db/schema.rb](../../../db/schema.rb#L1438) | `id: :serial, force: :cascade` |
| `working_hours` | [db/schema.rb](../../../db/schema.rb#L1885) | `force: :cascade` |

## assignment_policies

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `name` | `string` | no | `limit: 255, null: false` |
| `description` | `text` | yes | `` |
| `assignment_order` | `integer` | no | `default: 0, null: false` |
| `conversation_priority` | `integer` | no | `default: 0, null: false` |
| `fair_distribution_limit` | `integer` | no | `default: 100, null: false` |
| `fair_distribution_window` | `integer` | no | `default: 3600, null: false` |
| `enabled` | `boolean` | no | `default: true, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `exclude_older_than_hours` | `integer` | yes | `default: 168` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "name"], name: "index_assignment_policies_on_account_id_and_name", unique: true
t.index ["account_id"], name: "index_assignment_policies_on_account_id"
t.index ["enabled"], name: "index_assignment_policies_on_enabled"
```

## channel_api

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `webhook_url` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `identifier` | `string` | yes | `` |
| `hmac_token` | `string` | yes | `` |
| `hmac_mandatory` | `boolean` | yes | `default: false` |
| `additional_attributes` | `jsonb` | yes | `default: {}` |
| `secret` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["hmac_token"], name: "index_channel_api_on_hmac_token", unique: true
t.index ["identifier"], name: "index_channel_api_on_identifier", unique: true
```

## channel_email

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `email` | `string` | no | `null: false` |
| `forward_to_email` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `imap_enabled` | `boolean` | yes | `default: false` |
| `imap_address` | `string` | yes | `default: ""` |
| `imap_port` | `integer` | yes | `default: 0` |
| `imap_login` | `string` | yes | `default: ""` |
| `imap_password` | `string` | yes | `default: ""` |
| `imap_enable_ssl` | `boolean` | yes | `default: true` |
| `smtp_enabled` | `boolean` | yes | `default: false` |
| `smtp_address` | `string` | yes | `default: ""` |
| `smtp_port` | `integer` | yes | `default: 0` |
| `smtp_login` | `string` | yes | `default: ""` |
| `smtp_password` | `string` | yes | `default: ""` |
| `smtp_domain` | `string` | yes | `default: ""` |
| `smtp_enable_starttls_auto` | `boolean` | yes | `default: true` |
| `smtp_authentication` | `string` | yes | `default: "login"` |
| `smtp_openssl_verify_mode` | `string` | yes | `default: "none"` |
| `smtp_enable_ssl_tls` | `boolean` | yes | `default: false` |
| `provider_config` | `jsonb` | yes | `default: {}` |
| `provider` | `string` | yes | `` |
| `imap_authentication` | `string` | yes | `default: "plain"` |
| `verified_for_sending` | `boolean` | no | `default: false, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["email"], name: "index_channel_email_on_email", unique: true
t.index ["forward_to_email"], name: "index_channel_email_on_forward_to_email", unique: true
```

## channel_facebook_pages

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `page_id` | `string` | no | `null: false` |
| `user_access_token` | `string` | no | `null: false` |
| `page_access_token` | `string` | no | `null: false` |
| `account_id` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `instagram_id` | `string` | yes | `` |
| `provider_name` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["page_id", "account_id"], name: "index_channel_facebook_pages_on_page_id_and_account_id", unique: true
t.index ["page_id"], name: "index_channel_facebook_pages_on_page_id"
```

## channel_instagram

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `access_token` | `string` | no | `null: false` |
| `expires_at` | `datetime` | no | `null: false` |
| `account_id` | `integer` | no | `null: false` |
| `instagram_id` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `provider_name` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["instagram_id"], name: "index_channel_instagram_on_instagram_id", unique: true
```

## channel_line

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `line_channel_id` | `string` | no | `null: false` |
| `line_channel_secret` | `string` | no | `null: false` |
| `line_channel_token` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["line_channel_id"], name: "index_channel_line_on_line_channel_id", unique: true
```

## channel_sms

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `phone_number` | `string` | no | `null: false` |
| `provider` | `string` | yes | `default: "default"` |
| `provider_config` | `jsonb` | yes | `default: {}` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["phone_number"], name: "index_channel_sms_on_phone_number", unique: true
```

## channel_telegram

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `bot_name` | `string` | yes | `` |
| `account_id` | `integer` | no | `null: false` |
| `bot_token` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `webhook_secret` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["bot_token"], name: "index_channel_telegram_on_bot_token", unique: true
t.index ["webhook_secret"], name: "index_channel_telegram_on_webhook_secret", unique: true
```

## channel_tiktok

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `business_id` | `string` | no | `null: false` |
| `access_token` | `string` | no | `null: false` |
| `expires_at` | `datetime` | no | `null: false` |
| `refresh_token` | `string` | no | `null: false` |
| `refresh_token_expires_at` | `datetime` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `provider_name` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["business_id"], name: "index_channel_tiktok_on_business_id", unique: true
```

## channel_twilio_sms

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `phone_number` | `string` | yes | `` |
| `auth_token` | `string` | no | `null: false` |
| `account_sid` | `string` | no | `null: false` |
| `account_id` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `medium` | `integer` | yes | `default: 0` |
| `messaging_service_sid` | `string` | yes | `` |
| `api_key_sid` | `string` | yes | `` |
| `content_templates` | `jsonb` | yes | `default: {}` |
| `content_templates_last_updated` | `datetime` | yes | `` |
| `voice_enabled` | `boolean` | no | `default: false, null: false` |
| `twiml_app_sid` | `string` | yes | `` |
| `api_key_secret` | `string` | yes | `` |
| `provider_config` | `jsonb` | yes | `default: {}` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_sid", "phone_number"], name: "index_channel_twilio_sms_on_account_sid_and_phone_number", unique: true
t.index ["messaging_service_sid"], name: "index_channel_twilio_sms_on_messaging_service_sid", unique: true
t.index ["phone_number"], name: "index_channel_twilio_sms_on_phone_number", unique: true
```

## channel_twitter_profiles

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `profile_id` | `string` | no | `null: false` |
| `twitter_access_token` | `string` | no | `null: false` |
| `twitter_access_token_secret` | `string` | no | `null: false` |
| `account_id` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `tweets_enabled` | `boolean` | yes | `default: true` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "profile_id"], name: "index_channel_twitter_profiles_on_account_id_and_profile_id", unique: true
```

## channel_web_widgets

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `website_url` | `string` | yes | `` |
| `account_id` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `website_token` | `string` | yes | `` |
| `widget_color` | `string` | yes | `default: "#1f93ff"` |
| `welcome_title` | `string` | yes | `` |
| `welcome_tagline` | `string` | yes | `` |
| `feature_flags` | `integer` | no | `default: 7, null: false` |
| `reply_time` | `integer` | yes | `default: 0` |
| `hmac_token` | `string` | yes | `` |
| `pre_chat_form_enabled` | `boolean` | yes | `default: false` |
| `pre_chat_form_options` | `jsonb` | yes | `default: {}` |
| `hmac_mandatory` | `boolean` | yes | `default: false` |
| `continuity_via_email` | `boolean` | no | `default: true, null: false` |
| `allowed_domains` | `text` | yes | `default: ""` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["hmac_token"], name: "index_channel_web_widgets_on_hmac_token", unique: true
t.index ["website_token"], name: "index_channel_web_widgets_on_website_token", unique: true
```

## channel_whatsapp

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `business_management_token` | `text` | yes | `` |
| `phone_number` | `string` | no | `null: false` |
| `provider` | `string` | yes | `default: "default"` |
| `provider_config` | `jsonb` | yes | `default: {}` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `message_templates` | `jsonb` | yes | `default: {}` |
| `message_templates_last_updated` | `datetime` | yes | `precision: nil` |
| `phone_number_health` | `jsonb` | no | `default: {}, null: false` |
| `phone_number_health_checked_at` | `datetime` | yes | `` |
| `phone_number_health_error` | `string` | yes | `limit: 500` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["phone_number"], name: "index_channel_whatsapp_on_phone_number", unique: true
t.index ["phone_number_health_checked_at"], name: "index_channel_whatsapp_on_phone_number_health_checked_at"
```

## inbox_assignment_policies

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `inbox_id` | `bigint` | no | `null: false` |
| `assignment_policy_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["assignment_policy_id"], name: "index_inbox_assignment_policies_on_assignment_policy_id"
t.index ["inbox_id"], name: "index_inbox_assignment_policies_on_inbox_id", unique: true
```

## inbox_members

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `user_id` | `integer` | no | `null: false` |
| `inbox_id` | `integer` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["inbox_id", "user_id"], name: "index_inbox_members_on_inbox_id_and_user_id", unique: true
t.index ["inbox_id"], name: "index_inbox_members_on_inbox_id"
```

## inboxes

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `channel_id` | `integer` | no | `null: false` |
| `account_id` | `integer` | no | `null: false` |
| `name` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `updated_at` | `datetime` | no | `precision: nil, null: false` |
| `channel_type` | `string` | yes | `` |
| `enable_auto_assignment` | `boolean` | yes | `default: true` |
| `greeting_enabled` | `boolean` | yes | `default: false` |
| `greeting_message` | `string` | yes | `` |
| `email_address` | `string` | yes | `` |
| `working_hours_enabled` | `boolean` | yes | `default: false` |
| `out_of_office_message` | `string` | yes | `` |
| `timezone` | `string` | yes | `default: "UTC"` |
| `enable_email_collect` | `boolean` | yes | `default: true` |
| `csat_survey_enabled` | `boolean` | yes | `default: false` |
| `allow_messages_after_resolved` | `boolean` | yes | `default: true` |
| `auto_assignment_config` | `jsonb` | yes | `default: {}` |
| `lock_to_single_conversation` | `boolean` | no | `default: false, null: false` |
| `portal_id` | `bigint` | yes | `` |
| `sender_name_type` | `integer` | no | `default: 0, null: false` |
| `business_name` | `string` | yes | `` |
| `csat_config` | `jsonb` | no | `default: {}, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_inboxes_on_account_id"
t.index ["channel_id", "channel_type"], name: "index_inboxes_on_channel_id_and_channel_type"
t.index ["portal_id"], name: "index_inboxes_on_portal_id"
add_foreign_key "inboxes", "portals"
```

## working_hours

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `inbox_id` | `bigint` | yes | `` |
| `account_id` | `bigint` | yes | `` |
| `day_of_week` | `integer` | no | `null: false` |
| `closed_all_day` | `boolean` | yes | `default: false` |
| `open_hour` | `integer` | yes | `` |
| `open_minutes` | `integer` | yes | `` |
| `close_hour` | `integer` | yes | `` |
| `close_minutes` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `open_all_day` | `boolean` | yes | `default: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_working_hours_on_account_id"
t.index ["inbox_id"], name: "index_working_hours_on_inbox_id"
```
