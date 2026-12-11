require 'rails_helper'

RSpec.describe AiAgents::Catalog::SpreadsheetWriter do
  let(:columns) { %w[product_type parent_sku sku name description brand category variant_name price price_type price_unit bonus stock] }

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
end
