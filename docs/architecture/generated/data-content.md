# Data dictionary: content

Generated from schema declarations; not a production database inspection.
No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.
The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.

| Table | Source | Table options |
|---|---|---|
| `articles` | [db/schema.rb](../../../db/schema.rb#L455) | `force: :cascade` |
| `categories` | [db/schema.rb](../../../db/schema.rb#L835) | `force: :cascade` |
| `folders` | [db/schema.rb](../../../db/schema.rb#L1381) | `force: :cascade` |
| `portals` | [db/schema.rb](../../../db/schema.rb#L1638) | `force: :cascade` |
| `portals_members` | [db/schema.rb](../../../db/schema.rb#L1658) | `id: false, force: :cascade` |
| `related_categories` | [db/schema.rb](../../../db/schema.rb#L1666) | `force: :cascade` |

## articles

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `portal_id` | `integer` | no | `null: false` |
| `category_id` | `integer` | yes | `` |
| `folder_id` | `integer` | yes | `` |
| `title` | `string` | yes | `` |
| `description` | `text` | yes | `` |
| `content` | `text` | yes | `` |
| `status` | `integer` | yes | `` |
| `views` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `author_id` | `bigint` | yes | `` |
| `associated_article_id` | `bigint` | yes | `` |
| `meta` | `jsonb` | yes | `default: {}` |
| `slug` | `string` | no | `null: false` |
| `position` | `integer` | yes | `` |
| `locale` | `string` | no | `default: "en", null: false` |
| `draft_title` | `string` | yes | `` |
| `draft_content` | `text` | yes | `` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["account_id"], name: "index_articles_on_account_id"
t.index ["associated_article_id"], name: "index_articles_on_associated_article_id"
t.index ["author_id"], name: "index_articles_on_author_id"
t.index ["portal_id"], name: "index_articles_on_portal_id"
t.index ["slug"], name: "index_articles_on_slug", unique: true
t.index ["status"], name: "index_articles_on_status"
t.index ["views"], name: "index_articles_on_views"
```

## categories

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `portal_id` | `integer` | no | `null: false` |
| `name` | `string` | yes | `` |
| `description` | `text` | yes | `` |
| `position` | `integer` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `locale` | `string` | yes | `default: "en"` |
| `slug` | `string` | no | `null: false` |
| `parent_category_id` | `bigint` | yes | `` |
| `associated_category_id` | `bigint` | yes | `` |
| `icon` | `string` | yes | `default: ""` |
| `icon_color` | `string` | yes | `default: ""` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["associated_category_id"], name: "index_categories_on_associated_category_id"
t.index ["locale", "account_id"], name: "index_categories_on_locale_and_account_id"
t.index ["locale"], name: "index_categories_on_locale"
t.index ["parent_category_id"], name: "index_categories_on_parent_category_id"
t.index ["slug", "locale", "portal_id"], name: "index_categories_on_slug_and_locale_and_portal_id", unique: true
```

## folders

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `category_id` | `integer` | no | `null: false` |
| `name` | `string` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
```

## portals

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `account_id` | `integer` | no | `null: false` |
| `name` | `string` | no | `null: false` |
| `slug` | `string` | no | `null: false` |
| `custom_domain` | `string` | yes | `` |
| `color` | `string` | yes | `` |
| `homepage_link` | `string` | yes | `` |
| `page_title` | `string` | yes | `` |
| `header_text` | `text` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |
| `config` | `jsonb` | yes | `default: {"allowed_locales" => ["en"]}` |
| `archived` | `boolean` | yes | `default: false` |
| `channel_web_widget_id` | `bigint` | yes | `` |
| `ssl_settings` | `jsonb` | no | `default: {}, null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["channel_web_widget_id"], name: "index_portals_on_channel_web_widget_id"
t.index ["custom_domain"], name: "index_portals_on_custom_domain", unique: true
t.index ["slug"], name: "index_portals_on_slug", unique: true
```

## portals_members

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `portal_id` | `bigint` | no | `null: false` |
| `user_id` | `bigint` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["portal_id", "user_id"], name: "index_portals_members_on_portal_id_and_user_id", unique: true
t.index ["portal_id"], name: "index_portals_members_on_portal_id"
t.index ["user_id"], name: "index_portals_members_on_user_id"
```

## related_categories

| Column | Type | Nullable | Options: default, precision, limit, etc. |
|---|---|---|---|
| `id` | bigint (implicit primary key) | no | generated identity/sequence |
| `category_id` | `bigint` | yes | `` |
| `related_category_id` | `bigint` | yes | `` |
| `created_at` | `datetime` | no | `null: false` |
| `updated_at` | `datetime` | no | `null: false` |

Indexes / check constraints / outgoing physical foreign keys:

```ruby
t.index ["category_id", "related_category_id"], name: "index_related_categories_on_category_id_and_related_category_id", unique: true
t.index ["related_category_id", "category_id"], name: "index_related_categories_on_related_category_id_and_category_id", unique: true
```
