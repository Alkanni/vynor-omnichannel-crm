require 'rails_helper'
require Rails.root.join('db/migrate/20261203000000_add_catalog_fields_to_ai_agent_products')

RSpec.describe AddCatalogFieldsToAiAgentProducts do
  let(:migration) { described_class.new.tap { |migration| migration.verbose = false } }
  let(:connection) { ActiveRecord::Base.connection }
  let(:ai_agent) { create(:ai_agent) }
  let(:legacy_columns) { 'SELECT id, name, description, price, weight, stock, updated_at FROM ai_agent_products ORDER BY id' }

  after { [AiAgent::Product, AiAgent::ProductOption].each(&:reset_column_information) }

  it 'gives existing products a SKU from their id and Contact for Price without a price, keeping everything else, going down and up again' do
    priced = create(:ai_agent_product, ai_agent: ai_agent, name: 'Roti Sobek', description: 'Lembut', price: 25_000, stock: nil)
    priced.image.attach(io: Rails.root.join('spec/assets/avatar.png').open, filename: 'avatar.png', content_type: 'image/png')
    promotion = create(:ai_agent_promotion, ai_agent: ai_agent, products: [priced])

    migration.migrate(:down)
    expect(connection.columns(:ai_agent_products).map(&:name)).not_to include('sku', 'product_type', 'price_type', 'bonus', 'brand_id')
    # A product without a price, with weight and stock 0, as the code before #236 made them, with an id of 7 digits.
    connection.execute(<<~SQL.squish)
      INSERT INTO ai_agent_products (id, account_id, ai_agent_id, name, price, weight, stock, created_at, updated_at)
      VALUES (1234567, #{ai_agent.account_id}, #{ai_agent.id}, 'Konsultasi', NULL, 400, 0, now(), now())
    SQL
    legacy = connection.select_rows(legacy_columns)

    expect { migration.migrate(:up) }.to have_enqueued_job(Migration::ReindexAiAgentProductsJob)
    AiAgent::Product.reset_column_information

    expect(connection.select_rows(legacy_columns)).to eq(legacy)
    expect(connection.select_rows('SELECT id, sku, product_type, price_type, bonus FROM ai_agent_products ORDER BY id')).to eq(
      [[priced.id, format('PRD-%06d', priced.id), 'simple', nil, nil], [1_234_567, 'PRD-1234567', 'simple', 'contact_for_price', nil]]
    )
    expect(priced.reload.image).to be_attached
    expect(promotion.reload.products).to eq([priced])

    migration.migrate(:down)
    migration.migrate(:up)
    expect(connection.select_values('SELECT sku FROM ai_agent_products ORDER BY id')).to eq([format('PRD-%06d', priced.id), 'PRD-1234567'])
  end

  it 'refuses in the database a duplicate SKU in an AI agent, a SKU of another format, and a price that does not match the price type' do
    product = create(:ai_agent_product, ai_agent: ai_agent, sku: 'PRD-1')
    insert = lambda do |sku, price, price_type|
      connection.execute(<<~SQL.squish)
        INSERT INTO ai_agent_products (account_id, ai_agent_id, name, sku, price, price_type, created_at, updated_at)
        VALUES (#{ai_agent.account_id}, #{ai_agent.id}, 'Lain', '#{sku}', #{price || 'NULL'}, #{price_type ? "'#{price_type}'" : 'NULL'}, now(), now())
      SQL
    end

    expect { connection.transaction(requires_new: true) { insert.call(product.sku, 1, nil) } }.to raise_error(ActiveRecord::RecordNotUnique)
    [['prd-2', 1, nil], ['PRD-3', nil, nil], ['PRD-4', 1, 'contact_for_price'], ['PRD-5', 1, 'free']].each do |sku, price, price_type|
      expect { connection.transaction(requires_new: true) { insert.call(sku, price, price_type) } }.to raise_error(ActiveRecord::StatementInvalid)
    end
    expect { insert.call('PRD-6', nil, 'contact_for_price') }.not_to raise_error
  end
end
