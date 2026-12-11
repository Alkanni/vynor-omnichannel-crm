# Deletes the product import previews nobody confirmed or cancelled once they expire, every day (see config/schedule.yml);
# confirmed imports stay as the import history.
class AiAgents::RemoveExpiredProductImportsJob < ApplicationJob
  queue_as :purgable

  def perform
    AiAgent::ProductImport.previewed.where(expires_at: ...Time.current).delete_all
  end
end
