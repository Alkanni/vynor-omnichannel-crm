# Data dictionary: bookings

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `bookings` | [db/schema.rb](../../../db/schema.rb#L576) | `force: :cascade` |

## bookings

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `conversation_id` | `bigint` | no | `null: false` |
| `contact_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | yes | `` |
| `status` | `integer` | yes | `` |
| `scheduled_at` | `datetime` | no | `null: false` |
| `service` | `string` | no | `null: false` |
| `customer_name` | `string` | no | `null: false` |
| `notes` | `text` | yes | `` |
| `details` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `rescheduled_from_id` | `bigint` | yes | `` |
| `version` | `integer` | no | `default: 1, null: false` |
| `reviewed_version` | `integer` | yes | `` |
| `reviewed_at` | `datetime` | yes | `` |
| `reviewed_by_id` | `bigint` | yes | `` |
| `cancel_reason` | `text` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "scheduled_at"], name: "index_bookings_on_account_id_and_scheduled_at"
t.index ["account_id", "status"], name: "index_bookings_on_account_id_and_status"
t.index ["ai_agent_id"], name: "index_bookings_on_ai_agent_id"
t.index ["contact_id"], name: "index_bookings_on_contact_id"
t.index ["conversation_id"], name: "index_bookings_on_conversation_id"
t.index ["rescheduled_from_id"], name: "index_bookings_on_rescheduled_from_id"
```
