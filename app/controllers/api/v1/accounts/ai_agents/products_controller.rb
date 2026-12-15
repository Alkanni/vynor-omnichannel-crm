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

  rescue_from CustomExceptions::AiAgent::ProductLifecycle, with: :render_error_response

  before_action -> { authorize @ai_agent, :products_archive? }, only: [:archive, :bulk_archive]
  before_action -> { authorize @ai_agent, :products_restore? }, only: :restore
  before_action -> { authorize @ai_agent, :products_convert? }, only: :convert
  before_action -> { authorize @ai_agent, :products_move? }, only: :move
  before_action -> { authorize @ai_agent, :product_history? }, only: :history
  before_action -> { authorize @ai_agent, :products_export? }, only: :export
  before_action :fetch_product, only: [:update, :create_variant, :archive, :restore, :convert, :move, :history]

  # A page of the simple and variable products of status (active, the default, or archived) with page, as the product list
  # asks for, else all of them, as the product picker of promotions does. The active list has the active products, each
  # variable one with its active variants. The archived list has the archived products, each variable one with all its
  # variants, and the active variable products with a variant archived on its own, with those variants. q matches the name
  # or the SKU of a product, or the variant name or the SKU of one of the variants listed with it.
  def index
    @status = params[:status].presence || 'active'
    return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_status')) if STATUSES.exclude?(@status)

    @products = @ai_agent.products.not_variant.with_attached_image
                         .includes(:brand, :category, :price_unit, variants: [:price_unit, { image_attachment: :blob }]).order(id: :desc)
    @products = listed(@products)
    @products = matching(params[:q]) if params[:q].present?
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
  # of ids, of any type), or filtered (every product the active list finds with q, on all its pages).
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
      selection.families(params[:q].present? ? matching(params[:q]) : @products)
    end
  end

  def fetch_product
    @product = @ai_agent.products.find(params[:id])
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

  def matching(query)
    pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
    variants = listed_variants.where('variant_name ILIKE :pattern OR sku ILIKE :pattern', pattern: pattern)
    @products.where('name ILIKE :pattern OR sku ILIKE :pattern', pattern: pattern).or(@products.where(id: variants.select(:parent_id)))
  end
end
