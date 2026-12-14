# A spreadsheet of products imported into an AI agent (#240). The upload is read (see AiAgents::Catalog::SpreadsheetReader)
# and planned (see AiAgents::Catalog::ImportPlanner) without changing any product: the preview keeps each row with what it
# would do, and each product group (a simple product, or a variable product with the variants of the file) with what the
# family of products looked like then. Only the user who uploaded it sees the preview, which can be confirmed until it
# expires or cancelled. Confirming saves each valid group on its own (see AiAgents::Catalog::ImportExecutor); the import then
# stays as history, seen by every administrator of the agent. The file itself is never kept.
class AiAgent::ProductImport < ApplicationRecord
  # The columns of an import file, in the order of the template (see AiAgents::Catalog::SpreadsheetWriter).
  COLUMNS = %w[product_type parent_sku sku name description brand category variant_name price price_type price_unit bonus stock].freeze
  # The name of each price type in a spreadsheet, read regardless of case.
  PRICE_TYPE_NAMES = { 'fixed' => 'Fixed Price', 'starting_from' => 'Starting From', 'negotiable' => 'Negotiable',
                       'contact_for_price' => 'Contact for Price' }.freeze
  FILE_FORMATS = %w[xlsx csv].freeze
  # How long a preview can be confirmed; an older one is deleted (see AiAgents::RemoveExpiredProductImportsJob).
  PREVIEW_LIFETIME = 24.hours

  enum :status, %w[previewed queued processing completed failed].index_with(&:itself), validate: true

  belongs_to :account
  belongs_to :ai_agent
  # None once the user is deleted.
  belongs_to :user, optional: true

  scope :confirmed, -> { where.not(status: 'previewed') }

  before_validation :assign_account

  validates :filename, presence: true
  validates :file_format, inclusion: { in: FILE_FORMATS }

  def self.visible_to(user)
    confirmed.or(where(user: user))
  end

  def expired?
    expires_at.past?
  end

  # Whether confirming would change anything: some group creates or updates a product.
  def changes?
    groups.any? { |group| group['status'] == 'valid' }
  end

  private

  def assign_account
    self.account_id = ai_agent&.account_id
  end
end
