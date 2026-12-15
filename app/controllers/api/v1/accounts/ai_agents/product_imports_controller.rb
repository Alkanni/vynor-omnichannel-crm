# Imports products into an AI agent from a spreadsheet (#240, see AiAgent::ProductImport): the template to fill in, the
# upload that previews a file, its confirmation or cancellation, and the import history. A preview is found only by the
# user who uploaded it, so another one cannot see, confirm, or cancel it.
class Api::V1::Accounts::AiAgents::ProductImportsController < Api::V1::Accounts::AiAgents::BaseController
  RESULTS_PER_PAGE = 25

  rescue_from CustomExceptions::AiAgent::ProductImportFile, with: :render_error_response

  before_action -> { authorize @ai_agent, :products_import? }
  before_action :fetch_import, only: [:show, :confirm, :destroy]
  before_action :ensure_previewed, only: [:confirm, :destroy]

  # The imports confirmed so far, newest first, without their rows and groups.
  def index
    @imports = @ai_agent.product_imports.confirmed.includes(:user).order(id: :desc).page(params[:page]).per(RESULTS_PER_PAGE)
  end

  # The format, xlsx or csv, is the extension of the path (products/template.xlsx).
  def template
    format = params[:format]
    return render_could_not_create_error(I18n.t('ai_agents.errors.invalid_format')) unless AiAgent::ProductImport::FILE_FORMATS.include?(format)

    send_data AiAgents::Catalog::SpreadsheetWriter.template(format), filename: "products-template.#{format}"
  end

  def show; end

  # Previews file, an XLSX or CSV upload, without changing any product.
  def create
    file = params.require(:file)
    return render_could_not_create_error(I18n.t('ai_agents.errors.uploaded_file_required')) unless file.is_a?(ActionDispatch::Http::UploadedFile)

    reader = AiAgents::Catalog::SpreadsheetReader.new(file)
    plan = AiAgents::Catalog::ImportPlanner.new(@ai_agent, reader.rows).perform
    @import = @ai_agent.product_imports.create!(user: Current.user, filename: file.original_filename, file_format: reader.format,
                                                status: 'previewed', expires_at: AiAgent::ProductImport::PREVIEW_LIFETIME.from_now, **plan)
    render :show
  end

  # Queues the preview to be saved, once: a second confirmation finds it queued already.
  def confirm
    return render_could_not_create_error(I18n.t('ai_agents.product_imports.errors.expired')) if @import.expired?
    return render_could_not_create_error(I18n.t('ai_agents.product_imports.errors.nothing_to_import')) unless @import.changes?

    queued = @ai_agent.product_imports.previewed.where(id: @import.id).update_all(status: 'queued', confirmed_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    return render_could_not_create_error(I18n.t('ai_agents.product_imports.errors.not_previewed')) if queued.zero?

    AiAgents::ProductImportJob.perform_later(@import)
    @import.reload
    render :show
  end

  # Cancels the preview.
  def destroy
    @import.destroy!
    head :ok
  end

  private

  def fetch_import
    @import = @ai_agent.product_imports.visible_to(Current.user).find(params[:id])
  end

  def ensure_previewed
    render_could_not_create_error(I18n.t('ai_agents.product_imports.errors.not_previewed')) unless @import.previewed?
  end
end
