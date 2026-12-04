# Products are archived instead of deleted (#238): archived_at marks an archived product or variant, and a variant name is
# unique among the variants of its product that are not archived, so a new variant can take the name of an archived one.
# Going down makes every archived product active again, and fails while an archived variant shares its name with another
# variant of its product.
class AddArchivedAtToAiAgentProducts < ActiveRecord::Migration[7.1]
  VARIANT_NAME_INDEX = 'index_ai_agent_products_on_parent_variant_name'.freeze

  def up
    add_column :ai_agent_products, :archived_at, :datetime
    remove_index :ai_agent_products, name: VARIANT_NAME_INDEX
    add_index :ai_agent_products, 'parent_id, lower(variant_name)', unique: true, where: 'archived_at IS NULL', name: VARIANT_NAME_INDEX
  end

  def down
    remove_index :ai_agent_products, name: VARIANT_NAME_INDEX
    add_index :ai_agent_products, 'parent_id, lower(variant_name)', unique: true, name: VARIANT_NAME_INDEX
    remove_column :ai_agent_products, :archived_at
  end
end
