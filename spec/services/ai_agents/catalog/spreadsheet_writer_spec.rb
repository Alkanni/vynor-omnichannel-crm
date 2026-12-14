require 'rails_helper'

RSpec.describe AiAgents::Catalog::SpreadsheetWriter do
  let(:columns) { %w[product_type parent_sku sku name description brand category variant_name price price_type price_unit bonus stock] }
  let(:ai_agent) { create(:ai_agent) }
  let(:brand) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Toyota') }
  let(:category) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Spare Part') }
  let(:unit) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Per Liter') }
  let(:selection) { AiAgents::Catalog::ExportSelection.new(ai_agent) }
  let(:families) { selection.families(selection.active_heads) }

  before do
    create(:ai_agent_product, ai_agent: ai_agent, sku: '000123', name: 'Filter Oli', description: '-diskon 10% untuk member', brand: brand,
                              category: category, price: 85_000, price_type: 'fixed', price_unit: unit, bonus: '=1+1 gratis', stock: 0)
    build(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'SHELL-001', name: 'Shell Helix', description: '@member', brand: brand,
                                      variant_names: %w[1L 4L]).tap do |product|
      product.variants.first.assign_attributes(sku: 'OLI-1L', price: 150_000.5, price_type: 'starting_from', price_unit: unit, bonus: '+ helm',
                                               stock: nil)
      product.variants.second.assign_attributes(sku: 'OLI-4L', price: nil, price_type: 'contact_for_price', stock: 4)
      product.save!
    end
  end

  # An upload of content named name.
  def upload(content, name)
    Tempfile.create(['export', File.extname(name)]) do |tempfile|
      tempfile.binmode
      tempfile.write(content)
      tempfile.close
      Rack::Test::UploadedFile.new(tempfile.path, 'application/octet-stream', true, original_filename: name)
    end
  end

  it 'writes an XLSX template with the columns in order, text SKU columns, and the instructions (AC2)' do
    path = Rails.root.join('tmp/product-template-spec.xlsx')
    File.binwrite(path, described_class.template('xlsx'))
    workbook = Roo::Excelx.new(path.to_s)

    expect(workbook.sheets).to eq(%w[Products Instructions])
    expect(workbook.sheet('Products').row(1)).to eq(columns)
    expect(workbook.sheet('Products').last_row).to eq(1)
    expect(workbook.sheet('Instructions').column(1)).to include(
      'price_type: Fixed Price, Starting From, Negotiable, Contact for Price. Blank is Fixed Price for a new product. ' \
      'Contact for Price clears the price, so leave price blank with it.'
    )
    sheet = Zip::File.open(path) { |zip| zip.read('xl/worksheets/sheet1.xml') }
    text_style = Zip::File.open(path) { |zip| zip.read('xl/styles.xml') }.scan(/<xf [^>]*>/).index { |xf| xf.include?('numFmtId="49"') } - 1
    expect(sheet.scan(/<col [^>]*>/).map { |col| col[/style="(\d+)"/, 1]&.to_i }).to eq([nil, text_style, text_style] + ([nil] * 10))
  ensure
    FileUtils.rm_f(path)
  end

  it 'writes a CSV template with the header only (AC2)' do
    expect(described_class.template('csv')).to eq("#{columns.join(',')}\n")
  end

  it 'exports the products as a CSV file with the columns of their types and the values a spreadsheet could take for a formula escaped (AC3)' do
    expect(CSV.parse(described_class.products('csv', families))).to eq(
      [
        columns,
        ['variable', nil, 'SHELL-001', 'Shell Helix', "'@member", 'Toyota', nil, nil, nil, nil, nil, nil, nil],
        ['variant', 'SHELL-001', 'OLI-1L', nil, nil, nil, nil, '1L', '150000.5', 'Starting From', 'Per Liter', "'+ helm", nil],
        ['variant', 'SHELL-001', 'OLI-4L', nil, nil, nil, nil, '4L', nil, 'Contact for Price', nil, nil, '4'],
        ['simple', nil, '000123', 'Filter Oli', "'-diskon 10% untuk member", 'Toyota', 'Spare Part', nil, '85000', 'Fixed Price', 'Per Liter',
         "'=1+1 gratis", '0']
      ]
    )
  end

  it 'exports the products as an XLSX file of string cells, none of them a formula, with text SKU columns (AC3)' do
    path = Rails.root.join('tmp/product-export-spec.xlsx')
    File.binwrite(path, described_class.products('xlsx', families))
    sheet = Roo::Excelx.new(path.to_s).sheet('Products')

    expect(sheet.row(1)).to eq(columns)
    expect(sheet.row(5)).to eq(['simple', nil, '000123', 'Filter Oli', '-diskon 10% untuk member', 'Toyota', 'Spare Part', nil, '85000',
                                'Fixed Price', 'Per Liter', '=1+1 gratis', '0'])
    xml = Zip::File.open(path) { |zip| zip.read('xl/worksheets/sheet1.xml') }
    expect(xml).not_to include('<f>')
    expect(xml.scan(/<c [^>]*>/).filter_map { |cell| cell[/ t="(\w+)"/, 1] }.uniq).to eq(['inlineStr'])
    expect(xml.scan(/<col [^>]*>/).map { |col| col[/style="(\d+)"/, 1].present? }).to eq([false, true, true] + ([false] * 10))
  ensure
    FileUtils.rm_f(path)
  end

  it 'exports a file that imports back unchanged, in both formats (AC2)' do
    %w[xlsx csv].each do |format|
      rows = AiAgents::Catalog::SpreadsheetReader.new(upload(described_class.products(format, families), "products.#{format}")).rows
      plan = AiAgents::Catalog::ImportPlanner.new(ai_agent, rows).perform

      expect(plan[:rows].pluck('status')).to all(eq('unchanged')), format
      expect(plan[:summary]).to include('rows' => 4, 'groups' => 2)
      expect(rows.map { |row| row['values']['sku'] }).to eq(%w[SHELL-001 OLI-1L OLI-4L 000123])
      expect(rows.last['values']).to include('description' => '-diskon 10% untuk member', 'bonus' => '=1+1 gratis')
    end
  end
end
