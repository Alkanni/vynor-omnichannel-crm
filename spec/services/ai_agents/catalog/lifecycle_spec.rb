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

  describe 'the last two active variants archived at once' do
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
  end
end
