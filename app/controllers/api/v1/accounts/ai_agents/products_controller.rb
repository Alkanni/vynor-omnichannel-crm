class Api::V1::Accounts::AiAgents::ProductsController < Api::V1::Accounts::AiAgents::BaseController
  RESULTS_PER_PAGE = 25
  # What a create or an edit sets; the SKU is set once, on create (see AiAgent::Product).
  PRODUCT_FIELDS = %i[name description price price_type stock bonus brand_id category_id price_unit_id image].freeze

  before_action :fetch_product, only: [:update, :destroy]

  # A page of the products with page, as the product list asks for, else all of them, as the product picker of promotions
  # does. q matches the name or the SKU.
  def index
    @products = @ai_agent.products.with_attached_image.includes(:brand, :category, :price_unit).order(id: :desc)
    if params[:q].present?
      @products = @products.where('name ILIKE :query OR sku ILIKE :query', query: "%#{ActiveRecord::Base.sanitize_sql_like(params[:q])}%")
    end
    @products = @products.page(params[:page]).per(RESULTS_PER_PAGE) if params[:page].present?
  end

  def create
    @product = @ai_agent.products.create!(params.permit(:sku, *PRODUCT_FIELDS))
  end

  def update
    @product.update!(params.permit(*PRODUCT_FIELDS))
  end

  def destroy
    @product.destroy!
    head :ok
  end

  def bulk_destroy
    @ai_agent.products.where(id: params.require(:ids)).destroy_all
    head :ok
  end

  private

  def fetch_product
    @product = @ai_agent.products.find(params[:id])
  end
end
