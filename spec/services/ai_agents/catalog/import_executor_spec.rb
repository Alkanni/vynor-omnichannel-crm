require 'rails_helper'

RSpec.describe AiAgents::Catalog::ImportExecutor do
  let(:ai_agent) { create(:ai_agent) }
  let(:user) { create(:user, account: ai_agent.account, role: :administrator) }
  let(:header) { AiAgent::ProductImport::COLUMNS.join(',') }
  let(:example) do
    <<~CSV
      #{header}
      simple,,FLT-001,Filter Oli Toyota,Filter oli kendaraan,Toyota,Spare Part,,85000,Fixed Price,Per Unit,,20
      variable,,SHELL-001,Shell Helix Ultra,Oli mesin full synthetic,Shell,Oli Mesin,,,,,,
      variant,SHELL-001,OLI-001,,,,,5W-30 / 1L,150000,Fixed Price,Per Liter,Gratis pemasangan,20
      variant,SHELL-001,OLI-002,,,,,5W-30 / 4L,550000,Starting From,Per Package,,10
      simple,,SVC-001,Perbaikan Mesin,Memerlukan pemeriksaan,,,,,Contact for Price,Per Service,,0
    CSV
  end

  # A preview of csv as the upload makes it, confirmed.
  def preview(csv)
    file = Tempfile.create(['products', '.csv']) do |tempfile|
      tempfile.write(csv)
      tempfile.close
      Rack::Test::UploadedFile.new(tempfile.path, 'text/csv')
    end
    plan = AiAgents::Catalog::ImportPlanner.new(ai_agent, AiAgents::Catalog::SpreadsheetReader.new(file).rows).perform
    ai_agent.product_imports.create!(user: user, filename: 'products.csv', file_format: 'csv', status: 'queued', expires_at: 1.day.from_now, **plan)
  end

  def import(csv)
    preview(csv).tap { |import| described_class.new(import).perform }
  end

  def results(import)
    import.reload.rows.to_h { |row| [row['values']['sku'], row['result']] }
  end

  it 'saves each group, recording the user and the import in the history (AC10)' do
    import = import(example)

    audits = Audited::Audit.where(auditable_type: [AiAgent::Product.name, AiAgent::ProductOption.name])
    expect(audits.count).to eq(5 + 8)
    expect(audits.pluck(:user_id, :comment).uniq).to eq([[user.id, "import:#{import.id}"]])
    expect(import.reload).to have_attributes(status: 'completed', completed_at: be_present)
    expect(import.summary['result']).to eq('created' => 5)
    expect(import.groups.pluck('result')).to all(eq('status' => 'saved'))
  end

  it 'creates the products of the file with their options' do
    import(example)

    shell = ai_agent.products.find_by!(sku: 'SHELL-001')
    expect(shell).to have_attributes(product_type: 'variable', name: 'Shell Helix Ultra')
    expect(shell.brand.name).to eq('Shell')
    expect(shell.variants.map { |variant| [variant.sku, variant.variant_name, variant.price, variant.price_type, variant.price_unit.name] })
      .to eq([['OLI-001', '5W-30 / 1L', 150_000, 'fixed', 'Per Liter'], ['OLI-002', '5W-30 / 4L', 550_000, 'starting_from', 'Per Package']])
    expect(ai_agent.products.find_by!(sku: 'SVC-001')).to have_attributes(price: nil, price_type: 'contact_for_price', stock: 0)
  end

  it 'changes nothing when the same file is imported again (AC3)' do
    import(example)
    audits = Audited::Audit.count

    second = import(example)

    expect(second.summary['preview']).to include('unchanged' => 5, 'create' => 0, 'update' => 0)
    expect(second.summary['result']).to eq('unchanged' => 5)
    expect([ai_agent.products.count, ai_agent.product_options.count, Audited::Audit.count]).to eq([5, 8, audits])
  end

  it 'changes only the filled cells and the products of the file, keeping the image (AC4)' do
    product = create(:ai_agent_product, ai_agent: ai_agent, sku: 'FLT-001', name: 'Filter', description: 'Oli', price: 85_000, stock: 20)
    product.image.attach(io: Rails.root.join('spec/assets/avatar.png').open, filename: 'avatar.png', content_type: 'image/png')
    other = create(:ai_agent_product, ai_agent: ai_agent, sku: 'OTHER-1', price: 1_000, stock: 1)
    contact = create(:ai_agent_product, ai_agent: ai_agent, sku: 'CFP-1', price: 50_000)

    import = import(<<~CSV)
      #{header}
      simple,,FLT-001,,,,,,0,,,,0
      simple,,CFP-1,,,,,,,Contact for Price,,,
    CSV

    expect(results(import)).to eq('FLT-001' => 'updated', 'CFP-1' => 'updated')
    expect(product.reload).to have_attributes(name: 'Filter', description: 'Oli', price: 0, stock: 0)
    expect(product.image.blob.filename.to_s).to eq('avatar.png')
    expect(contact.reload).to have_attributes(price: nil, price_type: 'contact_for_price')
    expect(other.reload).to have_attributes(price: 1_000, stock: 1, updated_at: other.updated_at)
    expect(product.audits.last.audited_changes).to eq('price' => ['85000.0', '0.0'], 'stock' => [20, 0])
  end

  describe 'a group that fails (AC6, AC7, AC11)' do
    let(:csv) do
      <<~CSV
        #{header}
        variable,,NEW-1,Oli Baru,,Merek Baru,,,,,,,
        variant,NEW-1,NEW-1-A,,,,,1L,1000,,Liter Baru,,
        variant,NEW-1,NEW-1-B,,,,,4L,4000,,,,
        simple,,FLT-1,Filter,,merek lama,,,5000,,,,
      CSV
    end

    before { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Merek Lama') }

    it 'saves nothing of the group, its new options included, while the other groups are saved' do
      allow_any_instance_of(AiAgent::Product).to receive(:save!).and_wrap_original do |save, *args| # rubocop:disable RSpec/AnyInstance
        raise ActiveRecord::StatementInvalid, 'disk full' if save.receiver.sku == 'NEW-1'

        save.call(*args)
      end

      import = import(csv)

      expect(results(import)).to eq('NEW-1' => 'failed', 'NEW-1-A' => 'failed', 'NEW-1-B' => 'failed', 'FLT-1' => 'created')
      expect(import.groups.first['result']).to eq('status' => 'failed', 'message' => 'Nothing of this group was saved: disk full')
      expect(ai_agent.products.pluck(:sku)).to eq(['FLT-1'])
      expect(ai_agent.product_options.pluck(:name)).to eq(['Merek Lama'])
      expect(ai_agent.products.first.brand.name).to eq('Merek Lama')
    end

    it 'skips a group with an invalid row and saves the others' do
      import = import(csv.sub('4L,4000', '4L,'))

      expect(results(import)).to eq('NEW-1' => 'skipped', 'NEW-1-A' => 'skipped', 'NEW-1-B' => 'invalid', 'FLT-1' => 'created')
      expect(import.summary['result']).to eq('skipped' => 2, 'invalid' => 1, 'created' => 1)
      expect(ai_agent.products.pluck(:sku)).to eq(['FLT-1'])
      expect(ai_agent.product_options.pluck(:name)).to eq(['Merek Lama'])
    end

    it 'saves nothing of an existing variable product whose transaction fails after its writes' do
      parent = create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'VAR-1', name: 'Oli', variant_names: %w[1L])
      import = preview("#{header}\nvariable,,VAR-1,Oli Baru,,,,,,,,,\nvariant,VAR-1,VAR-1-B,,,,,4L,4000,,Liter Baru,,\n")
      allow_any_instance_of(AiAgents::Catalog::ImportGroup).to receive(:save!).and_wrap_original do |save, *args| # rubocop:disable RSpec/AnyInstance
        save.call(*args)
        raise ActiveRecord::StatementInvalid, 'disk full'
      end

      described_class.new(import).perform

      expect(results(import)).to eq('VAR-1' => 'failed', 'VAR-1-B' => 'failed')
      expect(ai_agent.product_options.count).to eq(1)
      expect(parent.reload.name).to eq('Oli')
      expect(parent.variants.count).to eq(1)
    end
  end

  describe 'a group changed after the preview (AC8)' do
    let!(:parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'VAR-1', name: 'Oli', variant_names: %w[1L]) }
    let(:csv) { "#{header}\nvariable,,VAR-1,Oli A,,,,,,,,,\nvariant,VAR-1,VAR-1-B,,,,,4L,4000,,,,\nsimple,,FLT-1,Filter,,,,,5000,,,,\n" }

    it 'is a conflict that keeps the change, while the other groups are saved' do
      import = preview(csv)
      parent.variants.first.update!(price: 99_000)

      described_class.new(import).perform

      expect(results(import)).to eq('VAR-1' => 'conflict', 'VAR-1-B' => 'conflict', 'FLT-1' => 'created')
      expect(import.groups.first['result']['message']).to start_with('The products of this group changed after the preview')
      expect(parent.reload).to have_attributes(name: 'Oli')
      expect(parent.variants.map(&:price)).to eq([99_000])
    end

    it 'is a conflict when an SKU it creates was taken meanwhile' do
      import = preview(csv)
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'FLT-1', name: 'Other')

      described_class.new(import).perform

      expect(results(import)).to include('FLT-1' => 'conflict', 'VAR-1' => 'updated', 'VAR-1-B' => 'created')
      expect(ai_agent.products.find_by!(sku: 'FLT-1').name).to eq('Other')
    end
  end

  it 'goes on with the groups that have no result when run again' do
    import = preview(example)
    import.groups.first['result'] = { 'status' => 'saved' }
    import.save!

    described_class.new(import).perform

    expect(ai_agent.products.pluck(:sku)).not_to include('FLT-001')
    expect(ai_agent.products.count).to eq(4)
  end

  it 'schedules the training of the agent only for what was saved (AC13)' do
    training_key = format(Redis::Alfred::AI_AGENT_TRAINING_SCHEDULED, id: ai_agent.id)
    import = preview("#{header}\nsimple,,FLT-1,Filter,,,,,5000,,,,\n")
    create(:ai_agent_product, ai_agent: ai_agent, sku: 'FLT-1')
    Redis::Alfred.delete(training_key)

    expect { described_class.new(import).perform }.not_to have_enqueued_job(AiAgents::IndexKnowledgeJob)

    import = preview("#{header}\nsimple,,FLT-1,Filter Baru,,,,,,,,,\n")
    expect { described_class.new(import).perform }.to have_enqueued_job(AiAgents::IndexKnowledgeJob).with(ai_agent)
  end
end
