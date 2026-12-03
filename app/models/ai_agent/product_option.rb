# == Schema Information
#
# Table name: ai_agent_product_options
#
#  id          :bigint           not null, primary key
#  kind        :string           not null
#  name        :string(100)      not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  ai_agent_id :bigint           not null
#
# Indexes
#
#  index_ai_agent_product_options_on_account_id       (account_id)
#  index_ai_agent_product_options_on_agent_kind_name  (ai_agent_id, kind, lower((name)::text)) UNIQUE
#
# A brand, category, or price unit the products of an AI agent pick from (see AiAgent::Product), named once per kind
# regardless of case. Product chunks name their options, so renaming one changes the products that use it, and one in use
# cannot be deleted.
class AiAgent::ProductOption < ApplicationRecord
  # Each kind is the name of the product association (and <kind>_id its column) that picks an option of it.
  KINDS = %w[brand category price_unit].freeze

  belongs_to :account
  belongs_to :ai_agent

  # Each create and rename, with the signed-in user who made it (see Booking for how the gem finds them).
  audited only: %w[name], on: %i[create update]
  has_many :audits, -> { order(version: :asc) }, as: :auditable, class_name: 'Audited::Audit', inverse_of: :auditable, dependent: :delete_all

  normalizes :name, with: ->(name) { name.strip }

  before_validation :assign_account
  after_update -> { products.touch_all }, if: :saved_change_to_name? # rubocop:disable Rails/SkipsModelValidations
  after_update_commit -> { ai_agent.schedule_training }, if: :saved_change_to_name?
  before_destroy :ensure_unused

  validates :kind, inclusion: { in: KINDS }
  validates :name, presence: true, length: { maximum: 100 }, uniqueness: { scope: %i[ai_agent_id kind], case_sensitive: false }

  def products
    ai_agent.products.where("#{kind}_id" => id)
  end

  def copy_to!(target_agent)
    target_agent.product_options.create!(kind: kind, name: name)
  end

  private

  def assign_account
    self.account_id = ai_agent&.account_id
  end

  def ensure_unused
    return unless products.exists?

    errors.add(:base, I18n.t('ai_agents.product_options.in_use', name: name))
    throw :abort
  end
end
