# The brands, categories, and price units the products of an AI agent pick from (see AiAgent::ProductOption).
class Api::V1::Accounts::AiAgents::ProductOptionsController < Api::V1::Accounts::AiAgents::BaseController
  before_action -> { authorize @ai_agent, :product_options_manage? }, except: [:index]
  before_action :fetch_option, only: [:update, :destroy]

  def index
    kind = params[:kind]
    return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_kind')) if kind.present? && AiAgent::ProductOption::KINDS.exclude?(kind)

    @options = @ai_agent.product_options.order(Arel.sql('lower(name)'), :id)
    @options = @options.where(kind: kind) if kind.present?
    @options = @options.where('name ILIKE ?', "%#{ActiveRecord::Base.sanitize_sql_like(params[:q])}%") if params[:q].present?
  end

  def create
    @option = @ai_agent.product_options.create!(params.permit(:kind, :name))
  end

  def update
    @option.update!(params.permit(:name))
  end

  def destroy
    return head :ok if @option.destroy

    render_could_not_create_error(@option.errors.full_messages.to_sentence)
  end

  private

  def fetch_option
    @option = @ai_agent.product_options.find(params[:id])
  end
end
