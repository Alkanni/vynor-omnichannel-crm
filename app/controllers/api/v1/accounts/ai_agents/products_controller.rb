class Api::V1::Accounts::AiAgents::ProductsController < Api::V1::Accounts::AiAgents::BaseController
  RESULTS_PER_PAGE = 25
  # What a create or an edit sets; the SKU and the product type are set once, on create (see AiAgent::Product), and each type
  # takes only its own fields.
  PRODUCT_FIELDS = %i[name variant_name description price price_type stock bonus brand_id category_id price_unit_id image].freeze
  # What a new variant sets, created with its variable product or added to it.
  VARIANT_FIELDS = %i[sku variant_name price price_type stock bonus price_unit_id image].freeze

  before_action :fetch_product, only: [:update, :create_variant]

  # A page of the simple and variable products with page, as the product list asks for, else all of them, as the product
  # picker of promotions does, each variable product with its variants. q matches the name or the SKU of a product, or the
  # variant name or the SKU of one of its variants.
  def index
    @products = @ai_agent.products.not_variant.with_attached_image
                         .includes(:brand, :category, :price_unit, variants: [:price_unit, { image_attachment: :blob }]).order(id: :desc)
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

  # A variable product goes with its variants, which are not deleted on their own.
  def destroy
    @ai_agent.products.not_variant.find(params[:id]).destroy!
    head :ok
  end

  def bulk_destroy
    @ai_agent.products.not_variant.where(id: params.require(:ids)).destroy_all
    head :ok
  end

  private

  def fetch_product
    @product = @ai_agent.products.find(params[:id])
  end

  def matching(query)
    pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
    variants = @ai_agent.products.variant.where('variant_name ILIKE :pattern OR sku ILIKE :pattern', pattern: pattern)
    @products.where('name ILIKE :pattern OR sku ILIKE :pattern', pattern: pattern).or(@products.where(id: variants.select(:parent_id)))
  end
end
