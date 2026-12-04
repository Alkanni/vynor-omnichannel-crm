# frozen_string_literal: true

# An archive or restore of a product that its rules refuse (see AiAgents::Catalog::Lifecycle); data is the reason, a key of
# ai_agents.products.errors.
class CustomExceptions::AiAgent::ProductLifecycle < CustomExceptions::Base
  def message
    I18n.t("ai_agents.products.errors.#{@data}")
  end

  def http_status
    422
  end
end
