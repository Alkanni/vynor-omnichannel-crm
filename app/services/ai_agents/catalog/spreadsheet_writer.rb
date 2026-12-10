# Writes the product import template (#240) as format: an XLSX workbook with the Products sheet, whose header names the
# columns of AiAgent::ProductImport::COLUMNS and whose SKU columns are text, so that a spreadsheet keeps an SKU like 00123
# as it is, and the Instructions sheet, which AiAgents::Catalog::SpreadsheetReader does not read; or a CSV file with the
# header alone.
class AiAgents::Catalog::SpreadsheetWriter
  TEXT_COLUMNS = %w[parent_sku sku].freeze
  # The built-in Text number format of a spreadsheet (@).
  TEXT_FORMAT = 49
  INSTRUCTIONS_SHEET = 'Instructions'.freeze

  def self.template(format)
    return CSV.generate_line(AiAgent::ProductImport::COLUMNS) if format == 'csv'

    package = Axlsx::Package.new
    workbook = package.workbook
    text = workbook.styles.add_style(num_fmt: TEXT_FORMAT)
    workbook.add_worksheet(name: AiAgents::Catalog::SpreadsheetReader::SHEET) do |sheet|
      sheet.add_row(AiAgent::ProductImport::COLUMNS, types: :string)
      TEXT_COLUMNS.each { |column| sheet.column_info[AiAgent::ProductImport::COLUMNS.index(column)].style = text }
    end
    workbook.add_worksheet(name: INSTRUCTIONS_SHEET) do |sheet|
      instructions = I18n.t('ai_agents.product_imports.template.instructions',
                            price_types: AiAgent::ProductImport::PRICE_TYPE_NAMES.values.join(', '))
      instructions.each { |line| sheet.add_row([line], types: :string) }
    end
    package.to_stream.read
  end
end
