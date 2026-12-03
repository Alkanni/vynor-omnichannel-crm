require 'rails_helper'

RSpec.describe AiAgent::Product do
  let(:ai_agent) { create(:ai_agent) }

  it 'takes the account of its AI agent' do
    expect(create(:ai_agent_product, ai_agent: ai_agent).account_id).to eq(ai_agent.account_id)
  end

  it 'validates name, description, bonus, and numbers' do
    product = build(:ai_agent_product, ai_agent: ai_agent, name: '', description: 'a' * 5_001, bonus: 'a' * 5_001, price: -1, stock: 1.5)

    expect(product).not_to be_valid
    expect(product.errors.attribute_names).to contain_exactly(:name, :description, :bonus, :price, :stock)
    expect(build(:ai_agent_product, ai_agent: ai_agent, price: 'abc')).not_to be_valid
    expect(build(:ai_agent_product, ai_agent: ai_agent, stock: -2)).not_to be_valid
  end

  describe 'SKU' do
    it 'is stored trimmed in capitals, keeping leading zeros' do
      expect(create(:ai_agent_product, ai_agent: ai_agent, sku: ' prd-001 ').sku).to eq('PRD-001')
      expect(create(:ai_agent_product, ai_agent: ai_agent, sku: '000123').reload.sku).to eq('000123')
    end

    it 'takes letters, digits, dashes, underscores, and dots only, starting with a letter or digit, up to 64 characters' do
      expect(build(:ai_agent_product, ai_agent: ai_agent, sku: 'OLI_HX.1L-A')).to be_valid
      ['PRD 001', 'PRD/001', '-PRD', '.PRD', 'A' * 65].each do |sku|
        expect(build(:ai_agent_product, ai_agent: ai_agent, sku: sku)).not_to be_valid, sku
      end
    end

    it 'is unique within the AI agent regardless of case, while another AI agent may use it' do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'PRD-001')

      duplicate = build(:ai_agent_product, ai_agent: ai_agent, sku: 'prd-001')
      expect(duplicate).not_to be_valid
      expect(duplicate.errors.attribute_names).to eq([:sku])
      expect(build(:ai_agent_product, ai_agent: create(:ai_agent), sku: 'PRD-001')).to be_valid
    end

    it 'is generated as PRD- and 8 letters or digits when left blank, again when the generated one is taken' do
      expect(create(:ai_agent_product, ai_agent: ai_agent, sku: '').sku).to match(/\APRD-[A-Z0-9]{8}\z/)

      allow(described_class).to receive(:exists?).and_return(true, false)
      expect(create(:ai_agent_product, ai_agent: ai_agent, sku: nil).sku).to match(/\APRD-[A-Z0-9]{8}\z/)
      expect(described_class).to have_received(:exists?).twice
    end

    it 'never changes' do
      product = create(:ai_agent_product, ai_agent: ai_agent, sku: 'PRD-001')

      product.update!(sku: 'PRD-002', name: 'Baru')

      expect(product.reload).to have_attributes(sku: 'PRD-001', name: 'Baru')
    end
  end

  describe 'price type' do
    it 'requires a price unless it is Contact for Price, and accepts 0' do
      [nil, '', 'fixed', 'starting_from', 'negotiable'].each do |price_type|
        product = build(:ai_agent_product, ai_agent: ai_agent, price_type: price_type, price: nil)
        expect(product).not_to be_valid, price_type.inspect
        expect(product.errors.attribute_names).to eq([:price])
        expect(build(:ai_agent_product, ai_agent: ai_agent, price_type: price_type, price: 0)).to be_valid
      end
      expect(build(:ai_agent_product, ai_agent: ai_agent, price_type: 'contact_for_price', price: nil)).to be_valid
      unknown = build(:ai_agent_product, ai_agent: ai_agent, price_type: 'free', price: 1)
      expect(unknown).not_to be_valid
      expect(unknown.errors.attribute_names).to eq([:price_type])
    end

    it 'refuses a price with Contact for Price, but clears the old one when switching to it without a new price' do
      priced = build(:ai_agent_product, ai_agent: ai_agent, price_type: 'contact_for_price', price: 1)
      expect(priced).not_to be_valid
      expect(priced.errors.attribute_names).to eq([:price])

      product = create(:ai_agent_product, ai_agent: ai_agent, price: 50_000)
      expect(product.update(price_type: 'contact_for_price', price: 60_000)).to be(false)
      product.reload.update!(price_type: 'contact_for_price')
      expect(product.reload).to have_attributes(price_type: 'contact_for_price', price: nil)
    end

    it 'stores a blank price type as none, which is a fixed price' do
      expect(create(:ai_agent_product, ai_agent: ai_agent, price_type: '').price_type).to be_nil
    end
  end

  it 'records stock 0 as 0 and a blank one as not recorded' do
    expect(create(:ai_agent_product, ai_agent: ai_agent, stock: 0).reload.stock).to eq(0)
    expect(create(:ai_agent_product, ai_agent: ai_agent, stock: nil).reload.stock).to be_nil
  end

  it 'takes brand, category, and price unit only from the options of that kind of its AI agent' do
    brand = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand')
    category = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category')
    unit = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit')
    expect(build(:ai_agent_product, ai_agent: ai_agent, brand: brand, category: category, price_unit: unit)).to be_valid

    foreign = create(:ai_agent_product_option, kind: 'brand')
    product = build(:ai_agent_product, ai_agent: ai_agent, brand_id: foreign.id, category: brand, price_unit_id: 0)
    expect(product).not_to be_valid
    expect(product.errors.attribute_names).to contain_exactly(:brand, :category, :price_unit)
  end

  it 'records who created and changed which fields, and nothing for a save without changes' do
    user = create(:user)
    product = Audited.audit_class.as_user(user) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'PRD-1', name: 'Oli', price: 10) }

    Audited.audit_class.as_user(user) { product.update!(price: 12, stock: product.stock) }
    product.update!(name: 'Oli', price: 12)

    expect(product.audits.map { |audit| [audit.action, audit.user] }).to eq([['create', user], ['update', user]])
    expect(product.audits.first.audited_changes).to include('sku' => 'PRD-1', 'name' => 'Oli', 'product_type' => 'simple')
    expect(product.audits.last.audited_changes.keys).to eq(['price'])
  end

  it 'no longer uses weight' do
    expect(described_class.column_names).not_to include('weight')
  end

  it 'prices products in the installation currency, IDR unless set' do
    expect(described_class.currency).to eq('IDR')

    create(:installation_config, name: 'AI_AGENT_PRODUCT_CURRENCY', value: 'USD')

    expect(described_class.currency).to eq('USD')
  end

  it 'accepts image uploads' do
    product = build(:ai_agent_product, ai_agent: ai_agent)
    product.image.attach(io: Rails.root.join('spec/assets/avatar.png').open, filename: 'avatar.png', content_type: 'image/png')

    expect(product).to be_valid
  end

  it 'rejects non image files' do
    product = build(:ai_agent_product, ai_agent: ai_agent)
    product.image.attach(io: Rails.root.join('spec/assets/sample.pdf').open, filename: 'sample.pdf', content_type: 'application/pdf')

    expect(product).not_to be_valid
    expect(product.errors.attribute_names).to eq([:image])
  end

  describe 'linked promotions' do
    let(:product) { create(:ai_agent_product, ai_agent: ai_agent) }
    let!(:promotion) { create(:ai_agent_promotion, ai_agent: ai_agent, products: [product]) }
    let!(:other_promotion) { create(:ai_agent_promotion, ai_agent: ai_agent) }

    it 'changes the promotions it is linked to when it is renamed, so their chunks name it again' do
      expect { product.update!(price: 1) }.not_to(change { promotion.reload.updated_at })
      expect { product.update!(name: 'Stabill') }.to(change { promotion.reload.updated_at })
      expect { product.update!(name: 'Stabill 2') }.not_to(change { other_promotion.reload.updated_at })
    end

    it 'changes the promotions it is linked to and unlinks them when it is deleted, keeping the promotions' do
      expect { product.destroy! }.to(change { promotion.reload.updated_at })
      expect(promotion.products).to be_empty
      expect(AiAgent::PromotionProduct.count).to eq(0)
    end
  end
end
