# == Schema Information
#
# Table name: ai_agent_products
#
#  id            :bigint           not null, primary key
#  bonus         :text
#  description   :text
#  name          :string           not null
#  price         :decimal(15, 2)
#  price_type    :string
#  product_type  :string           default("simple"), not null
#  sku           :string(64)       not null
#  stock         :integer
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#  ai_agent_id   :bigint           not null
#  brand_id      :bigint
#  category_id   :bigint
#  price_unit_id :bigint
#
# Indexes
#
#  index_ai_agent_products_on_account_id           (account_id)
#  index_ai_agent_products_on_ai_agent_id          (ai_agent_id)
#  index_ai_agent_products_on_ai_agent_id_and_sku  (ai_agent_id,sku) UNIQUE
#  index_ai_agent_products_on_brand_id             (brand_id)
#  index_ai_agent_products_on_category_id          (category_id)
#  index_ai_agent_products_on_price_unit_id        (price_unit_id)
#
# Foreign Keys
#
#  fk_rails_...  (brand_id => ai_agent_product_options.id) ON DELETE => restrict
#  fk_rails_...  (category_id => ai_agent_product_options.id) ON DELETE => restrict
#  fk_rails_...  (price_unit_id => ai_agent_product_options.id) ON DELETE => restrict
#
# The SKU identifies a product within its AI agent for good: it is normalized to capitals, generated when left blank, and
# never changes. A price is required unless the price type is Contact for Price, which has none (a blank price type is a
# fixed price); stock is optional, a blank one is not recorded while 0 is sold out. Weight is no longer used, and its
# column goes once the catalog work is live (#235).
class AiAgent::Product < ApplicationRecord
  include Rails.application.routes.url_helpers

  self.ignored_columns += ['weight']

  IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/gif image/webp].freeze
  MAX_IMAGE_SIZE = 5.megabytes
  DEFAULT_CURRENCY = 'IDR'.freeze
  PRICE_TYPES = %w[fixed starting_from negotiable contact_for_price].freeze
  SKU_FORMAT = /\A[A-Z0-9][A-Z0-9._-]*\z/
  GENERATED_SKU_PREFIX = 'PRD-'.freeze
  GENERATED_SKU_CHARACTERS = [*'A'..'Z', *'0'..'9'].freeze
  # What the product's history keeps (see #audits).
  HISTORY_FIELDS = %w[sku product_type name description brand_id category_id price price_type price_unit_id stock bonus].freeze

  belongs_to :account
  belongs_to :ai_agent
  belongs_to :brand, class_name: 'AiAgent::ProductOption', optional: true
  belongs_to :category, class_name: 'AiAgent::ProductOption', optional: true
  belongs_to :price_unit, class_name: 'AiAgent::ProductOption', optional: true
  has_many :promotion_products, class_name: 'AiAgent::PromotionProduct', dependent: :delete_all
  has_many :promotions, through: :promotion_products
  has_one_attached :image

  # Each create and change, with the signed-in user who made it (see Booking for how the gem finds them). A save that
  # changes none of these fields writes nothing.
  audited only: HISTORY_FIELDS, on: %i[create update]
  has_many :audits, -> { order(version: :asc) }, as: :auditable, class_name: 'Audited::Audit', inverse_of: :auditable, dependent: :delete_all

  attr_readonly :sku, :product_type
  normalizes :sku, with: ->(sku) { sku.strip.upcase }
  # A form sends a blank price type as an empty string.
  normalizes :price_type, with: ->(price_type) { price_type.presence }

  before_validation :assign_account
  before_validation :generate_sku, on: :create, if: -> { sku.blank? }
  # Switching to Contact for Price without a new price clears the old one.
  before_validation -> { self.price = nil }, if: -> { contact_for_price? && price_type_changed? && !price_changed? }
  # The chunk of a promotion names its products (see AiAgents::KnowledgeIndexer), so renaming or deleting one changes the
  # promotions it is linked to. Those of a deleted product are touched before its links go.
  after_update -> { promotions.touch_all }, if: :saved_change_to_name? # rubocop:disable Rails/SkipsModelValidations
  before_destroy -> { promotions.touch_all }, prepend: true # rubocop:disable Rails/SkipsModelValidations
  after_commit -> { ai_agent.schedule_training }, unless: :destroyed_by_association

  validates :sku, presence: true, length: { maximum: 64 }, format: { with: SKU_FORMAT }, uniqueness: { scope: :ai_agent_id }
  validates :name, presence: true, length: { maximum: 255 }
  validates :description, :bonus, length: { maximum: 5_000 }
  validates :price_type, inclusion: { in: PRICE_TYPES }, allow_nil: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0, less_than: 10**13 }, unless: :contact_for_price?
  validates :price, absence: true, if: :contact_for_price?
  validates :stock, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 2**31 }, allow_nil: true
  validate :options_of_this_agent
  validate :acceptable_image, if: -> { image.attached? && attachment_changes['image'].present? }

  # The ISO 4217 code of every product price in the installation, from AI_AGENT_PRODUCT_CURRENCY.
  def self.currency
    AiAgents::LlmClient.setting('AI_AGENT_PRODUCT_CURRENCY') || DEFAULT_CURRENCY
  end

  def contact_for_price?
    price_type == 'contact_for_price'
  end

  def image_url
    return '' unless image.attached? && image.representable?

    url_for(image.representation(resize_to_fill: [160, 160]))
  end

  # options: the copy in the target agent of each option of this agent, by id (see AiAgent::ProductOption#copy_to!).
  def copy_to!(target_agent, options)
    copy = target_agent.products.new(attributes.slice('sku', 'product_type', 'name', 'description', 'price', 'price_type', 'stock', 'bonus'))
    copy.assign_attributes(brand: options[brand_id], category: options[category_id], price_unit: options[price_unit_id])
    copy.image.attach(io: StringIO.new(image.download), filename: image.filename.to_s, content_type: image.content_type) if image.attached?
    copy.tap(&:save!)
  end

  private

  def assign_account
    self.account_id = ai_agent&.account_id
  end

  def generate_sku
    self.sku = loop do
      candidate = GENERATED_SKU_PREFIX + Array.new(8) { GENERATED_SKU_CHARACTERS.sample(random: SecureRandom) }.join
      break candidate unless self.class.exists?(ai_agent_id: ai_agent_id, sku: candidate)
    end
  end

  # Each option is named after its kind (brand, category, price_unit). One of another agent or another kind, or one that
  # does not exist, is refused.
  def options_of_this_agent
    AiAgent::ProductOption::KINDS.each do |kind|
      next if self["#{kind}_id"].nil?

      option = public_send(kind)
      errors.add(kind, :invalid) unless option&.ai_agent_id == ai_agent_id && option.kind == kind
    end
  end

  def acceptable_image
    errors.add(:image, 'filetype not supported') unless IMAGE_CONTENT_TYPES.include?(image.content_type)
    errors.add(:image, 'is too big') if image.byte_size > MAX_IMAGE_SIZE
  end
end
