# frozen_string_literal: true

# A product import file that cannot be imported (see AiAgents::Catalog::SpreadsheetReader); data is the reason, a key of
# ai_agents.product_imports.file_errors, with the values its message names.
class CustomExceptions::AiAgent::ProductImportFile < CustomExceptions::Base
  def message
    I18n.t("ai_agents.product_imports.file_errors.#{@data[:reason]}", **@data.except(:reason))
  end

  def http_status
    422
  end
end
