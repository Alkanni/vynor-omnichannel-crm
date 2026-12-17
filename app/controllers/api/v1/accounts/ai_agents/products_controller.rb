# The products of an AI agent. They are archived and restored, never deleted (#238), and a simple product is converted to a
# variable one and a variant moved to another variable product (#239), all through AiAgents::Catalog::Lifecycle.
class Api::V1::Accounts::AiAgents::ProductsController < Api::V1::Accounts::AiAgents::BaseController
  RESULTS_PER_PAGE = 25
  STATUSES = %w[active archived].freeze
  EXPORT_MODES = %w[all selected filtered].freeze
  # What a create or an edit sets; the SKU and the product type are set once, on create (see AiAgent::Product), and each type
  # takes only its own fields.
  PRODUCT_FIELDS = %i[name variant_name description price price_type stock bonus brand_id category_id price_unit_id image].freeze
  # What a new variant sets, created with its variable product or added to it.
  VARIANT_FIELDS = %i[sku variant_name price price_type stock bonus price_unit_id image].freeze
  # The category_id of the products without a category (#321).
  UNCATEGORIZED = 'none'.freeze

  rescue_from CustomExceptions::AiAgent::ProductLifecycle, with: :render_error_response

  before_action -> { authorize @ai_agent, :products_archive? }, only: [:archive, :bulk_archive]
  before_action -> { authorize @ai_agent, :products_restore? }, only: :restore
  before_action -> { authorize @ai_agent, :products_convert? }, only: :convert
  before_action -> { authorize @ai_agent, :products_move? }, only: :move
  before_action -> { authorize @ai_agent, :product_history? }, only: :history
  before_action -> { authorize @ai_agent, :products_export? }, only: :export
  before_action :fetch_product, only: [:update, :create_variant, :archive, :restore, :convert, :move, :history]
  before_action :fetch_category, only: [:index, :export, :bulk_update_category]

  # A page of the simple and variable products of status (active, the default, or archived) with page, as the product list
  # asks for, else all of them, as the product picker of promotions does. The active list has the active products, each
  # variable one with its active variants. The archived list has the archived products, each variable one with all its
  # variants, and the active variable products with a variant archived on its own, with those variants. q matches the name
  # or the SKU of a product, or the variant name or the SKU of one of the variants listed with it. category_id keeps the
  # products of a category, or those without one (none); a page also counts the products of each category the list has
  # without that filter (#321).
  def index
    @status = params[:status].presence || 'active'
    return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_status')) if STATUSES.exclude?(@status)

    @products = @ai_agent.products.not_variant.with_attached_image
                         .includes(:brand, :category, :price_unit, variants: [:price_unit, { image_attachment: :blob }]).order(id: :desc)
    @products = listed(@products)
    @products = in_category(matching(params[:q]))
    @products = @products.page(params[:page]).per(RESULTS_PER_PAGE) if params[:page].present?
  end

  # A variable product is created with its variants at once.
  def create
    @product = @ai_agent.products.new(params.permit(:sku, :product_type, *PRODUCT_FIELDS))
    params.permit(variants: VARIANT_FIELDS).fetch(:variants, []).each { |variant| @product.build_variant(variant) }
    @product.save!
  end

  def update
    @product.update!(params.permit(*PRODUCT_FIELDS))
  end

  def create_variant
    @variant = @product.add_variant!(params.permit(*VARIANT_FIELDS))
  end

  def archive
    AiAgents::Catalog::Lifecycle.new(@product).archive!
    render :update
  end

  def restore
    AiAgents::Catalog::Lifecycle.new(@product).restore!
    render :update
  end

  # The first variant has variant_name and sku (generated when blank).
  def convert
    AiAgents::Catalog::Lifecycle.new(@product).convert!(params.permit(:variant_name, :sku))
    render :update
  end

  # parent_id is a variable product of this AI agent.
  def move
    AiAgents::Catalog::Lifecycle.new(@product).move!(@ai_agent.products.find(params.require(:parent_id)))
    render :update
  end

  # Archives each product of ids, of any type, on its own: one the rules refuse is rejected with the reason while the others
  # are archived.
  def bulk_archive
    archived = []
    rejected = []
    @ai_agent.products.where(id: params.require(:ids)).order(:id).each do |product|
      AiAgents::Catalog::Lifecycle.new(product).archive!
      archived << product.id
    rescue CustomExceptions::AiAgent::ProductLifecycle, ActiveRecord::RecordInvalid => e
      rejected << { id: product.id, message: e.message }
    end
    render json: { archived: archived, rejected: rejected }
  end

  # Sets the category of each simple and variable product of ids to category_id, a category of this AI agent, or none to
  # leave them without one. A variant has the category of its variable product, so it is rejected, as is a product the rules
  # refuse to change, with the reason, while the others are changed (#321).
  def bulk_update_category
    params.require(:category_id)
    updated = []
    rejected = []
    @ai_agent.products.where(id: params.require(:ids)).order(:id).each do |product|
      next rejected << { id: product.id, message: I18n.t('ai_agents.products.errors.variant_category') } if product.variant?

      product.update!(@category)
      updated << product.id
    rescue ActiveRecord::RecordInvalid => e
      rejected << { id: product.id, message: e.message }
    end
    render json: { updated: updated, rejected: rejected }
  end

  # Oldest first: the changes of the product and, of a variable product, those of its variants while they were its own and
  # the moves of those moved to another variable product.
  def history
    moved_away = Audited::Audit.where(auditable_type: AiAgent::Product.name).where("audited_changes -> 'parent_id' ->> 0 = ?", @product.id.to_s)
    @audits = Audited::Audit.where(auditable: @product).or(Audited::Audit.where(associated: @product)).or(moved_away)
                            .includes(:user, :auditable).reorder(:created_at, :id)
    @option_names = @ai_agent.product_options.pluck(:id, :name).to_h
    @parent_names = @ai_agent.products.variable.pluck(:id, :name).to_h
  end

  # Smart Export (#241, see AiAgents::Catalog::ExportSelection) of the active products as an import file. The format, xlsx or
  # csv, is the extension of the path (products/export.xlsx), as of the import template. mode is all, selected (the products
  # of ids, of any type), or filtered (every product the active list finds with q and category_id, on all its pages).
  def export
    format = params[:format]
    return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_format')) unless AiAgent::ProductImport::FILE_FORMATS.include?(format)
    return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_mode')) unless EXPORT_MODES.include?(params[:mode])

    send_data AiAgents::Catalog::SpreadsheetWriter.products(format, export_families), filename: "products-#{Time.zone.today.iso8601}.#{format}"
  end

  private

  def export_families
    selection = AiAgents::Catalog::ExportSelection.new(@ai_agent)
    case params[:mode]
    when 'all' then selection.families(selection.active_heads)
    when 'selected' then selection.chosen(params.require(:ids))
    else
      @status = 'active'
      @products = selection.active_heads
      selection.families(in_category(matching(params[:q])))
    end
  end

  def fetch_product
    @product = @ai_agent.products.find(params[:id])
  end

  # category_id, when given, is a category of this AI agent or none: @category is then the condition of the products in it,
  # and the change a bulk update makes.
  def fetch_category
    value = params[:category_id]
    return if value.blank?

    category = @ai_agent.product_options.find_by(kind: 'category', id: value) unless value == UNCATEGORIZED
    return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_category')) if category.nil? && value != UNCATEGORIZED

    @category = { category_id: category&.id }
  end

  # The products of @category, if any. A page of the list counts first the products of each category it has (#321).
  def in_category(products)
    @category_counts = products.unscope(:order).group(:category_id).count if params[:page].present?
    @category ? products.where(@category) : products
  end

  def listed(products)
    return products.where(archived_at: nil) if @status == 'active'

    products.where.not(archived_at: nil).or(products.where(id: listed_variants.select(:parent_id)))
  end

  # The variants listed with their variable products, as index.json.jbuilder picks them from the variants of each.
  def listed_variants
    variants = @ai_agent.products.variant
    return variants.where(archived_at: nil) if @status == 'active'

    variants.where.not(archived_at: nil).or(variants.where(parent_id: @ai_agent.products.where.not(archived_at: nil).select(:id)))
  end

  # The products of @products query matches, all of them without one.
  def matching(query)
    return @products if query.blank?

    pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
    variants = listed_variants.where('variant_name ILIKE :pattern OR sku ILIKE :pattern', pattern: pattern)
    @products.where('name ILIKE :pattern OR sku ILIKE :pattern', pattern: pattern).or(@products.where(id: variants.select(:parent_id)))
  end
end
