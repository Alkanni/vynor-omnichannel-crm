# Saves a confirmed product import (#240, see AiAgents::Catalog::ImportExecutor). A run that fails is retried, going on
# with the groups not saved yet; once the attempts are used up the import ends as failed.
class AiAgents::ProductImportJob < ApplicationJob
  queue_as :default

  retry_on StandardError, attempts: 3 do |job, _error|
    AiAgents::Catalog::ImportExecutor.new(job.arguments.first.reload).finish('failed')
  end

  def perform(import)
    AiAgents::Catalog::ImportExecutor.new(import).perform
  end
end
