require 'rails_helper'
require Rails.root.join('db/migrate/20261212000000_remove_weight_from_ai_agent_products')

RSpec.describe RemoveWeightFromAiAgentProducts do
  let(:migration) { described_class.new.tap { |migration| migration.verbose = false } }
  let(:connection) { ActiveRecord::Base.connection }
  let(:catalog) { 'SELECT id, sku, product_type, parent_id, name, variant_name, price, stock, bonus, updated_at FROM ai_agent_products ORDER BY id' }

  after { AiAgent::Product.reset_column_information }

  it 'drops the weight column and nothing else, and going down brings it back empty' do
    simple = create(:ai_agent_product, name: 'Roti Sobek', price: 25_000, stock: 0)
    create(:ai_agent_variable_product, ai_agent: simple.ai_agent, variant_names: %w[1L 4L])

    migration.migrate(:down)
    connection.execute("UPDATE ai_agent_products SET weight = 400 WHERE id = #{simple.id}")
    products = connection.select_rows(catalog)

    migration.migrate(:up)
    expect(connection.columns(:ai_agent_products).map(&:name)).not_to include('weight')
    expect(connection.select_rows(catalog)).to eq(products)

    migration.migrate(:down)
    expect(connection.select_values('SELECT weight FROM ai_agent_products')).to eq([nil] * products.size)
    migration.migrate(:up)
  end
end
