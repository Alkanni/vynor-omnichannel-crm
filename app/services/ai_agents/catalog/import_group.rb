# One product group of a product import (#240): a simple product, or a variable product with the variants the file lists
# for it, keyed by the SKU of that simple or variable product (see AiAgents::Catalog::ImportPlanner). #plan merges each row
# of the group into the product of its SKU in memory, a blank cell keeping the current value, and validates the result as
# the product forms do (see AiAgent::Product), so the import and the forms keep the same rules. Each row then has its
# status (create, update, unchanged, invalid, or skipped when another row of the group is invalid), its errors, and its
# changes; the group is invalid when a row is, unchanged when every row is, and valid otherwise. Nothing is saved until
# #save!, which the import does only for a valid group (see AiAgents::Catalog::ImportExecutor).
#
# Beyond the rules of a product, an import cannot change the type of a product, move a variant to another variable
# product, change an archived product, or add a variant to an archived variable product; a variant names a variable
# product of the file or of the agent; a new variable product comes with at least one variant row; and two variant rows of
# a variable product cannot end with the same name, which the check of the product sees only among saved names.
class AiAgents::Catalog::ImportGroup
  # What a row changes of its product, besides its brand, category, and price unit.
  FIELDS = %w[name variant_name description price price_type stock bonus].freeze
  # The column of each attribute an error of a product can be on, other than a column itself.
  ERROR_COLUMNS = { 'brand_id' => 'brand', 'category_id' => 'category', 'price_unit_id' => 'price_unit', 'parent' => 'parent_sku' }.freeze
  HEAD_TYPES = %w[simple variable].freeze
  SAVED_STATUSES = %w[create update].freeze

  attr_reader :status

  # What validating a product reads, loaded at once for all of them.
  PRELOADS = %i[account ai_agent brand category price_unit].freeze

  # The products of the agent that rows name by SKU or by the SKU of their variable product, by SKU, each with its variants
  # and its variable product.
  def self.products(ai_agent, rows)
    skus = rows.flat_map { |row| row['values'].values_at('sku', 'parent_sku') }.compact.uniq
    ai_agent.products.where(sku: skus).includes(*PRELOADS, :parent, variants: PRELOADS).index_by(&:sku)
  end

  # What the head product (the simple or variable product of a group) and all its variants, archived ones included, looked
  # like: a variant added, moved away, changed, archived, or restored changes it. Nil when there is none.
  def self.fingerprint(head)
    return unless head

    family = [head, *head.variants.select(&:persisted?)]
    Digest::SHA256.hexdigest(family.map { |product| [product.id, product.updated_at.to_r, product.archived_at&.to_r, product.parent_id] }.to_s)
  end

  # key: the SKU of the head product of the group. rows: the rows of the group as the planner normalized them, whose
  # status, errors, and changes this sets. products: the products of the agent the rows name, by SKU (see .products).
  # options: see AiAgents::Catalog::ImportOptions.
  def initialize(ai_agent, key, rows, products, options)
    @ai_agent = ai_agent
    @key = key
    @rows = rows
    @products = products
    @options = options
    @records = {}.compare_by_identity
  end

  def plan
    @head = @products[@key]
    plan_records
    validate_records
    @records.each { |row, record| describe(row, record) }
    settle
    self
  end

  # The SKUs of the products the group creates.
  def new_skus
    @records.values.select(&:new_record?).map(&:sku)
  end

  # The options the group creates, each { 'kind', 'name' }.
  def new_options
    new_option_records.map { |option| { 'kind' => option.kind, 'name' => option.name } }
  end

  # Saves the options the group creates, then the products its rows create or update, recording comment in their history.
  # The options are saved first so that one taken meanwhile fails the save instead of leaving its products without it. The
  # variants of a new variable product are created with it.
  def save!(comment)
    records = new_option_records + @records.select { |row, _| SAVED_STATUSES.include?(row['status']) }.values
    # Every comment is set before the first save, which creates the variants of a new variable product too.
    records.each { |record| record.audit_comment = comment }
    records.each { |record| record.save! unless record.previously_new_record? } # rubocop:disable Style/CombinableLoops
  end

  private

  def type(row)
    row['values']['product_type']
  end

  def sku(row)
    row['values']['sku']
  end

  def variant_rows
    @rows.select { |row| type(row) == 'variant' }
  end

  # The product of each row, with the row merged into it. The variants of a head row that cannot be used are not planned.
  def plan_records
    head_row = @rows.find { |row| HEAD_TYPES.include?(type(row)) }
    plan_head(head_row) if head_row
    return if head_row && head_row['errors'].any?

    variant_rows.each { |row| plan_variant(row) if row['errors'].empty? }
  end

  def plan_head(row)
    return if row['errors'].any?
    return add_error(row, 'product_type', :type_mismatch, sku: @key, type: @head.product_type) if @head && @head.product_type != type(row)
    return add_error(row, nil, :archived) if @head&.archived_at?

    @head ||= new_head(row)
    merge(row, @head)
  end

  def new_head(row)
    head = @ai_agent.products.new(account: @ai_agent.account, sku: @key, product_type: type(row))
    add_error(row, nil, :no_variants) if head.variable? && variant_rows.empty?
    head
  end

  def plan_variant(row)
    problem = parent_problem
    return add_error(row, 'parent_sku', problem, parent: @key) if problem

    existing = @products[sku(row)]
    return merge(row, @head.build_variant(account: @ai_agent.account, sku: sku(row))) unless existing
    return add_error(row, 'product_type', :type_mismatch, sku: sku(row), type: existing.product_type) unless existing.variant?
    return add_error(row, 'parent_sku', :other_parent, parent: existing.parent.sku) unless existing.parent_id == @head.id

    variant = @head.variants.find { |each| each.id == existing.id }
    variant.archived_at? ? add_error(row, nil, :archived) : merge(row, variant)
  end

  def parent_problem
    return :parent_not_found unless @head
    return :parent_not_variable unless @head.variable?

    :parent_archived if @head.archived_at?
  end

  def merge(row, record)
    values = row['values']
    record.assign_attributes(values.slice(*FIELDS))
    AiAgent::ProductOption::KINDS.each { |kind| record.public_send("#{kind}=", @options[kind, values[kind]]) if values[kind] }
    @records[row] = record
  end

  def validate_records
    @records.each do |row, record|
      validate(row, record)
      validate_options(row, record)
    end
    check_variant_names if @head&.persisted?
  end

  # The first error of each attribute of the product, but those of the variants of a variable product, which are their
  # rows' own.
  def validate(row, record)
    record.valid?
    record.errors.group_by(&:attribute).each do |attribute, errors|
      add_message(row, column_of(attribute.to_s), errors.first.message.upcase_first) unless attribute.to_s.start_with?('variants')
    end
  end

  def validate_options(row, record)
    AiAgent::ProductOption::KINDS.each do |kind|
      option = record.public_send(kind)
      next unless option&.new_record? && !option.valid?

      option.errors.each { |error| add_message(row, kind, error.message.upcase_first) }
    end
  end

  def column_of(attribute)
    column = ERROR_COLUMNS.fetch(attribute, attribute)
    column if AiAgent::ProductImport::COLUMNS.include?(column)
  end

  # The variant rows of the file that end with the same name, but those whose name the product refused already.
  def check_variant_names
    named = @records.keys.select { |row| type(row) == 'variant' }.reject { |row| row['errors'].pluck('field').include?('variant_name') }
    named.group_by { |row| @records[row].variant_name.to_s.downcase }.each_value do |same|
      same.each { |row| add_error(row, 'variant_name', :duplicate_variant_name, rows: same.pluck('row').join(', ')) } if same.many?
    end
  end

  def describe(row, record)
    changes = record.changes_to_save.slice(*FIELDS).map do |field, (from, to)|
      { 'field' => field, 'from' => display(from), 'to' => display(to) }
    end
    changes += option_changes(record)
    row['product_id'] = record.id
    row['changes'] = changes
    row['status'] = if record.new_record?
                      'create'
                    else
                      changes.any? ? 'update' : 'unchanged'
                    end
  end

  def option_changes(record)
    AiAgent::ProductOption::KINDS.filter_map do |kind|
      option = record.public_send(kind)
      saved_id = record.attribute_in_database("#{kind}_id")
      next if option.nil? || (option.persisted? && option.id == saved_id)

      { 'field' => kind, 'from' => @options.name_of(saved_id), 'to' => option.name }
    end
  end

  def display(value)
    value.is_a?(BigDecimal) ? value.to_f : value
  end

  def settle
    if @rows.any? { |row| row['errors'].any? }
      @rows.each { |row| row['status'] = row['errors'].any? ? 'invalid' : 'skipped' }
      @status = 'invalid'
    else
      @status = @rows.all? { |row| row['status'] == 'unchanged' } ? 'unchanged' : 'valid'
    end
  end

  def new_option_records
    @records.values.flat_map { |record| AiAgent::ProductOption::KINDS.map { |kind| record.public_send(kind) } }.compact.select(&:new_record?).uniq
  end

  def add_error(row, field, key, **details)
    add_message(row, field, I18n.t("ai_agents.product_imports.row_errors.#{key}", **details))
  end

  def add_message(row, field, message)
    row['errors'] << { 'field' => field, 'message' => message }
  end
end
