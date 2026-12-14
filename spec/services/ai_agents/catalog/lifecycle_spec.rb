require 'rails_helper'

RSpec.describe AiAgents::Catalog::Lifecycle do
  let(:ai_agent) { create(:ai_agent) }
  let(:parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: %w[A B C]) }
  let(:variant_a) { parent.variants.first }
  let(:variant_b) { parent.variants.second }
  let(:variant_c) { parent.variants.third }

  def lifecycle(product)
    described_class.new(AiAgent::Product.find(product.id))
  end

  def active_ids
    AiAgent::Product.effectively_active.where(id: [parent.id, variant_a.id, variant_b.id, variant_c.id]).order(:id).ids
  end

  it 'archives a variable product without touching its variants and restores the variants that were active before (AC1)' do
    skus = [parent, variant_a, variant_b, variant_c].map(&:sku)
    lifecycle(variant_c).archive!

    lifecycle(parent).archive!
    expect(active_ids).to be_empty
    expect([variant_a, variant_b].map { |variant| variant.reload.archived_at }).to eq([nil, nil])

    lifecycle(parent).restore!
    expect(active_ids).to eq([parent.id, variant_a.id, variant_b.id])
    expect(variant_c.reload.archived_at).to be_present
    expect([parent, variant_a, variant_b, variant_c].map { |product| product.reload.sku }).to eq(skus)
    expect(AiAgent::Product.count).to eq(4)
  end

  it 'archives and restores a simple product, keeping its SKU taken by it' do
    product = create(:ai_agent_product, ai_agent: ai_agent, sku: 'PRD-001')

    lifecycle(product).archive!
    expect(AiAgent::Product.effectively_active.exists?(product.id)).to be(false)
    expect(build(:ai_agent_product, ai_agent: ai_agent, sku: 'prd-001')).not_to be_valid
    expect(build(:ai_agent_variable_product, ai_agent: ai_agent).tap { |copy| copy.variants.first.sku = 'PRD-001' }).not_to be_valid

    lifecycle(product).restore!
    expect(product.reload).to have_attributes(archived_at: nil, sku: 'PRD-001')
  end

  it 'refuses to archive the last active variant, or a variant of an archived variable product, or to restore one of those (AC2)' do
    lifecycle(variant_b).archive!
    lifecycle(variant_c).archive!
    expect { lifecycle(variant_a).archive! }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /last active variant/)

    lifecycle(parent).archive!
    expect { lifecycle(variant_a).archive! }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /variable product is archived/)
    expect { lifecycle(variant_b).restore! }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /variable product is archived/)
    expect(variant_a.reload.archived_at).to be_nil
    expect(variant_b.reload.archived_at).to be_present
  end

  it 'refuses to archive an archived product or to restore an active one' do
    expect { lifecycle(variant_a).restore! }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /not archived/)
    lifecycle(variant_a).archive!
    expect { lifecycle(variant_a).archive! }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /already archived/)
  end

  it 'lets a new variant take the name of an archived one, which then cannot be restored (AC2)' do
    lifecycle(variant_c).archive!
    parent.add_variant!(variant_name: ' c ', price: 1)

    expect { lifecycle(variant_c).restore! }.to raise_error(ActiveRecord::RecordInvalid, /Variant name has already been taken/)
    expect(variant_c.reload.archived_at).to be_present
  end

  it 'records each archive and restore with its operation and who made it in the history of the variable product' do
    user = create(:user)
    Audited.audit_class.as_user(user) do
      lifecycle(variant_c).archive!
      lifecycle(parent).archive!
      lifecycle(parent).restore!
    end

    audits = Audited::Audit.where(auditable: parent).or(Audited::Audit.where(associated: parent)).where(action: 'update').order(:id)
    expect(audits.map { |audit| [audit.auditable_id, audit.comment, audit.audited_changes.keys, audit.user] }).to eq(
      [[variant_c.id, 'archive', ['archived_at'], user], [parent.id, 'archive', ['archived_at'], user], [parent.id, 'restore', ['archived_at'], user]]
    )
  end

  it 'changes the variable product of an archived or restored variant and the promotions of an archived or restored product' do
    product = create(:ai_agent_product, ai_agent: ai_agent)
    promotion = create(:ai_agent_promotion, ai_agent: ai_agent, products: [product])

    expect { lifecycle(variant_c).archive! }.to(change { parent.reload.updated_at })
    expect { lifecycle(product).archive! }.to(change { promotion.reload.updated_at })
    expect { lifecycle(product).restore! }.to(change { promotion.reload.updated_at })
  end

  describe 'convert (#239)' do
    let(:unit) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter') }
    let(:product) do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'OLI-001', name: 'Helix', price: 150_000, price_type: 'starting_from', price_unit: unit,
                                bonus: 'Gratis pasang', stock: 12)
    end

    def text(record)
      AiAgents::KnowledgeIndexer.chunks(AiAgent::Product.find(record.id)).sole.text
    end

    it 'makes a simple product a variable one with the same id, name, image, promotions, and history, whose first variant sells as it did (AC1)' do
      product.image.attach(io: Rails.root.join('spec/assets/avatar.png').open, filename: 'avatar.png', content_type: 'image/png')
      promotion = create(:ai_agent_promotion, ai_agent: ai_agent, products: [product])
      created = product.audits.sole

      expect { lifecycle(product).convert!(variant_name: ' 1L ', sku: 'oli-001-1l') }.to change(AiAgent::Product, :count).by(1)

      expect(product.reload).to have_attributes(product_type: 'variable', sku: 'OLI-001', name: 'Helix', price: nil, price_type: nil, price_unit: nil,
                                                stock: nil, bonus: nil)
      expect([product.image.attached?, promotion.reload.products, product.audits.first]).to eq([true, [product], created])
      expect(product.variants.sole).to have_attributes(sku: 'OLI-001-1L', variant_name: '1L', price: 150_000, price_type: 'starting_from',
                                                       price_unit: unit, stock: 12, bonus: 'Gratis pasang', archived_at: nil)
      expect(product.variants.sole.image).not_to be_attached
      expect(text(product)).to eq(
        "Product: Helix\nDescription: Tune up throttle body\n#{AiAgents::KnowledgeIndexer::VARIANTS_HEADING}\n" \
        '- 1L: Price: starting from IDR 150000.00 per Liter; Stock: 12; Bonus: Gratis pasang'
      )
    end

    it 'generates the SKU of the first variant when it is blank' do
      lifecycle(product).convert!(variant_name: 'Standar', sku: '')

      expect(product.reload.variants.sole.sku).to match(/\APRD-[A-Z0-9]{8}\z/)
    end

    it 'records the convert with who made it and the sale fields moving to the first variant (AC5)' do
      user = create(:user)
      Audited.audit_class.as_user(user) { lifecycle(product).convert!(variant_name: '1L', sku: 'OLI-001-1L') }

      convert = product.audits.last
      created = product.variants.sole.audits.sole
      expect(convert).to have_attributes(action: 'update', comment: 'convert', user: user, id: be < created.id)
      expect(convert.audited_changes).to eq(
        'product_type' => %w[simple variable], 'price' => ['150000.0', nil], 'price_type' => ['starting_from', nil],
        'price_unit_id' => [unit.id, nil], 'stock' => [12, nil], 'bonus' => ['Gratis pasang', nil]
      )
      expect(created).to have_attributes(auditable: product.variants.sole, associated: product, action: 'create', user: user)
      expect(created.audited_changes).to include('sku' => 'OLI-001-1L', 'variant_name' => '1L', 'price' => '150000.0', 'stock' => 12)
    end

    it 'changes nothing when the first variant cannot be created, or the transaction fails (AC2)' do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'TAKEN')
      before = product.reload.attributes
      audits = Audited::Audit.count

      expect { lifecycle(product).convert!(variant_name: ' ', sku: '') }.to raise_error(ActiveRecord::RecordInvalid, /Variant name can't be blank/)
      expect { lifecycle(product).convert!(variant_name: '1L', sku: 'taken') }.to raise_error(ActiveRecord::RecordInvalid, /Sku has already/)
      instance = AiAgent::Product.find(product.id)
      allow(instance).to receive(:build_variant).and_wrap_original do |build, attributes|
        build.call(attributes).tap { |variant| allow(variant).to receive(:save!).and_raise(ActiveRecord::StatementInvalid, 'forced') }
      end
      expect { described_class.new(instance).convert!(variant_name: '1L', sku: '') }.to raise_error(ActiveRecord::StatementInvalid, /forced/)

      expect(product.reload.attributes).to eq(before)
      expect(product.variants).to be_empty
      expect(Audited::Audit.count).to eq(audits)
    end

    it 'refuses a variable product, a variant, and an archived product (AC2)' do
      [parent, variant_a].each do |record|
        expect { lifecycle(record).convert!(variant_name: 'D', sku: '') }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /Only a simple/)
      end
      lifecycle(product).archive!
      expect { lifecycle(product).convert!(variant_name: '1L', sku: '') }.to raise_error(ActiveRecord::RecordInvalid, /Archived products/)
      expect(product.reload).to have_attributes(product_type: 'simple', price: 150_000)
      expect(parent.variants.count).to eq(3)
    end
  end

  describe 'move (#239)' do
    let(:brand) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell') }
    let(:target) do
      create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Rimula', description: 'Oli diesel', brand: brand, variant_names: %w[X Y])
    end

    def text(record)
      AiAgents::KnowledgeIndexer.chunks(AiAgent::Product.find(record.id)).sole.text
    end

    it 'moves a variant with its SKU, sale fields, and image to another variable product, whose details it shares from then on (AC3)' do
      unit = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
      variant_a.update!(price: 99_000, price_type: 'negotiable', price_unit: unit, stock: 4, bonus: 'Gratis')
      variant_a.image.attach(io: Rails.root.join('spec/assets/avatar.png').open, filename: 'avatar.png', content_type: 'image/png')
      kept = variant_a.reload.attributes.except('parent_id', 'updated_at')
      target

      expect { lifecycle(variant_a).move!(AiAgent::Product.find(target.id)) }
        .to(change { parent.reload.updated_at }.and(change { target.reload.updated_at }))

      expect(variant_a.reload).to have_attributes(parent: target, **kept.symbolize_keys)
      expect(variant_a.image).to be_attached
      expect(text(target)).to include("Product: Rimula\nBrand: Shell\nDescription: Oli diesel\n", '- A: Price: IDR 99000.00 per Liter, negotiable')
      expect(text(parent)).not_to include('- A:')
      expect(parent.variants.reload.map(&:variant_name)).to eq(%w[B C])
    end

    it 'records the move with who made it and the variable product before and after (AC5)' do
      user = create(:user)
      Audited.audit_class.as_user(user) { lifecycle(variant_a).move!(AiAgent::Product.find(target.id)) }

      expect(variant_a.audits.last).to have_attributes(action: 'update', comment: 'move', user: user, associated: target,
                                                       audited_changes: { 'parent_id' => [parent.id, target.id] })
    end

    it 'refuses the last active variant, a name the target has, and a variant that is archived or of an archived variable product (AC4)' do
      lifecycle(target.variants.second).archive!
      expect { lifecycle(target.variants.first).move!(AiAgent::Product.find(parent.id)) }
        .to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /last active variant/)

      variant_a.update!(variant_name: 'x')
      expect { lifecycle(variant_a).move!(AiAgent::Product.find(target.id)) }.to raise_error(ActiveRecord::RecordInvalid, /Variant name has already/)

      lifecycle(variant_b).archive!
      expect { lifecycle(variant_b).move!(AiAgent::Product.find(target.id)) }.to raise_error(ActiveRecord::RecordInvalid, /Archived products/)

      lifecycle(target).archive!
      expect { lifecycle(target.variants.first).move!(AiAgent::Product.find(parent.id)) }
        .to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /variable product is archived/)
      expect([variant_a, variant_b].map { |variant| variant.reload.parent }).to eq([parent, parent])
      expect(target.variants.reload.count).to eq(2)
    end

    it 'refuses a target that is simple, archived, a variant, the same product, or of another agent, and a product that is no variant (AC4)' do
      simple = create(:ai_agent_product, ai_agent: ai_agent)
      foreign = create(:ai_agent_variable_product)
      lifecycle(target).archive!

      [simple, target, variant_b, foreign].each do |candidate|
        expect { lifecycle(variant_a).move!(AiAgent::Product.find(candidate.id)) }.to raise_error(ActiveRecord::RecordInvalid)
      end
      [[variant_a, /already belongs/], [simple, /Only a variant/]].each do |record, message|
        expect { lifecycle(record).move!(AiAgent::Product.find(parent.id)) }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, message)
      end
      expect(variant_a.reload.parent).to eq(parent)
    end

    it 'refuses a change of a variant moved to another variable product since it was loaded' do
      stale = AiAgent::Product.find(variant_a.id)
      lifecycle(variant_a).move!(AiAgent::Product.find(target.id))

      expect { described_class.new(stale).archive! }.to raise_error(CustomExceptions::AiAgent::ProductLifecycle, /changed meanwhile/)
      expect(variant_a.reload).to have_attributes(parent: target, archived_at: nil)
    end
  end

  describe 'changes at once' do
    self.use_transactional_tests = false

    # The archives commit, so the rows go once the example ends. Truncating every table outruns the statement timeout.
    after do
      connection = ActiveRecord::Base.connection
      filled = (connection.tables - %w[schema_migrations ar_internal_metadata]).select do |table|
        connection.select_value("SELECT EXISTS (SELECT 1 FROM #{connection.quote_table_name(table)})")
      end
      connection.disable_referential_integrity { filled.each { |table| connection.delete("DELETE FROM #{connection.quote_table_name(table)}") } }
    end

    # The first archive holds the variable product without committing yet; the second must wait for it, and then sees that
    # its variant is the last active one.
    it 'makes the later archive wait for the earlier one and then refuses it' do
      lifecycle(variant_c).archive!
      archived = Queue.new
      release = Queue.new

      earlier = Thread.new do
        AiAgent::Product.connection_pool.with_connection do
          AiAgent::Product.transaction do
            lifecycle(variant_a).archive!
            archived << true
            release.pop
          end
        end
      end
      archived.pop
      later = Thread.new do
        AiAgent::Product.connection_pool.with_connection { lifecycle(variant_b).archive! }
      rescue CustomExceptions::AiAgent::ProductLifecycle => e
        e.message
      end

      waiting = 'SELECT count(1) FROM pg_locks WHERE NOT granted'
      Timeout.timeout(5) { sleep 0.05 until ActiveRecord::Base.connection.select_value(waiting).positive? }
      release << true
      earlier.join

      expect(later.value).to match(/last active variant/)
      expect(parent.variants.reload.reject(&:archived_at?)).to eq([variant_b])
    ensure
      release << true
      [earlier, later].compact.each { |thread| thread.join(5) }
    end

    # Two moves crossing between the same two variable products lock them in the same order, so the later one waits for the
    # earlier one instead of each holding the lock the other waits for.
    it 'makes the later of two crossing moves wait for the earlier one, without a deadlock (#239)' do
      moving = AiAgent::Product.find(variant_a.id)
      target = create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: %w[X Y])
      first_lock = moving.parent
      locked = Queue.new
      release = Queue.new
      allow(first_lock).to receive(:lock!).and_wrap_original do |lock|
        lock.call.tap do
          locked << true
          release.pop
        end
      end

      earlier = Thread.new do
        AiAgent::Product.connection_pool.with_connection { described_class.new(moving).move!(AiAgent::Product.find(target.id)) }
      end
      locked.pop
      later = Thread.new do
        AiAgent::Product.connection_pool.with_connection { lifecycle(target.variants.first).move!(AiAgent::Product.find(parent.id)) }
      end

      waiting = 'SELECT count(1) FROM pg_locks WHERE NOT granted'
      Timeout.timeout(5) { sleep 0.05 until ActiveRecord::Base.connection.select_value(waiting).positive? }
      release << true
      [earlier, later].each(&:join)

      expect(parent.variants.reload.map(&:variant_name)).to eq(%w[B C X])
      expect(target.variants.reload.map(&:variant_name)).to eq(%w[A Y])
    ensure
      release << true
      [earlier, later].compact.each { |thread| thread.join(5) }
    end
  end
end
