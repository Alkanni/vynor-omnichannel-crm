require 'rails_helper'
require Rails.root.join('db/migrate/20261204000000_add_variants_to_ai_agent_products')

RSpec.describe AddVariantsToAiAgentProducts do
  let(:migration) { described_class.new.tap { |migration| migration.verbose = false } }
  let(:connection) { ActiveRecord::Base.connection }
  let(:ai_agent) { create(:ai_agent) }

  after { AiAgent::Product.reset_column_information }

  it 'keeps existing products as they are, going down and up again' do
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Roti Sobek', price: 25_000)
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Konsultasi', price: nil, price_type: 'contact_for_price', stock: nil)
    columns = 'SELECT id, name, sku, product_type, price, price_type, stock, updated_at FROM ai_agent_products ORDER BY id'
    products = connection.select_rows(columns)

    migration.migrate(:down)
    expect(connection.columns(:ai_agent_products).map(&:name)).not_to include('parent_id', 'variant_name')
    expect(connection.select_rows(columns)).to eq(products)

    migration.migrate(:up)
    expect(connection.select_rows(columns)).to eq(products)
  end

  it 'cannot go down once there is a variable product' do
    create(:ai_agent_variable_product, ai_agent: ai_agent)

    expect { connection.transaction(requires_new: true) { migration.migrate(:down) } }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it 'refuses rows that break the rules of their product type' do
    parent = create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: ['1L'])
    variant = parent.variants.sole
    simple = create(:ai_agent_product, ai_agent: ai_agent)
    [
      "UPDATE ai_agent_products SET product_type = 'bundle' WHERE id = #{simple.id}",
      "UPDATE ai_agent_products SET parent_id = #{parent.id} WHERE id = #{simple.id}",
      "UPDATE ai_agent_products SET variant_name = '1L' WHERE id = #{simple.id}",
      "UPDATE ai_agent_products SET name = NULL WHERE id = #{simple.id}",
      "UPDATE ai_agent_products SET price = 1 WHERE id = #{parent.id}",
      "UPDATE ai_agent_products SET stock = 1 WHERE id = #{parent.id}",
      "UPDATE ai_agent_products SET bonus = 'Gratis' WHERE id = #{parent.id}",
      "UPDATE ai_agent_products SET parent_id = NULL WHERE id = #{variant.id}",
      "UPDATE ai_agent_products SET name = 'Helix 1L' WHERE id = #{variant.id}",
      "UPDATE ai_agent_products SET description = 'Lain' WHERE id = #{variant.id}",
      "UPDATE ai_agent_products SET price = NULL WHERE id = #{variant.id}",
      "UPDATE ai_agent_products SET parent_id = 0 WHERE id = #{variant.id}",
      "DELETE FROM ai_agent_products WHERE id = #{parent.id}",
      <<~SQL.squish
        INSERT INTO ai_agent_products (account_id, ai_agent_id, sku, product_type, parent_id, variant_name, price, created_at, updated_at)
        VALUES (#{ai_agent.account_id}, #{ai_agent.id}, 'OTHER-1L', 'variant', #{parent.id}, '1l', 1, now(), now())
      SQL
    ].each do |sql|
      expect { connection.transaction(requires_new: true) { connection.execute(sql) } }.to raise_error(ActiveRecord::StatementInvalid), sql
    end
  end
end
