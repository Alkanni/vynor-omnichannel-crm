# Data dictionary: platform

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `audits` | [db/schema.rb](../../../db/schema.rb#L517) | `force: :cascade` |
| `custom_attribute_definitions` | [db/schema.rb](../../../db/schema.rb#L1238) | `force: :cascade` |
| `custom_filters` | [db/schema.rb](../../../db/schema.rb#L1255) | `force: :cascade` |
| `dashboard_apps` | [db/schema.rb](../../../db/schema.rb#L1277) | `force: :cascade` |
| `installation_configs` | [db/schema.rb](../../../db/schema.rb#L1446) | `force: :cascade` |
| `integrations_hooks` | [db/schema.rb](../../../db/schema.rb#L1456) | `force: :cascade` |
| `labels` | [db/schema.rb](../../../db/schema.rb#L1469) | `force: :cascade` |
| `platform_app_permissibles` | [db/schema.rb](../../../db/schema.rb#L1613) | `force: :cascade` |
| `platform_apps` | [db/schema.rb](../../../db/schema.rb#L1624) | `force: :cascade` |
| `platform_banners` | [db/schema.rb](../../../db/schema.rb#L1630) | `force: :cascade` |
| `taggings` | [db/schema.rb](../../../db/schema.rb#L1743) | `id: :serial, force: :cascade` |
| `tags` | [db/schema.rb](../../../db/schema.rb#L1762) | `id: :serial, force: :cascade` |
| `webhooks` | [db/schema.rb](../../../db/schema.rb#L1852) | `force: :cascade` |

## audits

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `auditable_id` | `bigint` | yes | `` |
| `auditable_type` | `string` | yes | `` |
| `associated_id` | `bigint` | yes | `` |
| `associated_type` | `string` | yes | `` |
| `user_id` | `bigint` | yes | `` |
| `user_type` | `string` | yes | `` |
| `username` | `string` | yes | `` |
| `action` | `string` | yes | `` |
| `audited_changes` | `jsonb` | yes | `` |
| `version` | `integer` | yes | `default: 0` |
| `comment` | `string` | yes | `` |
| `remote_address` | `string` | yes | `` |
| `request_uuid` | `string` | yes | `` |
| `created_at` | `datetime` | yes | `precision: nil` |
| `city` | `string` | yes | `` |
| `country` | `string` | yes | `` |
| `country_code` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["associated_type", "associated_id", "created_at"], name: "index_audits_on_associated_and_created_at"
t.index ["associated_type", "associated_id"], name: "associated_index"
t.index ["auditable_type", "auditable_id", "version"], name: "auditable_index"
t.index ["created_at"], name: "index_audits_on_created_at"
t.index ["request_uuid"], name: "index_audits_on_request_uuid"
t.index ["user_id", "user_type"], name: "user_index"
```

## custom_attribute_definitions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `attribute_display_name` | `string` | yes | `` |
| `attribute_key` | `string` | yes | `` |
| `attribute_display_type` | `integer` | yes | `default: 0` |
| `default_value` | `integer` | yes | `` |
| `attribute_model` | `integer` | yes | `default: 0` |
| `account_id` | `bigint` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `attribute_description` | `text` | yes | `` |
| `attribute_values` | `jsonb` | yes | `default: []` |
| `regex_pattern` | `string` | yes | `` |
| `regex_cue` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_custom_attribute_definitions_on_account_id"
t.index ["attribute_key", "attribute_model", "account_id"], name: "attribute_key_model_index", unique: true
```

## custom_filters

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `filter_type` | `integer` | no | `default: 0, null: false` |
| `query` | `jsonb` | no | `default: "{}", null: false` |
| `account_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_custom_filters_on_account_id"
t.index ["user_id"], name: "index_custom_filters_on_user_id"
```

## dashboard_apps

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `title` | `string` | no | `null: false` |
| `content` | `jsonb` | yes | `default: []` |
| `account_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_dashboard_apps_on_account_id"
t.index ["user_id"], name: "index_dashboard_apps_on_user_id"
```

## installation_configs

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `serialized_value` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `locked` | `boolean` | no | `default: true, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["name", "created_at"], name: "index_installation_configs_on_name_and_created_at", unique: true
t.index ["name"], name: "index_installation_configs_on_name", unique: true
```

## integrations_hooks

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `status` | `integer` | yes | `default: 1` |
| `inbox_id` | `integer` | yes | `` |
| `account_id` | `integer` | yes | `` |
| `app_id` | `string` | yes | `` |
| `hook_type` | `integer` | yes | `default: 0` |
| `reference_id` | `string` | yes | `` |
| `access_token` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `settings` | `jsonb` | yes | `default: {}` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
```

## labels

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `title` | `string` | yes | `` |
| `description` | `text` | yes | `` |
| `color` | `string` | no | `default: "#1f93ff", null: false` |
| `show_on_sidebar` | `boolean` | yes | `` |
| `account_id` | `bigint` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_labels_on_account_id"
t.index ["title", "account_id"], name: "index_labels_on_title_and_account_id", unique: true
```

## platform_app_permissibles

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `platform_app_id` | `bigint` | no | `null: false` |
| `permissible_type` | `string` | no | `null: false` |
| `permissible_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["permissible_type", "permissible_id"], name: "index_platform_app_permissibles_on_permissibles"
t.index ["platform_app_id", "permissible_id", "permissible_type"], name: "unique_permissibles_index", unique: true
t.index ["platform_app_id"], name: "index_platform_app_permissibles_on_platform_app_id"
```

## platform_apps

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
```

## platform_banners

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `banner_message` | `text` | no | `null: false` |
| `banner_type` | `integer` | no | `default: 0, null: false` |
| `active` | `boolean` | no | `default: true, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
```

## taggings

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `tag_id` | `integer` | yes | `` |
| `taggable_type` | `string` | yes | `` |
| `taggable_id` | `integer` | yes | `` |
| `tagger_type` | `string` | yes | `` |
| `tagger_id` | `integer` | yes | `` |
| `context` | `string` | yes | `limit: 128` |
| `created_at` | `datetime` | yes | `precision: nil` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["context"], name: "index_taggings_on_context"
t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], name: "taggings_idx", unique: true
t.index ["tag_id"], name: "index_taggings_on_tag_id"
t.index ["taggable_id", "taggable_type", "context"], name: "index_taggings_on_taggable_id_and_taggable_type_and_context"
t.index ["taggable_id", "taggable_type", "tagger_id", "context"], name: "taggings_idy"
t.index ["taggable_id"], name: "index_taggings_on_taggable_id"
t.index ["taggable_type"], name: "index_taggings_on_taggable_type"
t.index ["tagger_id", "tagger_type"], name: "index_taggings_on_tagger_id_and_tagger_type"
t.index ["tagger_id"], name: "index_taggings_on_tagger_id"
```

## tags

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | serial (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | yes | `` |
| `taggings_count` | `integer` | yes | `default: 0` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index "lower((name)::text) gin_trgm_ops", name: "tags_name_trgm_idx", using: :gin
t.index ["name"], name: "index_tags_on_name", unique: true
```

## webhooks

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | yes | `` |
| `inbox_id` | `integer` | yes | `` |
| `url` | `text` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `webhook_type` | `integer` | yes | `default: 0` |
| `subscriptions` | `jsonb` | yes | `default: ["conversation_status_changed", "conversation_updated", "conversation_created", "contact_created", "contact_updated", "message_created", "message_updated", "webwidget_triggered"]` |
| `name` | `string` | yes | `` |
| `secret` | `string` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "url"], name: "index_webhooks_on_account_id_and_url", unique: true
```
