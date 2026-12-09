# Data dictionary: reporting

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `notification_settings` | [db/schema.rb](../../../db/schema.rb#L1570) | `force: :cascade` |
| `notification_subscriptions` | [db/schema.rb](../../../db/schema.rb#L1580) | `force: :cascade` |
| `notifications` | [db/schema.rb](../../../db/schema.rb#L1591) | `force: :cascade` |
| `reporting_events` | [db/schema.rb](../../../db/schema.rb#L1675) | `force: :cascade` |
| `reporting_events_rollups` | [db/schema.rb](../../../db/schema.rb#L1697) | `force: :cascade` |

## notification_settings

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | yes | `` |
| `user_id` | `integer` | yes | `` |
| `email_flags` | `integer` | no | `default: 0, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `push_flags` | `integer` | no | `default: 0, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "user_id"], name: "by_account_user", unique: true
```

## notification_subscriptions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `user_id` | `bigint` | no | `null: false` |
| `subscription_type` | `integer` | no | `null: false` |
| `subscription_attributes` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `identifier` | `text` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["identifier"], name: "index_notification_subscriptions_on_identifier", unique: true
t.index ["user_id"], name: "index_notification_subscriptions_on_user_id"
```

## notifications

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |
| `notification_type` | `integer` | no | `null: false` |
| `primary_actor_type` | `string` | no | `null: false` |
| `primary_actor_id` | `bigint` | no | `null: false` |
| `secondary_actor_type` | `string` | yes | `` |
| `secondary_actor_id` | `bigint` | yes | `` |
| `read_at` | `datetime` | yes | `precision: nil` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `snoozed_until` | `datetime` | yes | `` |
| `last_activity_at` | `datetime` | yes | `default: -> { "CURRENT_TIMESTAMP" }` |
| `meta` | `jsonb` | yes | `default: {}` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_notifications_on_account_id"
t.index ["last_activity_at"], name: "index_notifications_on_last_activity_at"
t.index ["primary_actor_type", "primary_actor_id"], name: "uniq_primary_actor_per_account_notifications"
t.index ["secondary_actor_type", "secondary_actor_id"], name: "uniq_secondary_actor_per_account_notifications"
t.index ["user_id", "account_id", "snoozed_until", "read_at"], name: "idx_notifications_performance"
t.index ["user_id"], name: "index_notifications_on_user_id"
```

## reporting_events

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | yes | `` |
| `value` | `float` | yes | `` |
| `account_id` | `integer` | yes | `` |
| `inbox_id` | `integer` | yes | `` |
| `user_id` | `integer` | yes | `` |
| `conversation_id` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `value_in_business_hours` | `float` | yes | `` |
| `event_start_time` | `datetime` | yes | `precision: nil` |
| `event_end_time` | `datetime` | yes | `precision: nil` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "name", "created_at"], name: "reporting_events__account_id__name__created_at"
t.index ["account_id", "name", "inbox_id", "created_at"], name: "index_reporting_events_for_response_distribution"
t.index ["account_id"], name: "index_reporting_events_on_account_id"
t.index ["conversation_id"], name: "index_reporting_events_on_conversation_id"
t.index ["created_at"], name: "index_reporting_events_on_created_at"
t.index ["inbox_id"], name: "index_reporting_events_on_inbox_id"
t.index ["name"], name: "index_reporting_events_on_name"
t.index ["user_id"], name: "index_reporting_events_on_user_id"
```

## reporting_events_rollups

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `date` | `date` | no | `null: false` |
| `dimension_type` | `string` | no | `null: false` |
| `dimension_id` | `bigint` | no | `null: false` |
| `metric` | `string` | no | `null: false` |
| `count` | `bigint` | no | `default: 0, null: false` |
| `sum_value` | `float` | no | `default: 0.0, null: false` |
| `sum_value_business_hours` | `float` | no | `default: 0.0, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "date", "dimension_type", "dimension_id", "metric"], name: "index_rollup_unique_key", unique: true
t.index ["account_id", "dimension_type", "date"], name: "index_rollup_summary"
t.index ["account_id", "metric", "date"], name: "index_rollup_timeseries"
```
