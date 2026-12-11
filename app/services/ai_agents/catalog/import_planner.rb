# Plans a product import (#240) from the rows of its file (see AiAgents::Catalog::SpreadsheetReader) without changing any
# product or option: what each row would do, and what each product group would do and looked like (see
# AiAgents::Catalog::ImportGroup).
#
# Each row is checked on its own first. It names its product type, an SKU, and, for a variant, the SKU of its variable
# product, both normalized as AiAgent::Product normalizes SKUs; it leaves the columns its product type does not have
# blank; a price type is one of AiAgent::ProductImport::PRICE_TYPE_NAMES regardless of case, and Contact for Price comes
# without a price. Every row of an SKU that is on more than one row is invalid, none of them being picked over the others.
#
# The rows are then grouped once the whole file is read, so that a variable product may come after its variants: a simple
# or variable product with its SKU, a variant with the SKU of its variable product, and a row of an unknown type with the
# variable product it names, else its own SKU. A row with neither is a group of its own.
class AiAgents::Catalog::ImportPlanner
  PRODUCT_TYPES = AiAgent::Product.product_types.keys.freeze
  # The columns that do not apply to each product type.
  NOT_APPLICABLE = {
    'simple' => %w[parent_sku variant_name],
    'variable' => %w[parent_sku variant_name price price_type price_unit bonus stock],
    'variant' => %w[name description brand category]
  }.freeze
  PRICE_TYPES = AiAgent::ProductImport::PRICE_TYPE_NAMES.to_h { |price_type, name| [name.downcase, price_type] }.freeze
  STATUSES = %w[create update unchanged invalid skipped].freeze

  pattr_initialize :ai_agent, :rows

  # The rows, with their status, errors, changes, and group; the groups, each with its key, its rows (by index), its
  # status, the id and fingerprint of its head product, the SKUs and options it creates; and the summary, with the count of
  # rows and groups and the rows of each status.
  def perform
    rows.each { |row| normalize(row) }
    flag_repeated_skus
    groups = rows.each_index.group_by { |index| key_of(rows[index]) || index }.values
    products = AiAgents::Catalog::ImportGroup.products(ai_agent, rows)
    options = AiAgents::Catalog::ImportOptions.new(ai_agent)
    groups = groups.each_with_index.map { |indexes, group| plan(indexes, group, products, options) }
    { rows: rows, groups: groups, summary: summary(groups) }
  end

  private

  def normalize(row)
    values = row['values']
    type = values['product_type'] = values['product_type']&.downcase
    check_type(row, type)
    %w[sku parent_sku].each { |column| values[column] = values[column].upcase if values[column] }
    check_sku(row, 'sku')
    check_sku(row, 'parent_sku') if type == 'variant'
    NOT_APPLICABLE.fetch(type, []).each do |column|
      add_error(row, column, :not_applicable, type: type) if values[column]
    end
    check_price_type(row)
  end

  def check_type(row, type)
    return add_error(row, 'product_type', :required) if type.nil?

    add_error(row, 'product_type', :product_type_invalid) unless PRODUCT_TYPES.include?(type)
  end

  def check_sku(row, column)
    sku = row['values'][column]
    return add_error(row, column, :required) if sku.nil?

    add_error(row, column, :sku_format) unless sku.length <= 64 && sku.match?(AiAgent::Product::SKU_FORMAT)
  end

  def check_price_type(row)
    values = row['values']
    return unless values['price_type']

    price_type = values['price_type'] = PRICE_TYPES[values['price_type'].downcase]
    return add_error(row, 'price_type', :price_type_invalid, names: AiAgent::ProductImport::PRICE_TYPE_NAMES.values.join(', ')) unless price_type

    add_error(row, 'price', :contact_with_price) if price_type == 'contact_for_price' && values['price']
  end

  def flag_repeated_skus
    rows.select { |row| row['values']['sku'] }.group_by { |row| row['values']['sku'] }.each do |sku, same|
      next if same.one?

      same.each { |row| add_error(row, 'sku', :repeated_sku, sku: sku, rows: same.pluck('row').join(', ')) }
    end
  end

  def key_of(row)
    values = row['values']
    case values['product_type']
    when 'variant' then values['parent_sku']
    when *AiAgents::Catalog::ImportGroup::HEAD_TYPES then values['sku']
    else values['parent_sku'] || values['sku']
    end
  end

  def plan(indexes, group, products, options)
    group_rows = rows.values_at(*indexes)
    group_rows.each { |row| row['group'] = group }
    key = key_of(group_rows.first)
    plan = AiAgents::Catalog::ImportGroup.new(ai_agent, key, group_rows, products, options).plan
    head = products[key] if plan.status == 'valid'
    { 'key' => key, 'rows' => indexes, 'status' => plan.status, 'head_id' => head&.id,
      'fingerprint' => AiAgents::Catalog::ImportGroup.fingerprint(head), 'new_skus' => plan.new_skus, 'new_options' => plan.new_options }
  end

  def summary(groups)
    { 'rows' => rows.size, 'groups' => groups.size, 'preview' => STATUSES.index_with(0).merge(rows.pluck('status').tally) }
  end

  def add_error(row, field, key, **details)
    row['errors'] << { 'field' => field, 'message' => I18n.t("ai_agents.product_imports.row_errors.#{key}", **details) }
  end
end
