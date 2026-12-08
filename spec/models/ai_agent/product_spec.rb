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

  describe 'variable products and variants (#237)' do
    let(:brand) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell') }
    let(:category) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli Mesin') }
    let(:unit) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter') }
    let(:parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Helix Ultra', variant_names: ['5W-30 / 1L']) }

    it 'creates a variable product with its variants at once, each with its own SKU, price, stock, and bonus and the rest of the parent' do
      product = ai_agent.products.new(product_type: 'variable', name: 'Helix Ultra', description: 'Oli mesin', brand: brand, category: category)
      product.build_variant(sku: ' hx-1l ', variant_name: ' 5W-30 / 1L ', price: 150_000, price_unit: unit, stock: 20, bonus: 'Gratis pasang')
      product.build_variant(variant_name: '5W-30 / 4L', price: 550_000, price_type: 'starting_from', stock: 0)

      expect { product.save! }.to change(described_class, :count).by(3)

      expect(product.reload).to have_attributes(product_type: 'variable', sku: match(/\APRD-[A-Z0-9]{8}\z/), price: nil, price_type: nil,
                                                price_unit: nil, stock: nil, bonus: nil)
      expect(product.variants.map { |variant| variant.attributes.slice('sku', 'variant_name', 'price', 'price_type', 'stock', 'bonus') }).to match(
        [{ 'sku' => 'HX-1L', 'variant_name' => '5W-30 / 1L', 'price' => 150_000, 'price_type' => nil, 'stock' => 20, 'bonus' => 'Gratis pasang' },
         { 'sku' => match(/\APRD-[A-Z0-9]{8}\z/), 'variant_name' => '5W-30 / 4L', 'price' => 550_000, 'price_type' => 'starting_from',
           'stock' => 0, 'bonus' => nil }]
      )
      expect(product.variants).to all(have_attributes(product_type: 'variant', parent: product, ai_agent: ai_agent, account_id: ai_agent.account_id,
                                                      name: nil, description: nil, brand: nil, category: nil))
    end

    it 'refuses a variable product without variants or with a price, stock, or bonus of its own, saving nothing' do
      expect(ai_agent.products.new(product_type: 'variable', name: 'Helix').tap(&:valid?).errors.attribute_names).to eq([:variants])

      priced = ai_agent.products.new(product_type: 'variable', name: 'Helix', price: 1, price_type: 'fixed', price_unit: unit, stock: 2, bonus: 'b')
      priced.build_variant(variant_name: '1L', price: 1)
      expect { priced.save }.not_to change(described_class, :count)
      expect(priced.errors.attribute_names).to contain_exactly(:price, :price_type, :price_unit_id, :stock, :bonus)
    end

    it 'refuses variant names of one parent that differ only in case or surrounding spaces, added together or one after another' do
      product = ai_agent.products.new(product_type: 'variable', name: 'Helix')
      product.build_variant(variant_name: '5W-30 / 1L', price: 1)
      product.build_variant(variant_name: ' 5w-30 / 1l ', price: 2)
      expect { product.save }.not_to change(described_class, :count)
      expect(product.errors.attribute_names).to eq([:'variants.variant_name'])

      expect do
        parent.add_variant!(variant_name: ' 5w-30 / 1l ', price: 1)
      end.to raise_error(ActiveRecord::RecordInvalid, /Variant name has already been taken/)
      expect(create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: ['5W-30 / 1L']).variants.sole.variant_name).to eq('5W-30 / 1L')
    end

    it 'refuses a variant SKU that a simple product, a variable product, or another variant of the agent has, added together or one after another' do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'SIMPLE-1')

      ['simple-1', parent.sku, parent.variants.sole.sku.downcase].each do |sku|
        expect do
          parent.add_variant!(sku: sku, variant_name: "Lain #{sku}", price: 1)
        end.to raise_error(ActiveRecord::RecordInvalid, /Sku has already been taken/)
      end
      product = ai_agent.products.new(product_type: 'variable', name: 'Helix')
      product.build_variant(sku: 'HX-1', variant_name: '1L', price: 1)
      product.build_variant(sku: 'hx-1', variant_name: '4L', price: 2)
      expect(product.tap(&:valid?).errors.attribute_names).to eq([:'variants.sku'])
    end

    it 'takes only a variable product of its own AI agent as parent' do
      simple = create(:ai_agent_product, ai_agent: ai_agent)
      foreign = create(:ai_agent_variable_product)

      [simple, foreign, parent.variants.sole].each do |candidate|
        variant = ai_agent.products.new(product_type: 'variant', parent: candidate, variant_name: '4L', price: 1)
        expect(variant).not_to be_valid
        expect(variant.errors.attribute_names).to eq([:parent])
      end
      expect(ai_agent.products.new(product_type: 'variant', variant_name: '4L', price: 1).tap(&:valid?).errors.attribute_names).to eq([:parent])
    end

    it 'keeps name, description, brand, and category on the parent, a variant name on a variant only, and a price on each variant' do
      variant = parent.build_variant(variant_name: '4L', name: 'Helix 4L', description: 'Lain', brand: brand, category: category, price: nil)
      expect(variant).not_to be_valid
      expect(variant.errors.attribute_names).to contain_exactly(:name, :description, :brand_id, :category_id, :price)

      simple = build(:ai_agent_product, ai_agent: ai_agent, variant_name: '4L')
      expect(simple).not_to be_valid
      expect(simple.errors.attribute_names).to eq([:variant_name])
      expect(parent.build_variant(variant_name: 'Konsultasi', price_type: 'contact_for_price')).to be_valid
    end

    it 'is simple, variable, or a variant, and changes its type only from simple to variable (#239)' do
      simple = create(:ai_agent_product, ai_agent: ai_agent, price: nil, price_type: 'contact_for_price', stock: nil)
      variant = parent.variants.sole

      [[parent, 'simple'], [variant, 'simple'], [variant, 'variable'], [simple, 'variant']].each do |product, product_type|
        product.product_type = product_type
        expect(product.tap(&:valid?).errors.attribute_names).to include(:product_type)
      end
      simple.product_type = 'variable'
      simple.price_type = nil
      expect(simple).to be_valid
      expect(build(:ai_agent_product, ai_agent: ai_agent, product_type: 'bundle').tap(&:valid?).errors.attribute_names).to eq([:product_type])
    end

    it 'changes its parent when it is added or changed, so the parent is indexed again' do
      expect { parent.add_variant!(variant_name: '4L', price: 550_000) }.to(change { parent.reload.updated_at })
      expect { parent.variants.first.update!(stock: 3) }.to(change { parent.reload.updated_at })
    end

    it 'records who created and changed a variant, which the history of its parent finds' do
      user = create(:user)
      variant = Audited.audit_class.as_user(user) { parent.add_variant!(variant_name: '4L', price: 550_000) }
      Audited.audit_class.as_user(user) { variant.update!(price: 560_000) }

      audits = parent.associated_audits.where(auditable: variant).order(:version)
      expect(audits.map { |audit| [audit.action, audit.user] }).to eq([['create', user], ['update', user]])
      expect(audits.first.audited_changes).to include('product_type' => 'variant', 'parent_id' => parent.id, 'variant_name' => '4L')
      expect(audits.last.audited_changes).to eq('price' => ['550000.0', '560000.0'])
    end

    it 'deletes a variable product with its variants' do
      parent.add_variant!(variant_name: '4L', price: 550_000)

      expect { parent.destroy! }.to change(described_class, :count).by(-3)
    end
  end

  describe 'archived products (#238)' do
    let(:simple) { create(:ai_agent_product, ai_agent: ai_agent) }
    let(:parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: %w[1L 4L]) }

    it 'is effectively active only while neither it nor its variable product is archived' do
      simple
      AiAgents::Catalog::Lifecycle.new(parent.variants.second).archive!
      expect(described_class.effectively_active.where(ai_agent: ai_agent).order(:id).ids).to eq([simple.id, parent.id, parent.variants.first.id])

      AiAgents::Catalog::Lifecycle.new(parent.reload).archive!
      create(:ai_agent_product, ai_agent: ai_agent).tap { |product| AiAgents::Catalog::Lifecycle.new(product).archive! }
      expect(described_class.effectively_active.where(ai_agent: ai_agent).ids).to eq([simple.id])
    end

    it 'cannot be changed, nor can an archived variable product or its variants, until restored' do
      AiAgents::Catalog::Lifecycle.new(simple).archive!
      AiAgents::Catalog::Lifecycle.new(parent).archive!

      expect(simple.reload.update(stock: 1)).to be(false)
      expect(simple.errors.full_messages).to eq(['Archived products cannot be changed. Restore the product first'])
      expect(parent.reload.update(name: 'Helix')).to be(false)
      expect(parent.variants.first.update(price: 1)).to be(false)
      expect { parent.reload.add_variant!(variant_name: '5L', price: 1) }.to raise_error(ActiveRecord::RecordInvalid, /Archived products/)

      AiAgents::Catalog::Lifecycle.new(simple.reload).restore!
      expect(simple.reload.update(stock: 1)).to be(true)
    end

    it 'leaves a variant name free once its variant is archived' do
      AiAgents::Catalog::Lifecycle.new(parent.variants.second).archive!

      expect(parent.reload.add_variant!(variant_name: '4l', price: 1)).to be_persisted
      expect(parent.variants.reload.map { |variant| [variant.variant_name, variant.archived_at?] })
        .to eq([['1L', false], ['4L', true], ['4l', false]])
    end
  end

  describe 'two variants with the same name added at once (#237)' do
    self.use_transactional_tests = false

    # The requests commit, so the rows go once the example ends. Truncating every table outruns the statement timeout.
    after do
      connection = ActiveRecord::Base.connection
      filled = (connection.tables - %w[schema_migrations ar_internal_metadata]).select do |table|
        connection.select_value("SELECT EXISTS (SELECT 1 FROM #{connection.quote_table_name(table)})")
      end
      connection.disable_referential_integrity { filled.each { |table| connection.delete("DELETE FROM #{connection.quote_table_name(table)}") } }
    end

    # The first request holds the parent without committing yet; the second must wait for it, and then sees its variant.
    it 'makes the later request wait for the earlier one and then refuses it' do
      parent = create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: ['1L'])
      added = Queue.new
      release = Queue.new

      earlier = Thread.new do
        described_class.connection_pool.with_connection do
          described_class.transaction do
            described_class.find(parent.id).add_variant!(variant_name: '4L', price: 550_000)
            added << true
            release.pop
          end
        end
      end
      added.pop
      later = Thread.new do
        described_class.connection_pool.with_connection { described_class.find(parent.id).add_variant!(variant_name: ' 4l ', price: 560_000) }
      rescue ActiveRecord::RecordInvalid => e
        e.record.errors.attribute_names
      end

      waiting = 'SELECT count(1) FROM pg_locks WHERE NOT granted'
      Timeout.timeout(5) { sleep 0.05 until ActiveRecord::Base.connection.select_value(waiting).positive? }
      release << true
      earlier.join

      expect(later.value).to eq([:variant_name])
      expect(parent.variants.reload.map { |variant| [variant.variant_name, variant.price] }).to eq([['1L', 150_000], ['4L', 550_000]])
    ensure
      release << true
      [earlier, later].compact.each { |thread| thread.join(5) }
    end
  end
end
