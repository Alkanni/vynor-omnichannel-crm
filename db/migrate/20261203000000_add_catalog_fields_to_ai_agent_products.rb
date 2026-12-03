# Products gain a permanent SKU, a product type, master data (brand, category, and price unit, kept per AI agent in
# ai_agent_product_options), a price type, and a bonus (#236). Existing products become simple products with the SKU
# PRD- and their id padded to 6 digits, and those without a price become Contact for Price; nothing else of theirs changes.
# Their chunks are indexed again in the new text (see Migration::ReindexAiAgentProductsJob). Going down drops what this
# adds; after rolling the image back, run that job there so the chunks get the old text again.
class AddCatalogFieldsToAiAgentProducts < ActiveRecord::Migration[7.1]
  def up
    create_product_options
    add_product_columns
    execute "UPDATE ai_agent_products SET sku = 'PRD-' || lpad(id::text, greatest(6, length(id::text)), '0') WHERE sku IS NULL"
    execute "UPDATE ai_agent_products SET price_type = 'contact_for_price' WHERE price IS NULL AND price_type IS NULL"
    constrain_products

    Migration::ReindexAiAgentProductsJob.perform_later
  end

  def down
    change_table :ai_agent_products, bulk: true do |t|
      t.remove :sku, :product_type, :brand_id, :category_id, :price_type, :price_unit_id, :bonus
    end
    drop_table :ai_agent_product_options
  end

  private

  def add_product_columns
    change_table :ai_agent_products, bulk: true do |t|
      t.string :sku, limit: 64
      t.string :product_type, null: false, default: 'simple'
      t.bigint :brand_id
      t.bigint :category_id
      t.string :price_type
      t.bigint :price_unit_id
      t.text :bonus
    end
  end

  def constrain_products
    change_column_null :ai_agent_products, :sku, false
    add_index :ai_agent_products, [:ai_agent_id, :sku], unique: true
    %i[brand_id category_id price_unit_id].each do |column|
      add_index :ai_agent_products, column
      add_foreign_key :ai_agent_products, :ai_agent_product_options, column: column, on_delete: :restrict
    end
    add_check_constraint :ai_agent_products, "sku ~ '^[A-Z0-9][A-Z0-9._-]*$'", name: 'ai_agent_products_sku_format'
    add_check_constraint :ai_agent_products, "price_type IN ('fixed', 'starting_from', 'negotiable', 'contact_for_price')",
                         name: 'ai_agent_products_price_type'
    add_check_constraint :ai_agent_products, "(price_type IS NOT DISTINCT FROM 'contact_for_price') = (price IS NULL)",
                         name: 'ai_agent_products_contact_for_price'
  end

  def create_product_options
    create_table :ai_agent_product_options do |t|
      t.bigint :account_id, null: false
      t.bigint :ai_agent_id, null: false
      t.string :kind, null: false
      t.string :name, limit: 100, null: false
      t.timestamps
    end
    add_index :ai_agent_product_options, :account_id
    add_index :ai_agent_product_options, 'ai_agent_id, kind, lower(name)', unique: true, name: 'index_ai_agent_product_options_on_agent_kind_name'
    add_check_constraint :ai_agent_product_options, "kind IN ('brand', 'category', 'price_unit')", name: 'ai_agent_product_options_kind'
  end
end
