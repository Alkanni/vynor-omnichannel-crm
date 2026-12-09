# Data dictionary: framework

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `action_mailbox_inbound_emails` | [db/schema.rb](../../../db/schema.rb#L80) | `force: :cascade` |
| `active_storage_attachments` | [db/schema.rb](../../../db/schema.rb#L89) | `force: :cascade` |
| `active_storage_blobs` | [db/schema.rb](../../../db/schema.rb#L99) | `force: :cascade` |
| `active_storage_variant_records` | [db/schema.rb](../../../db/schema.rb#L111) | `force: :cascade` |

## action_mailbox_inbound_emails

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `status` | `integer` | no | `default: 0, null: false` |
| `message_id` | `string` | no | `null: false` |
| `message_checksum` | `string` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["message_id", "message_checksum"], name: "index_action_mailbox_inbound_emails_uniqueness", unique: true
```

## active_storage_attachments

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `name` | `string` | no | `null: false` |
| `record_type` | `string` | no | `null: false` |
| `record_id` | `bigint` | no | `null: false` |
| `blob_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
```

## active_storage_blobs

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `key` | `string` | no | `null: false` |
| `filename` | `string` | no | `null: false` |
| `content_type` | `string` | yes | `` |
| `metadata` | `text` | yes | `` |
| `byte_size` | `bigint` | no | `null: false` |
| `checksum` | `string` | yes | `` |
| `created_at` | `datetime` | no | `precision: nil, null: false` |
| `service_name` | `string` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
```

## active_storage_variant_records

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `blob_id` | `bigint` | no | `null: false` |
| `variation_digest` | `string` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
```
