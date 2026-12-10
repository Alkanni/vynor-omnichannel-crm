# Reads the rows of a product import file (#240): an .xlsx workbook, of which only the Products sheet, or a comma-separated
# .csv file in UTF-8, with or without a byte order mark. The first row names the columns of the template
# (AiAgent::ProductImport::COLUMNS) in any order and case; a missing, unknown, or repeated column refuses the file. Every
# other row that is not blank is a row of the import, numbered as the spreadsheet numbers it (the header is row 1).
#
# A row has its values by column: text without surrounding spaces, the price as a decimal string, and the stock as an
# integer; a blank cell has none. Numbers are cells of type number in an XLSX file; a number written as text has only
# digits, with at most two decimals after a dot, so that 85.000 or 85,000 is refused rather than read as 85 or 85000. A
# formula, a cell longer than MAX_CELL_LENGTH, a value outside the columns, or a number that is not one is an error of its
# row instead. CSVSafe puts an apostrophe before a value that starts with = + - @ % or |, which is taken off again so that
# a file exported that way imports unchanged.
#
# A file that is not one of those, cannot be read, is too big, has too many rows, or has no product row is refused with
# CustomExceptions::AiAgent::ProductImportFile. Both formats are read a row at a time, and the reading stops at
# MAX_LINES rows, blank ones included, and at an XLSX value right of MAX_COLUMNS, so that a small file cannot make the
# preview read millions of empty rows or cells.
class AiAgents::Catalog::SpreadsheetReader
  MAX_FILE_SIZE = 5.megabytes
  MAX_ROWS = 2_000
  # What an XLSX file may unpack to, by the sizes its zip directory lists, so that a small file unpacking to a huge one is
  # refused before it is read (rubyzip then refuses an entry bigger than it is listed).
  MAX_UNPACKED_SIZE = 50.megabytes
  MAX_CELL_LENGTH = 5_000
  # The rows of the file read at most, blank ones included.
  MAX_LINES = 10_000
  # The columns of an XLSX row read (A to Z); a value further right refuses the file.
  MAX_COLUMNS = 26
  SHEET = 'Products'.freeze
  NUMBER_FORMATS = { 'price' => /\A\d+(\.\d{1,2})?\z/, 'stock' => /\A\d+\z/ }.freeze
  # The apostrophe CSVSafe puts before a value that a spreadsheet could take for a formula.
  ESCAPED_FORMULA = /\A'(?=[=+\-@%|])/
  BYTE_ORDER_MARK = "\uFEFF".freeze

  attr_reader :format

  # file: an uploaded file, whose extension names its format.
  def initialize(file)
    @file = file
    @format = File.extname(file.original_filename.to_s).delete_prefix('.').downcase
  end

  # The rows of the file, each { 'row' => number, 'values' => { column => value }, 'errors' => [{ 'field', 'message' }] }.
  def rows
    check_file
    columns = nil
    rows = []
    each_line do |number, cells|
      next columns = columns_of(cells) unless columns

      row = row(number, columns, cells) or next
      refuse(:too_many_rows) if rows.size == MAX_ROWS
      rows << row
    end
    refuse(:no_rows) if rows.empty?
    rows
  end

  private

  def check_file
    refuse(:format) unless AiAgent::ProductImport::FILE_FORMATS.include?(format)
    refuse(:empty) unless @file.size.positive?
    refuse(:too_big) if @file.size > MAX_FILE_SIZE
  end

  # Each row that is not blank, after counting it against MAX_LINES like the blank ones.
  def each_line
    lines = 0
    read = lambda do |number, cells|
      refuse(:too_many_lines) if (lines += 1) > MAX_LINES
      yield number, cells unless cells.all?(&:blank?)
    end
    format == 'xlsx' ? each_xlsx_line(&read) : each_csv_line(&read)
  end

  # Cells are nil when blank, :formula for a formula, a number for a cell of type number, and text otherwise. Roo reads a
  # formula without the value a spreadsheet saves with it as blank.
  def each_xlsx_line
    unpacked_size = Zip::File.open(@file.path) { |zip| zip.entries.sum(&:size) }
    refuse(:too_big_unpacked) if unpacked_size > MAX_UNPACKED_SIZE

    workbook = Roo::Excelx.new(@file.path, file_warning: :ignore)
    refuse(:no_sheet) unless workbook.sheets.include?(SHEET)
    workbook.each_row_streaming(sheet: SHEET) { |cells| yield cells.first&.coordinate&.row, xlsx_line(cells) }
  # Roo raises ArgumentError for a zip without a workbook in it.
  rescue Zip::Error, ArgumentError
    refuse(:unreadable)
  end

  # The values of the row by column, up to the last one with a value; the cells roo lists are only those the sheet has.
  def xlsx_line(cells)
    cells.each_with_object([]) do |cell, line|
      value = xlsx_cell(cell)
      next if value.nil?

      refuse(:too_wide) if cell.coordinate.column > MAX_COLUMNS
      line[cell.coordinate.column - 1] = value
    end
  end

  def xlsx_cell(cell)
    return if cell.blank?
    return :formula if cell.formula?

    cell.value.is_a?(Numeric) ? cell.value : cell.value.to_s
  end

  def each_csv_line(&)
    text = File.binread(@file.path).force_encoding(Encoding::UTF_8)
    refuse(:encoding) unless text.valid_encoding?

    CSV.new(text.delete_prefix(BYTE_ORDER_MARK)).each.with_index(1) { |cells, number| yield number, cells }
  rescue CSV::MalformedCSVError => e
    refuse(:malformed_csv, detail: e.message)
  end

  # The column of each cell of the header, which names every column of the template once; blank cells after the last
  # column do not count.
  def columns_of(cells)
    names = cells.map { |cell| cell.to_s.strip.downcase }
    names.pop while names.last == ''
    missing = AiAgent::ProductImport::COLUMNS - names
    unexpected = (names - AiAgent::ProductImport::COLUMNS) + names.tally.select { |_, count| count > 1 }.keys
    return names if missing.empty? && unexpected.empty?

    refuse(:header, missing: list(missing), unexpected: list(unexpected.uniq))
  end

  def list(names)
    names.empty? ? '-' : names.join(', ')
  end

  # Nil for a blank row.
  def row(number, columns, cells)
    values = {}
    errors = []
    cells.each_with_index do |cell, index|
      next if cell.blank?

      column = columns[index]
      value, problem = value(column, cell)
      problem ? errors << { 'field' => column, 'message' => I18n.t("ai_agents.product_imports.row_errors.#{problem}") } : values[column] = value
    end
    { 'row' => number, 'values' => values, 'errors' => errors.uniq } if values.any? || errors.any?
  end

  # The value of the cell in the column, or the problem with it.
  def value(column, cell)
    return [nil, :outside_columns] unless column
    return [nil, :formula] if cell == :formula
    return number(column, cell) if NUMBER_FORMATS.key?(column)
    return text(cell) unless cell.is_a?(Numeric)

    [cell.to_i == cell ? cell.to_i.to_s : cell.to_s]
  end

  def text(cell)
    text = cell.strip.sub(ESCAPED_FORMULA, '')
    text.length > MAX_CELL_LENGTH ? [nil, :too_long] : [text]
  end

  def number(column, cell)
    if cell.is_a?(Numeric)
      decimal = BigDecimal(cell.to_s)
      return [nil, :"#{column}_format"] unless (decimal * (column == 'price' ? 100 : 1)).frac.zero?

      return [column == 'price' ? decimal.to_s('F') : decimal.to_i]
    end

    text = cell.strip
    return [nil, :"#{column}_format"] unless text.match?(NUMBER_FORMATS[column])

    [column == 'price' ? text : text.to_i]
  end

  def refuse(reason, **details)
    raise CustomExceptions::AiAgent::ProductImportFile, { reason: reason, **details }
  end
end
