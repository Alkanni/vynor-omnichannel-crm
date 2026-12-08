# Data dictionary: imports

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `data_import_errors` | [db/schema.rb](../../../db/schema.rb#L1288) | `force: :cascade` |
| `data_import_items` | [db/schema.rb](../../../db/schema.rb#L1303) | `force: :cascade` |
| `data_import_mappings` | [db/schema.rb](../../../db/schema.rb#L1323) | `force: :cascade` |
| `data_imports` | [db/schema.rb](../../../db/schema.rb#L1339) | `force: :cascade` |

## data_import_errors

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `data_import_id` | `bigint` | no | `null: false` |
| `data_import_item_id` | `bigint` | yes | `` |
| `source_object_type` | `string` | yes | `` |
| `source_object_id` | `string` | yes | `` |
| `error_code` | `string` | no | `null: false` |
| `message` | `text` | yes | `` |
| `details` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["data_import_id"], name: "index_data_import_errors_on_data_import_id"
t.index ["data_import_item_id"], name: "index_data_import_errors_on_data_import_item_id"
t.index ["source_object_type", "source_object_id"], name: "idx_data_import_errors_on_source"
```

## data_import_items

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `data_import_id` | `bigint` | no | `null: false` |
| `source_provider` | `string` | no | `null: false` |
| `source_object_type` | `string` | no | `null: false` |
| `source_object_id` | `string` | no | `null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `chatwoot_record_type` | `string` | yes | `` |
| `chatwoot_record_id` | `bigint` | yes | `` |
| `attempt_count` | `integer` | no | `default: 0, null: false` |
| `last_error_code` | `string` | yes | `` |
| `last_error_message` | `text` | yes | `` |
| `metadata` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["chatwoot_record_type", "chatwoot_record_id"], name: "idx_data_import_items_on_record"
t.index ["data_import_id", "source_object_type", "source_object_id"], name: "idx_data_import_items_on_import_and_source", unique: true
t.index ["data_import_id"], name: "index_data_import_items_on_data_import_id"
t.index ["source_provider", "source_object_type", "source_object_id"], name: "idx_data_import_items_on_source"
```

## data_import_mappings

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `data_import_id` | `bigint` | no | `null: false` |
| `source_provider` | `string` | no | `null: false` |
| `source_object_type` | `string` | no | `null: false` |
| `source_object_id` | `string` | no | `null: false` |
| `chatwoot_record_type` | `string` | no | `null: false` |
| `chatwoot_record_id` | `bigint` | no | `null: false` |
| `metadata` | `jsonb` | no | `default: {}, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id", "source_provider", "source_object_type", "source_object_id"], name: "idx_data_import_mappings_on_account_and_source", unique: true
t.index ["chatwoot_record_type", "chatwoot_record_id"], name: "idx_data_import_mappings_on_record"
t.index ["data_import_id"], name: "index_data_import_mappings_on_data_import_id"
```

## data_imports

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `data_type` | `string` | no | `null: false` |
| `status` | `integer` | no | `default: 0, null: false` |
| `processing_errors` | `text` | yes | `` |
| `total_records` | `integer` | yes | `` |
| `processed_records` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `name` | `string` | yes | `` |
| `source_type` | `string` | yes | `` |
| `source_provider` | `string` | yes | `` |
| `import_types` | `jsonb` | no | `default: [], null: false` |
| `initiated_by_id` | `integer` | yes | `` |
| `access_token` | `text` | yes | `` |
| `source_metadata` | `jsonb` | no | `default: {}, null: false` |
| `stats` | `jsonb` | no | `default: {}, null: false` |
| `cursor` | `jsonb` | no | `default: {}, null: false` |
| `started_at` | `datetime` | yes | `` |
| `completed_at` | `datetime` | yes | `` |
| `abandoned_at` | `datetime` | yes | `` |
| `last_error_at` | `datetime` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_data_imports_on_account_id"
t.index ["initiated_by_id"], name: "index_data_imports_on_initiated_by_id"
t.index ["source_provider"], name: "index_data_imports_on_source_provider"
```
