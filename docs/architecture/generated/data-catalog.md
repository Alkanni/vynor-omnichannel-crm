# Data dictionary: catalog

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `ai_agent_product_imports` | [db/schema.rb](../../../db/schema.rb#L236) | `force: :cascade` |
| `ai_agent_product_options` | [db/schema.rb](../../../db/schema.rb#L257) | `force: :cascade` |
| `ai_agent_products` | [db/schema.rb](../../../db/schema.rb#L269) | `force: :cascade` |
| `ai_agent_promotion_products` | [db/schema.rb](../../../db/schema.rb#L306) | `force: :cascade` |
| `ai_agent_promotions` | [db/schema.rb](../../../db/schema.rb#L315) | `force: :cascade` |

## ai_agent_product_imports

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | yes | `` |
| `filename` | `string` | no | `null: false` |
| `file_format` | `string` | no | `null: false` |
| `status` | `string` | no | `null: false` |
| `summary` | `jsonb` | no | `default: {}, null: false` |
| `rows` | `jsonb` | no | `default: [], null: false` |
| `groups` | `jsonb` | no | `default: [], null: false` |
| `expires_at` | `datetime` | no | `null: false` |
| `confirmed_at` | `datetime` | yes | `` |
| `completed_at` | `datetime` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_ai_agent_product_imports_on_account_id"
t.index ["ai_agent_id", "status"], name: "index_ai_agent_product_imports_on_ai_agent_id_and_status"
t.check_constraint "file_format::text = ANY (ARRAY['xlsx'::character varying, 'csv'::character varying]::text[])", name: "ai_agent_product_imports_file_format"
t.check_constraint "status::text = ANY (ARRAY['previewed'::character varying, 'queued'::character varying, 'processing'::character varying, 'completed'::character varying, 'failed'::character varying]::text[])", name: "ai_agent_product_imports_status"
```

## ai_agent_product_options

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `kind` | `string` | no | `null: false` |
| `name` | `string` | no | `limit: 100, null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index "ai_agent_id, kind, lower((name)::text)", name: "index_ai_agent_product_options_on_agent_kind_name", unique: true
t.index ["account_id"], name: "index_ai_agent_product_options_on_account_id"
t.check_constraint "kind::text = ANY (ARRAY['brand'::character varying, 'category'::character varying, 'price_unit'::character varying]::text[])", name: "ai_agent_product_options_kind"
```

## ai_agent_products

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `name` | `string` | yes | `` |
| `description` | `text` | yes | `` |
| `price` | `decimal` | yes | `precision: 15, scale: 2` |
| `stock` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `sku` | `string` | no | `limit: 64, null: false` |
| `product_type` | `string` | no | `default: "simple", null: false` |
| `brand_id` | `bigint` | yes | `` |
| `category_id` | `bigint` | yes | `` |
| `price_type` | `string` | yes | `` |
| `price_unit_id` | `bigint` | yes | `` |
| `bonus` | `text` | yes | `` |
| `parent_id` | `bigint` | yes | `` |
| `variant_name` | `string` | yes | `limit: 255` |
| `archived_at` | `datetime` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index "parent_id, lower((variant_name)::text)", name: "index_ai_agent_products_on_parent_variant_name", unique: true, where: "(archived_at IS NULL)"
t.index ["account_id"], name: "index_ai_agent_products_on_account_id"
t.index ["ai_agent_id", "sku"], name: "index_ai_agent_products_on_ai_agent_id_and_sku", unique: true
t.index ["ai_agent_id"], name: "index_ai_agent_products_on_ai_agent_id"
t.index ["brand_id"], name: "index_ai_agent_products_on_brand_id"
t.index ["category_id"], name: "index_ai_agent_products_on_category_id"
t.index ["price_unit_id"], name: "index_ai_agent_products_on_price_unit_id"
t.check_constraint "(product_type::text = 'variant'::text) = (name IS NULL)", name: "ai_agent_products_name"
t.check_constraint "(product_type::text = 'variant'::text) = (parent_id IS NOT NULL)", name: "ai_agent_products_variant_parent"
t.check_constraint "(product_type::text = 'variant'::text) = (variant_name IS NOT NULL)", name: "ai_agent_products_variant_name"
t.check_constraint "price_type::text = ANY (ARRAY['fixed'::character varying, 'starting_from'::character varying, 'negotiable'::character varying, 'contact_for_price'::character varying]::text[])", name: "ai_agent_products_price_type"
t.check_constraint "product_type::text <> 'variable'::text OR price IS NULL AND price_type IS NULL AND price_unit_id IS NULL AND stock IS NULL AND bonus IS NULL", name: "ai_agent_products_variable_pricing"
t.check_constraint "product_type::text <> 'variant'::text OR description IS NULL AND brand_id IS NULL AND category_id IS NULL", name: "ai_agent_products_variant_details"
t.check_constraint "product_type::text = 'variable'::text OR (NOT price_type::text IS DISTINCT FROM 'contact_for_price'::text) = (price IS NULL)", name: "ai_agent_products_contact_for_price"
t.check_constraint "product_type::text = ANY (ARRAY['simple'::character varying, 'variable'::character varying, 'variant'::character varying]::text[])", name: "ai_agent_products_product_type"
t.check_constraint "sku::text ~ '^[A-Z0-9][A-Z0-9._-]*$'::text", name: "ai_agent_products_sku_format"
add_foreign_key "ai_agent_products", "ai_agent_product_options", column: "brand_id", on_delete: :restrict
add_foreign_key "ai_agent_products", "ai_agent_product_options", column: "category_id", on_delete: :restrict
add_foreign_key "ai_agent_products", "ai_agent_product_options", column: "price_unit_id", on_delete: :restrict
add_foreign_key "ai_agent_products", "ai_agent_products", column: "parent_id", on_delete: :restrict
```

## ai_agent_promotion_products

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `promotion_id` | `bigint` | no | `null: false` |
| `product_id` | `bigint` | no | `null: false` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["product_id"], name: "index_ai_agent_promotion_products_on_product_id"
t.index ["promotion_id", "product_id"], name: "index_ai_agent_promotion_products_uniqueness", unique: true
```

## ai_agent_promotions

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `bigint` | no | `null: false` |
| `ai_agent_id` | `bigint` | no | `null: false` |
| `title` | `string` | no | `null: false` |
| `description` | `text` | no | `null: false` |
| `starts_on` | `date` | yes | `` |
| `ends_on` | `date` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_ai_agent_promotions_on_account_id"
t.index ["ai_agent_id"], name: "index_ai_agent_promotions_on_ai_agent_id"
```
