require 'rails_helper'

RSpec.describe AiAgents::Catalog::SpreadsheetReader do
  let(:columns) { AiAgent::ProductImport::COLUMNS }
  let(:header) { columns.join(',') }

  # An upload named name with content.
  def upload(content, name)
    Tempfile.create(['upload', File.extname(name)]) do |tempfile|
      tempfile.binmode
      tempfile.write(content)
      tempfile.close
      Rack::Test::UploadedFile.new(tempfile.path, 'application/octet-stream', true, original_filename: name)
    end
  end

  # An XLSX workbook whose Products sheet has rows, each of values by column, with its options.
  def workbook(rows, sheet: 'Products', **)
    package = Axlsx::Package.new
    package.workbook.add_worksheet(name: sheet) do |worksheet|
      worksheet.add_row(columns.map(&:upcase).reverse)
      rows.each { |values| worksheet.add_row(columns.reverse.map { |column| values[column] }, **) }
    end
    package.to_stream.read
  end

  def refusal(content, name)
    described_class.new(upload(content, name)).rows
  rescue CustomExceptions::AiAgent::ProductImportFile => e
    e.message
  end

  it 'reads the Products sheet of an XLSX file, whatever the order and case of the columns, numbering rows as the sheet does' do
    content = workbook([{ 'product_type' => 'simple', 'sku' => '00123', 'name' => ' Filter Oli ', 'price' => 85_000, 'stock' => 20 }, {},
                        { 'product_type' => 'variant', 'parent_sku' => 'SHELL-1', 'sku' => 'OLI-1', 'variant_name' => '1L', 'price' => 150_000.5,
                          'stock' => 2.0 }],
                       types: columns.reverse.map { |column| :string if %w[parent_sku sku].include?(column) })

    rows = described_class.new(upload(content, 'Products.XLSX')).rows

    expect(rows).to eq([
                         { 'row' => 2, 'errors' => [],
                           'values' => { 'product_type' => 'simple', 'sku' => '00123', 'name' => 'Filter Oli', 'price' => '85000.0',
                                         'stock' => 20 } },
                         { 'row' => 4, 'errors' => [],
                           'values' => { 'product_type' => 'variant', 'parent_sku' => 'SHELL-1', 'sku' => 'OLI-1', 'variant_name' => '1L',
                                         'price' => '150000.5', 'stock' => 2 } }
                       ])
  end

  it 'refuses a formula, a number that is not one, and a cell that is too long, as errors of the row' do
    content = workbook([{ 'product_type' => 'simple', 'sku' => 'F-1', 'name' => '=A1', 'price' => '=1+2', 'stock' => 1.5,
                          'description' => 'x' * 5_001 }], escape_formulas: false, formula_values: [nil] * 13)
    formula_with_value = workbook([{ 'product_type' => 'simple', 'sku' => 'F-2', 'price' => '=1+2' }],
                                  escape_formulas: false, formula_values: columns.reverse.map { |column| column == 'price' ? 3 : nil })

    errors = described_class.new(upload(content, 'p.xlsx')).rows.first['errors']
    expect(errors.pluck('field')).to contain_exactly('stock', 'description')
    expect(described_class.new(upload(formula_with_value, 'p.xlsx')).rows.first['errors'])
      .to eq([{ 'field' => 'price', 'message' => 'Is a formula. Enter the value itself' }])
    expect(errors).to include({ 'field' => 'description', 'message' => 'Is longer than 5,000 characters' })
  end

  it 'reads a UTF-8 CSV file with or without a byte order mark, with quoted cells over several lines' do
    csv = "#{header}\nsimple,,FLT-1,\"Filter, Oli\",\"Baris 1\nBaris 2\",,,,85000.50,,,'=gratis,0\n\n" \
          "simple,,FLT-2,Kampas,,,,,85.000,,,,1.5\n"

    [csv, "\uFEFF#{csv}"].each do |content|
      rows = described_class.new(upload(content, 'products.csv')).rows

      expect(rows.first).to eq('row' => 2, 'errors' => [],
                               'values' => { 'product_type' => 'simple', 'sku' => 'FLT-1', 'name' => 'Filter, Oli',
                                             'description' => "Baris 1\nBaris 2", 'price' => '85000.50', 'bonus' => '=gratis', 'stock' => 0 })
      expect(rows.second['row']).to eq(4)
      expect(rows.second['errors'].pluck('field')).to eq(%w[price stock])
    end
  end

  it 'refuses a value outside the columns as an error of its row' do
    rows = described_class.new(upload("#{header}\nsimple,,FLT-1,Filter,,,,,1,,,,1,extra\n", 'p.csv')).rows

    expect(rows.first['errors']).to eq([{ 'field' => nil, 'message' => 'Has a value outside the template columns' }])
  end

  it 'refuses a file that is too big or has too many rows (AC1)' do
    stub_const("#{described_class}::MAX_FILE_SIZE", 400)
    stub_const("#{described_class}::MAX_ROWS", 2)
    rows = "simple,,A,A,,,,,1,,,,\n"

    expect(refusal("#{header}\n#{'x' * 400}", 'products.csv')).to eq('The file is bigger than 5 MB')
    expect(described_class.new(upload("#{header}\n#{rows * 2}", 'products.csv')).rows.size).to eq(2)
    expect(refusal("#{header}\n#{rows * 3}", 'products.csv')).to start_with('The file has more than 2,000 product rows')
  end

  it 'stops reading at its limit of rows, blank ones included, and at a value right of column Z' do
    stub_const("#{described_class}::MAX_LINES", 4)
    blank_rows = workbook([{ 'product_type' => 'simple', 'sku' => 'A', 'name' => 'A', 'price' => 1 }, {}, {}, {}])
    wide = Axlsx::Package.new.tap do |package|
      package.workbook.add_worksheet(name: 'Products') do |sheet|
        sheet.add_row(columns)
        sheet.add_row(['simple', nil, 'A', 'A'] + ([nil] * 22) + ['x'])
      end
    end

    expect(described_class.new(upload("\n#{header}\nsimple,,A,A,,,,,1,,,,\n\n", 'products.csv')).rows.pluck('row')).to eq([3])
    expect(refusal("#{header}\nsimple,,A,A,,,,,1,,,,\n\n\n\n", 'products.csv'))
      .to eq('The file has more than 10,000 rows, blank ones included. Delete the empty rows below the products')
    expect(refusal(blank_rows, 'products.xlsx')).to start_with('The file has more than 10,000 rows')
    expect(refusal(wide.to_stream.read, 'products.xlsx')).to eq('The Products sheet has values after column Z. Keep only the template columns')
  end

  it 'refuses a file that cannot be imported, with the reason (AC1)' do
    expect(refusal('a,b', 'products.xls')).to eq('Upload an .xlsx or .csv file')
    expect(refusal('', 'products.csv')).to eq('The file is empty')
    expect(refusal("#{header}\n", 'products.csv')).to eq('The file has no product rows. Add the products below the header row')
    expect(refusal('PK not a zip', 'products.xlsx')).to start_with('The XLSX file could not be read')
    expect(refusal(workbook([], sheet: 'Data'), 'products.xlsx')).to start_with('The XLSX file has no sheet named Products')
  end

  it 'refuses a CSV file with a wrong header, encoding, or quoting (AC1)' do
    expect(refusal("#{header},weight,sku\n", 'products.csv'))
      .to eq('The first row must name each template column once. Missing: -. Unknown or repeated: weight, sku')
    expect(refusal("sku,name\n", 'products.csv'))
      .to start_with('The first row must name each template column once. Missing: product_type, parent_sku')
    expect(refusal("#{header}\n\xFF\xFE", 'products.csv')).to eq('The CSV file is not UTF-8 text. Save it as CSV UTF-8')
    expect(refusal("#{header}\nsimple,\"A\n", 'products.csv')).to start_with('The CSV file could not be read')
  end

  it 'refuses an XLSX file that unpacks to more than its limit before reading it (AC1)' do
    stub_const("#{described_class}::MAX_UNPACKED_SIZE", 1.megabyte)
    bomb = Zip::OutputStream.write_buffer do |zip|
      zip.put_next_entry('xl/worksheets/sheet1.xml')
      zip.write('0' * 2.megabytes)
    end.string

    expect(bomb.bytesize).to be < 100.kilobytes
    expect(refusal(bomb, 'products.xlsx')).to eq('The XLSX file unpacks to more than 50 MB')
  end
end
