require 'rails_helper'

RSpec.describe AiAgents::CategoryListing do
  let(:ai_agent) { create(:ai_agent) }
  let(:services) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Layanan') }
  let(:oil) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli') }

  def listing(query)
    described_class.new(ai_agent: ai_agent, query: query).perform
  end

  it 'lists every active product of the category the message names with its price, as an unsaved chunk (AC1)' do
    hour = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Jam')
    create(:ai_agent_product, ai_agent: ai_agent, category: services, name: 'Spooring', price: 150_000, price_type: 'starting_from')
    create(:ai_agent_product, ai_agent: ai_agent, category: services, name: 'Cuci Mobil', price: 50_000)
    create(:ai_agent_product, ai_agent: ai_agent, category: services, name: 'Overhaul Mesin', price: nil, price_type: 'contact_for_price')
    create(:ai_agent_product, ai_agent: ai_agent, category: services, name: 'Detailing', price: 200_000, price_type: 'negotiable', price_unit: hour)
    create(:ai_agent_product, ai_agent: ai_agent, category: oil, name: 'Oli Shell')
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Aki GS')

    result = listing('Ada layanan apa saja?')

    expect(result.categories).to eq([services])
    expect(result.chunk).to have_attributes(new_record?: true, ai_agent_id: ai_agent.id, account_id: ai_agent.account_id,
                                            chunkable_type: 'AiAgent::ProductOption', chunkable_id: nil)
    expect(result.chunk.content).to eq(<<~TEXT.chomp)
      Product list by category:
      Category: Layanan (4 active products, all listed)
      - Cuci Mobil (price: IDR 50000.00)
      - Detailing (price: IDR 200000.00 per Jam, negotiable)
      - Overhaul Mesin (price: not listed, the customer must confirm it with the staff)
      - Spooring (price: starting from IDR 150000.00)
    TEXT
  end

  it 'finds a category by its whole name in any case and in the word forms of keyword search, without asking a model' do
    create(:ai_agent_product, ai_agent: ai_agent, category: oil, name: 'Oli Shell')
    spare_parts = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Suku Cadang')
    create(:ai_agent_product, ai_agent: ai_agent, category: spare_parts, name: 'Kampas Rem')

    expect(listing('OLI apa yang ada?').categories).to eq([oil])
    expect(listing('olinya ada apa saja?').categories).to eq([oil])
    expect(listing('Suku cadang apa saja yang dijual?').categories).to eq([spare_parts])
    expect(listing('Ada cadang suku?')).to be_nil
    expect(listing('Nonton olimpiade?')).to be_nil
  end

  it 'finds a category by any part of its name split at & / , + and the words dan and and (#448 AC1-AC4)' do
    lubricants = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli & Pelumas')
    create(:ai_agent_product, ai_agent: ai_agent, category: lubricants, name: 'Shell Helix')
    batteries = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Aki')
    create(:ai_agent_product, ai_agent: ai_agent, category: batteries, name: 'GS Astra')

    ['ada oli apa aja?', 'pelumas apa saja yang ada?', 'Kak, produk oli dan pelumas apa aja yang ada?', 'olinya ada apa aja kak',
     'ada oli & pelumas apa aja?', 'ada oli pelumas apa aja?'].each do |query|
      expect(listing(query).categories).to eq([lubricants]), query
    end
    expect(listing('ada aki apa aja?').categories).to eq([batteries])
    expect(listing('Ada promo apa?')).to be_nil
  end

  it 'splits a name at each separator, and at dan or and only as whole words (#448)' do
    names = ['Ban/Velg', 'Filter, Busi + Wiper', 'Tires and Wheels', 'Dandang Kukus']
    categories = names.map { |name| create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: name) }
    categories.each { |category| create(:ai_agent_product, ai_agent: ai_agent, category: category) }

    expect(listing('Velg apa saja?').categories.map(&:name)).to eq(['Ban/Velg'])
    expect(listing('Busi dan wiper apa saja?').categories.map(&:name)).to eq(['Filter, Busi + Wiper'])
    expect(listing('Any wheels?').categories.map(&:name)).to eq(['Tires and Wheels'])
    expect(listing('Ada dandang kukus?').categories.map(&:name)).to eq(['Dandang Kukus'])
    expect(listing('Kukus apa saja?')).to be_nil
  end

  it 'ignores the empty parts a separator at either end of a name, or a name of separators only, leaves (#448 AC5)' do
    batteries = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: '& Aki /')
    create(:ai_agent_product, ai_agent: ai_agent, category: batteries)
    separators_only = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'dan')
    create(:ai_agent_product, ai_agent: ai_agent, category: separators_only)

    expect(listing('Ada aki dan ban apa saja?').categories).to eq([batteries])
    expect(listing('Jam buka bengkel kapan?')).to be_nil
  end

  it "lists only the products of this agent's categories" do
    other_category = create(:ai_agent_product_option, kind: 'category', name: 'Oli')
    create(:ai_agent_product, ai_agent: other_category.ai_agent, category: other_category, name: 'Oli Lain')

    expect(listing('Olinya apa saja?')).to be_nil
  end

  it 'lists effectively active products only, a variable product with its active variants (AC3)' do
    AiAgents::Catalog::Lifecycle.new(create(:ai_agent_product, ai_agent: ai_agent, category: oil, name: 'Oli Bekas')).archive!
    archived_parent = create(:ai_agent_variable_product, ai_agent: ai_agent, category: oil, name: 'Oli Lama', variant_names: %w[1L])
    AiAgents::Catalog::Lifecycle.new(archived_parent).archive!
    variable = create(:ai_agent_variable_product, ai_agent: ai_agent, category: oil, name: 'Oli Shell Helix', variant_names: %w[1L 4L])
    AiAgents::Catalog::Lifecycle.new(variable.variants.last).archive!
    variable.reload.add_variant!(variant_name: '5L', price: 600_000, stock: 2, price_type: 'starting_from')

    expect(listing('Ada oli apa?').chunk.content).to eq(<<~TEXT.chomp)
      Product list by category:
      Category: Oli (1 active product, all listed)
      - Oli Shell Helix (variants: 1L, price: IDR 150000.00; 5L, price: starting from IDR 600000.00)
    TEXT
  end

  it 'gives no list for a category without an active product' do
    AiAgents::Catalog::Lifecycle.new(create(:ai_agent_product, ai_agent: ai_agent, category: oil)).archive!

    expect(listing('Oli apa saja?')).to be_nil
  end

  it 'lists up to MAX_PRODUCTS products in all, by category and product name, and says how many each leaves out (AC2)' do
    stub_const("#{described_class}::MAX_PRODUCTS", 3)
    %w[Ganti Cuci Balancing].each { |name| create(:ai_agent_product, ai_agent: ai_agent, category: services, name: name, price: 10_000) }
    %w[Shell Castrol].each { |name| create(:ai_agent_product, ai_agent: ai_agent, category: oil, name: name, price: 20_000) }

    result = listing('Layanan dan oli apa saja?')

    expect(result.categories).to eq([services, oil])
    expect(result.chunk.content).to eq(<<~TEXT.chomp)
      Product list by category:
      Category: Layanan (3 active products, all listed)
      - Balancing (price: IDR 10000.00)
      - Cuci (price: IDR 10000.00)
      - Ganti (price: IDR 10000.00)
      Category: Oli (2 active products, 0 listed, 2 not listed)
    TEXT
    expect(listing('Oli apa saja?').chunk.content).to eq(<<~TEXT.chomp)
      Product list by category:
      Category: Oli (2 active products, all listed)
      - Castrol (price: IDR 20000.00)
      - Shell (price: IDR 20000.00)
    TEXT
  end

  it 'renders the products and category as they are now, without indexing them again (AC6)' do
    product = create(:ai_agent_product, ai_agent: ai_agent, category: oil, name: 'Oli Shell', price: 95_000)
    product.update!(price: 99_000)
    oil.update!(name: 'Pelumas')
    create(:ai_agent_product, ai_agent: ai_agent, category: oil, name: 'Oli Castrol', price: 90_000)

    expect(listing('Oli apa saja?')).to be_nil
    expect(listing('Pelumas apa saja?').chunk.content).to eq(<<~TEXT.chomp)
      Product list by category:
      Category: Pelumas (2 active products, all listed)
      - Oli Castrol (price: IDR 90000.00)
      - Oli Shell (price: IDR 99000.00)
    TEXT
  end
end
