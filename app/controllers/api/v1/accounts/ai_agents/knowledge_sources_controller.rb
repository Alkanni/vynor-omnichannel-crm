class Api::V1::Accounts::AiAgents::KnowledgeSourcesController < Api::V1::Accounts::AiAgents::BaseController
  MAX_WEBSITES_PER_REQUEST = AiAgents::LinkCollector::MAX_LINKS
  RESULTS_PER_PAGE = 25

  before_action :fetch_knowledge_source, only: [:update, :destroy, :resync, :chunks]

  # The sources of source_type, all of them, or a page of them with page, as the Q&A list asks for (#337). q matches the
  # title or the content, the question or the answer of a Q&A.
  def index
    source_type = params.require(:source_type)
    unless AiAgent::KnowledgeSource.source_types.key?(source_type)
      return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_source_type'))
    end

    @knowledge_sources = @ai_agent.knowledge_sources.where(source_type: source_type).order(id: source_type == 'text' ? :asc : :desc)
    if params[:q].present?
      @knowledge_sources = @knowledge_sources.where('title ILIKE :pattern OR content ILIKE :pattern',
                                                    pattern: "%#{ActiveRecord::Base.sanitize_sql_like(params[:q])}%")
    end
    @knowledge_sources = @knowledge_sources.page(params[:page]).per(RESULTS_PER_PAGE) if params[:page].present?
    load_index_summaries
  end

  def create
    @knowledge_source = @ai_agent.knowledge_sources.create!(params.permit(:source_type, :title, :content, :file))
  end

  def update
    @knowledge_source.update!(params.permit(:title, :content))
  end

  def destroy
    @knowledge_source.destroy!
    head :ok
  end

  def bulk_destroy
    @ai_agent.knowledge_sources.where(id: params.require(:ids)).destroy_all
    head :ok
  end

  def stats
    render json: @ai_agent.knowledge_stats
  end

  def collect_links
    render json: { links: AiAgents::LinkCollector.new(params.require(:url)).perform }
  rescue AiAgents::ExtractionError => e
    render_could_not_create_error(e.message)
  end

  def websites
    urls = Array(params.require(:urls)).map { |url| url.to_s.strip }.uniq
    if urls.size > MAX_WEBSITES_PER_REQUEST
      return render_could_not_create_error("A maximum of #{MAX_WEBSITES_PER_REQUEST} links can be added at once")
    end

    existing_urls = @ai_agent.knowledge_sources.website.where(external_url: urls).pluck(:external_url)
    ActiveRecord::Base.transaction do
      @knowledge_sources = (urls - existing_urls).map do |url|
        @ai_agent.knowledge_sources.create!(source_type: :website, external_url: url)
      end
    end
    load_index_summaries
    render :index
  end

  def resync
    return render_could_not_create_error(I18n.t('ai_agents.errors.resync_unsupported')) unless @knowledge_source.website? || @knowledge_source.file?

    @knowledge_source.resync!
    render :update
  end

  # The chunks the source was indexed into, in order, flagged by whether knowledge search compares them now.
  def chunks
    @embedding_model = AiAgents::LlmClient.embedding_model
    @chunks = @ai_agent.knowledge_chunks.where(chunkable: @knowledge_source).order(:id)
    @searchable_ids = @chunks.searchable(@embedding_model).ids.to_set
  end

  private

  def load_index_summaries
    @index_summaries = @ai_agent.knowledge_chunks.where(chunkable_type: AiAgent::KnowledgeSource.name, chunkable_id: @knowledge_sources.map(&:id))
                                .index_summaries(AiAgents::LlmClient.embedding_model)
  end

  def fetch_knowledge_source
    @knowledge_source = @ai_agent.knowledge_sources.find(params[:id])
  end
end
