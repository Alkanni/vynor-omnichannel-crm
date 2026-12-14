# Writes the product spreadsheets of a format, xlsx or csv, in the columns of AiAgent::ProductImport::COLUMNS: the import
# template (#240) and the export of products (#241), which AiAgents::Catalog::SpreadsheetReader reads back unchanged.
#
# An XLSX workbook has the Products sheet, whose SKU columns are text so that a spreadsheet keeps an SKU like 00123 as it
# is; the template adds the Instructions sheet, which the reader does not read. Every exported cell is a string that is
# never taken for a formula. A CSV file is written with CSVSafe, whose apostrophe before a value starting with = + - @ % or
# | the reader takes off again.
class AiAgents::Catalog::SpreadsheetWriter
  TEXT_COLUMNS = %w[parent_sku sku].freeze
  # The built-in Text number format of a spreadsheet (@).
  TEXT_FORMAT = 49
  INSTRUCTIONS_SHEET = 'Instructions'.freeze
  # The columns written as the product has them.
  TEXT_FIELDS = %w[product_type sku name description variant_name bonus stock].freeze

  def self.template(format)
    return CSV.generate_line(AiAgent::ProductImport::COLUMNS) if format == 'csv'

    workbook([]) do |workbook|
      workbook.add_worksheet(name: INSTRUCTIONS_SHEET) do |sheet|
        instructions = I18n.t('ai_agents.product_imports.template.instructions',
                              price_types: AiAgent::ProductImport::PRICE_TYPE_NAMES.values.join(', '))
        instructions.each { |line| sheet.add_row([line], types: :string) }
      end
    end
  end

  # families: each [head, variants], a simple or variable product and the variants of it to write after it (see
  # AiAgents::Catalog::ExportSelection).
  def self.products(format, families)
    rows = families.flat_map { |head, variants| [row(head), *variants.map { |variant| row(variant, head) }] }
    return CSVSafe.generate { |csv| [AiAgent::ProductImport::COLUMNS, *rows].each { |row| csv << row } } if format == 'csv'

    workbook(rows)
  end

  # The values of the product by column, leaving blank those its product type does not have.
  def self.row(product, parent = nil)
    values = product.attributes.slice(*TEXT_FIELDS).transform_values { |value| value&.to_s }
    AiAgent::ProductOption::KINDS.each { |kind| values[kind] = product.public_send(kind)&.name }
    values.merge!('parent_sku' => parent&.sku, 'price' => price(product.price),
                  'price_type' => AiAgent::ProductImport::PRICE_TYPE_NAMES[product.price_type])
    values.except!(*AiAgents::Catalog::ImportPlanner::NOT_APPLICABLE[product.product_type])
    AiAgent::ProductImport::COLUMNS.map { |column| values[column] }
  end

  # 85000 rather than 85000.0, as the reader takes at most two decimals.
  def self.price(price)
    return unless price

    price.frac.zero? ? price.to_i.to_s : price.to_s('F')
  end

  def self.workbook(rows)
    package = Axlsx::Package.new
    workbook = package.workbook
    text = workbook.styles.add_style(num_fmt: TEXT_FORMAT)
    workbook.add_worksheet(name: AiAgents::Catalog::SpreadsheetReader::SHEET) do |sheet|
      [AiAgent::ProductImport::COLUMNS, *rows].each { |row| sheet.add_row(row, types: :string, escape_formulas: true) }
      TEXT_COLUMNS.each { |column| sheet.column_info[AiAgent::ProductImport::COLUMNS.index(column)].style = text }
    end
    yield workbook if block_given?
    package.to_stream.read
  end
  private_class_method :row, :price, :workbook
end
