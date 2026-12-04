# A product can be a variable product whose variants are rows of the same table (#237): a variant belongs to its parent,
# has a variant name unique per parent whatever its case, and its own SKU, prices, stock, and bonus, while its name,
# description, brand, and category are those of the parent. Existing products are simple ones and do not change. Going
# down works only while there are no variable products.
class AddVariantsToAiAgentProducts < ActiveRecord::Migration[7.1]
  CONTACT_FOR_PRICE = "(price_type IS NOT DISTINCT FROM 'contact_for_price') = (price IS NULL)".freeze
  TYPE_CONSTRAINTS = {
    'ai_agent_products_product_type' => "product_type IN ('simple', 'variable', 'variant')",
    'ai_agent_products_variant_parent' => "(product_type = 'variant') = (parent_id IS NOT NULL)",
    'ai_agent_products_variant_name' => "(product_type = 'variant') = (variant_name IS NOT NULL)",
    'ai_agent_products_name' => "(product_type = 'variant') = (name IS NULL)",
    'ai_agent_products_variable_pricing' =>
      "product_type <> 'variable' OR (price IS NULL AND price_type IS NULL AND price_unit_id IS NULL AND stock IS NULL AND bonus IS NULL)",
    'ai_agent_products_variant_details' => "product_type <> 'variant' OR (description IS NULL AND brand_id IS NULL AND category_id IS NULL)",
    # A variable product has no price at all; a simple product and a variant have one unless they are Contact for Price.
    'ai_agent_products_contact_for_price' => "product_type = 'variable' OR #{CONTACT_FOR_PRICE}"
  }.freeze

  def up
    change_table :ai_agent_products, bulk: true do |t|
      t.bigint :parent_id
      t.string :variant_name, limit: 255
    end
    change_column_null :ai_agent_products, :name, true
    add_index :ai_agent_products, 'parent_id, lower(variant_name)', unique: true, name: 'index_ai_agent_products_on_parent_variant_name'
    add_foreign_key :ai_agent_products, :ai_agent_products, column: :parent_id, on_delete: :restrict
    remove_check_constraint :ai_agent_products, name: 'ai_agent_products_contact_for_price'
    TYPE_CONSTRAINTS.each { |name, expression| add_check_constraint :ai_agent_products, expression, name: name }
  end

  def down
    TYPE_CONSTRAINTS.each_key { |name| remove_check_constraint :ai_agent_products, name: name }
    add_check_constraint :ai_agent_products, CONTACT_FOR_PRICE, name: 'ai_agent_products_contact_for_price'
    remove_foreign_key :ai_agent_products, column: :parent_id
    change_column_null :ai_agent_products, :name, false
    change_table :ai_agent_products, bulk: true do |t|
      t.remove :parent_id, :variant_name
    end
  end
end
