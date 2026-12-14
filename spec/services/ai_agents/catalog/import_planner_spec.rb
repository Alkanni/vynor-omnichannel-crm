require 'rails_helper'

RSpec.describe AiAgents::Catalog::ImportPlanner do
  let(:ai_agent) { create(:ai_agent) }
  let(:header) { AiAgent::ProductImport::COLUMNS.join(',') }
  # The example of the brief (§6.2).
  let(:example) do
    <<~CSV
      #{header}
      simple,,FLT-001,Filter Oli Toyota,Filter oli kendaraan,Toyota,Spare Part,,85000,Fixed Price,Per Unit,,20
      variable,,SHELL-001,Shell Helix Ultra,Oli mesin full synthetic,Shell,Oli Mesin,,,,,,
      variant,SHELL-001,OLI-001,,,,,5W-30 / 1L,150000,Fixed Price,Per Liter,Gratis pemasangan,20
      variant,SHELL-001,OLI-002,,,,,5W-30 / 4L,550000,Starting From,Per Package,,10
      variant,SHELL-001,OLI-003,,,,,5W-40 / 1L,160000,Fixed Price,Per Liter,,15
      simple,,SVC-001,Perbaikan Mesin,Memerlukan pemeriksaan,,,,,Contact for Price,Per Service,,0
    CSV
  end

  def plan(csv)
    file = Tempfile.create(['products', '.csv']) do |tempfile|
      tempfile.write(csv)
      tempfile.close
      Rack::Test::UploadedFile.new(tempfile.path, 'text/csv')
    end
    described_class.new(ai_agent, AiAgents::Catalog::SpreadsheetReader.new(file).rows).perform
  end

  def row(plan, sku)
    plan[:rows].find { |each| each['values']['sku'] == sku }
  end

  def messages(row)
    row['errors'].pluck('message')
  end

  it 'plans the products of the file by group without saving any product or option (AC5)' do
    create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Toyota')

    plan = plan(example)

    expect(plan[:rows].pluck('row', 'status')).to eq([[2, 'create'], [3, 'create'], [4, 'create'], [5, 'create'], [6, 'create'], [7, 'create']])
    expect(plan[:groups].pluck('key', 'status', 'rows')).to eq([['FLT-001', 'valid', [0]], ['SHELL-001', 'valid', [1, 2, 3, 4]],
                                                                ['SVC-001', 'valid', [5]]])
    expect(plan[:groups].first['new_options']).to eq([{ 'kind' => 'category', 'name' => 'Spare Part' },
                                                      { 'kind' => 'price_unit', 'name' => 'Per Unit' }])
    expect(plan[:groups].second['new_skus']).to eq(%w[SHELL-001 OLI-001 OLI-002 OLI-003])
    expect(plan[:summary]).to eq('rows' => 6, 'groups' => 3,
                                 'preview' => { 'create' => 6, 'update' => 0, 'unchanged' => 0, 'invalid' => 0, 'skipped' => 0 })
    expect(row(plan, 'OLI-002')['changes']).to include({ 'field' => 'price', 'from' => nil, 'to' => 550_000.0 },
                                                       { 'field' => 'price_type', 'from' => nil, 'to' => 'starting_from' },
                                                       { 'field' => 'price_unit', 'from' => nil, 'to' => 'Per Package' })
    expect([AiAgent::Product.count, AiAgent::ProductOption.count]).to eq([0, 1])
  end

  it 'recognizes a variable product listed after its variants' do
    plan = plan(<<~CSV)
      #{header}
      variant,shell-001,OLI-001,,,,,1L,150000,,,,
      variable,,SHELL-001,Shell,,,,,,,,,
    CSV

    expect(plan[:rows].pluck('status')).to eq(%w[create create])
    expect(plan[:groups].pluck('key', 'rows')).to eq([['SHELL-001', [0, 1]]])
  end

  describe 'an update' do
    let(:brand) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Toyota') }
    let!(:product) do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'FLT-001', name: 'Filter', description: 'Oli', brand: brand, price: 85_000, stock: 20)
    end

    it 'changes only the filled cells, a 0 included, and keeps the others (AC4)' do
      plan = plan("#{header}\nsimple,,flt-001,,,,,,0,,,,0\n")

      expect(plan[:rows].first).to include('status' => 'update', 'product_id' => product.id, 'errors' => [],
                                           'changes' => [{ 'field' => 'price', 'from' => 85_000.0, 'to' => 0.0 },
                                                         { 'field' => 'stock', 'from' => 20, 'to' => 0 }])
      expect(plan[:groups].first).to include('status' => 'valid', 'head_id' => product.id,
                                             'fingerprint' => AiAgents::Catalog::ImportGroup.fingerprint(product.reload))
      expect(product.reload).to have_attributes(price: 85_000, stock: 20)
    end

    it 'clears the price with Contact for Price' do
      plan = plan("#{header}\nsimple,,FLT-001,,,,,,,contact for price,,,\n")

      expect(plan[:rows].first['changes']).to contain_exactly({ 'field' => 'price', 'from' => 85_000.0, 'to' => nil },
                                                              { 'field' => 'price_type', 'from' => nil, 'to' => 'contact_for_price' })
    end

    it 'finds nothing to change in the same values, an option named in another case included' do
      plan = plan("#{header}\nsimple,,FLT-001,Filter,Oli,toyota,,,85000.00,,,,20\n")

      expect(plan[:rows].first).to include('status' => 'unchanged', 'changes' => [])
      expect(plan[:groups].first).to include('status' => 'unchanged', 'new_options' => [])
    end
  end

  it 'refuses a new product without its required fields, and a value its product type does not have' do
    plan = plan(<<~CSV)
      #{header}
      simple,,NEW-1,,,,,,,,,,
      simple,,NEW-2,Kampas,,,,,90000,Fixed Price,,,-1
      variable,,NEW-3,Oli,,,,,1000,,,,
      variant,NEW-3,NEW-4,Oli,,,,1L,1000,Contact for Price,,,
      simple,,NEW-5,Busi,,,,,1000,Gratis,,,
      ,,NEW-6,Busi,,,,,1000,,,,
      simple,,bad sku,Busi,,,,,1000,,,,
    CSV

    expect(plan[:rows].pluck('status')).to all(eq('invalid'))
    expect(plan[:rows].to_h { |each| [each['values']['sku'], each['errors'].pluck('field')] })
      .to eq('NEW-1' => %w[name price], 'NEW-2' => ['stock'], 'NEW-3' => ['price'], 'NEW-4' => %w[name price], 'NEW-5' => ['price_type'],
             'NEW-6' => ['product_type'], 'BAD SKU' => ['sku'])
    expect(messages(row(plan, 'NEW-1'))).to eq(["Can't be blank", "Can't be blank"])
    expect(messages(row(plan, 'NEW-2'))).to eq(['Use a whole number without separators, such as 20'])
    expect(messages(row(plan, 'NEW-3'))).to eq(['Does not apply to a variable product. Leave it blank'])
    expect(messages(row(plan, 'NEW-6'))).to eq(['Is required'])
  end

  describe 'the identity of a row (AC9)' do
    let!(:simple) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'SMP-1') }
    let!(:parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'VAR-1', variant_names: %w[1L 4L]) }
    let!(:other_parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'VAR-2', variant_names: %w[1L]) }

    it 'refuses every row of an SKU repeated after normalization, without picking one' do
      plan = plan("#{header}\nsimple,,dup-1,A,,,,,1,,,,\nsimple,,DUP-1 ,B,,,,,1,,,,\n")

      expect(plan[:rows].pluck('status')).to eq(%w[invalid invalid])
      expect(plan[:rows].map { |each| messages(each) }).to all(eq(['SKU DUP-1 is on more than one row (rows 2, 3)']))
    end

    it 'refuses to change the type of a product or to move a variant' do
      variant_sku = other_parent.variants.first.sku
      plan = plan(<<~CSV)
        #{header}
        variable,,SMP-1,A,,,,,,,,,
        variant,VAR-1,#{variant_sku},,,,,9L,1,,,,
        simple,,#{parent.variants.first.sku},A,,,,,1,,,,
      CSV

      expect(messages(row(plan, 'SMP-1'))).to eq(['SKU SMP-1 is a simple product. An import cannot change the product type'])
      expect(messages(row(plan, variant_sku))).to eq(['This variant belongs to the variable product VAR-2. An import cannot move variants'])
      own_variant = parent.variants.first.sku
      expect(messages(row(plan, own_variant))).to eq(["SKU #{own_variant} is a variant product. An import cannot change the product type"])
    end

    it 'refuses an archived product and the variants of an archived variable product' do
      AiAgents::Catalog::Lifecycle.new(simple).archive!
      AiAgents::Catalog::Lifecycle.new(parent).archive!
      plan = plan(<<~CSV)
        #{header}
        simple,,SMP-1,A,,,,,1,,,,
        variant,VAR-1,NEW-1,,,,,9L,1,,,,
      CSV

      expect(messages(row(plan, 'SMP-1'))).to eq(['This product is archived. Restore it in Products first'])
      expect(messages(row(plan, 'NEW-1'))).to eq(['The variable product VAR-1 is archived. Restore it in Products first'])
    end

    it 'refuses a variant of a missing or simple product, and a new variable product without a variant' do
      plan = plan(<<~CSV)
        #{header}
        variant,NONE-1,NEW-1,,,,,1L,1,,,,
        variant,SMP-1,NEW-2,,,,,1L,1,,,,
        variable,,NEW-3,Oli,,,,,,,,,
      CSV

      expect(messages(row(plan, 'NEW-1'))).to eq(['No variable product has the SKU NONE-1, in the file or in this AI agent'])
      expect(messages(row(plan, 'NEW-2'))).to eq(['SKU SMP-1 is not a variable product'])
      expect(messages(row(plan, 'NEW-3'))).to eq(['A new variable product needs at least one variant row'])
    end

    it 'refuses variant names that clash in the end, with a variant of the file or one outside it' do
      first, second = parent.variants.map(&:sku)
      plan = plan(<<~CSV)
        #{header}
        variant,VAR-1,NEW-1,,,,,4l,1,,,,
        variant,VAR-1,NEW-2,,,,,9L,1,,,,
        variant,VAR-1,#{first},,,,,9l,,,,,
        variant,VAR-1,#{second},,,,,,,,,,
      CSV

      expect(row(plan, 'NEW-1')['errors'].pluck('field', 'message')).to eq([['variant_name', 'Has already been taken']])
      expect(messages(row(plan, 'NEW-2'))).to eq(['Another variant of this product gets the same name (rows 3, 4)'])
      expect(messages(row(plan, first))).to eq(['Another variant of this product gets the same name (rows 3, 4)'])
      expect(row(plan, second)['status']).to eq('skipped')
    end
  end

  it 'skips the valid rows of an invalid group, other groups going on (AC7)' do
    parent = create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'VAR-1', variant_names: %w[1L])
    plan = plan(<<~CSV)
      #{header}
      variant,VAR-1,NEW-1,,,,,2L,1000,,,,
      variant,VAR-1,NEW-2,,,,,3L,,,,,
      simple,,NEW-3,Busi,,,,,1000,,,,
    CSV

    expect(plan[:rows].pluck('status')).to eq(%w[skipped invalid create])
    expect(plan[:groups].pluck('status')).to eq(%w[invalid valid])
    expect(plan[:groups].first).to include('head_id' => nil, 'fingerprint' => nil)
    expect(plan[:summary]['preview']).to eq('create' => 1, 'update' => 0, 'unchanged' => 0, 'invalid' => 1, 'skipped' => 1)
    expect(parent.reload.variants.count).to eq(1)
  end
end
