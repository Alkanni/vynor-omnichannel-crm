# == Schema Information
#
# Table name: ai_agent_products
#
#  id            :bigint           not null, primary key
#  archived_at   :datetime
#  bonus         :text
#  description   :text
#  name          :string
#  price         :decimal(15, 2)
#  price_type    :string
#  product_type  :string           default("simple"), not null
#  sku           :string(64)       not null
#  stock         :integer
#  variant_name  :string(255)
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#  ai_agent_id   :bigint           not null
#  brand_id      :bigint
#  category_id   :bigint
#  parent_id     :bigint
#  price_unit_id :bigint
#
# Indexes
#
#  index_ai_agent_products_on_account_id           (account_id)
#  index_ai_agent_products_on_ai_agent_id          (ai_agent_id)
#  index_ai_agent_products_on_ai_agent_id_and_sku  (ai_agent_id,sku) UNIQUE
#  index_ai_agent_products_on_brand_id             (brand_id)
#  index_ai_agent_products_on_category_id          (category_id)
#  index_ai_agent_products_on_parent_variant_name  (parent_id, lower((variant_name)::text)) UNIQUE WHERE (archived_at IS NULL)
#  index_ai_agent_products_on_price_unit_id        (price_unit_id)
#
# Foreign Keys
#
#  fk_rails_...  (brand_id => ai_agent_product_options.id) ON DELETE => restrict
#  fk_rails_...  (category_id => ai_agent_product_options.id) ON DELETE => restrict
#  fk_rails_...  (parent_id => ai_agent_products.id) ON DELETE => restrict
#  fk_rails_...  (price_unit_id => ai_agent_product_options.id) ON DELETE => restrict
#
# The SKU identifies a product within its AI agent for good: it is normalized to capitals, generated when left blank, and
# never changes. A price is required unless the price type is Contact for Price, which has none (a blank price type is a
# fixed price); stock is optional, a blank one is not recorded while 0 is sold out. Weight is no longer used, and its
# column goes once the catalog work is live (#235).
#
# A product is simple, variable, or a variant (#237); only a simple product changes its type, converted to a variable one
# (#239, see AiAgents::Catalog::Lifecycle). A variable product is the parent of its variants, created with at least one: it
# has the name, description, brand, and category they share, and none of the sale fields of its own. A variant has those,
# a variant name unique among its active siblings whatever its case, and an SKU of its own, unique in the agent like every
# SKU. The AI reads a variable product with its active variants as one product (see AiAgents::KnowledgeIndexer), so
# changing a variant changes its parent.
#
# A product is archived, never deleted (#238, see AiAgents::Catalog::Lifecycle): it keeps its data and its SKU, which no
# other product can take, and can be restored. It is effectively active when neither it nor its variable product is
# archived; the AI and the product picker of promotions know only those. An archived product, and a variant of an archived
# variable product, cannot be changed until restored, and an archived variable product cannot get a variant.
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
  HISTORY_FIELDS = %w[sku product_type parent_id name variant_name description brand_id category_id price price_type price_unit_id stock
                      bonus archived_at].freeze
  COPIED_FIELDS = %w[sku product_type name variant_name description price price_type stock bonus archived_at].freeze
  # What a simple product and a variant sell at; a variable product has none of them.
  SALE_FIELDS = %w[price price_type price_unit_id stock bonus].freeze

  enum :product_type, { simple: 'simple', variable: 'variable', variant: 'variant' }, validate: true

  belongs_to :account
  belongs_to :ai_agent
  belongs_to :brand, class_name: 'AiAgent::ProductOption', optional: true
  belongs_to :category, class_name: 'AiAgent::ProductOption', optional: true
  belongs_to :price_unit, class_name: 'AiAgent::ProductOption', optional: true
  # Each create and change, with the signed-in user who made it (see Booking for how the gem finds them). A save that
  # changes none of these fields writes nothing. Those of a variant are also its parent's associated audits. Declared
  # before the variants, so that a variable product created with its variants is recorded before them.
  audited only: HISTORY_FIELDS, on: %i[create update], associated_with: :parent
  belongs_to :parent, class_name: 'AiAgent::Product', optional: true, touch: true, inverse_of: :variants
  has_many :variants, -> { order(:id) }, class_name: 'AiAgent::Product', foreign_key: :parent_id, inverse_of: :parent, dependent: :destroy,
                                         autosave: true
  has_many :promotion_products, class_name: 'AiAgent::PromotionProduct', dependent: :delete_all
  has_many :promotions, through: :promotion_products
  has_one_attached :image

  scope :effectively_active, lambda {
    where(archived_at: nil, parent_id: nil).or(where(archived_at: nil, parent_id: unscoped.where(archived_at: nil).select(:id)))
  }

  has_associated_audits
  has_many :audits, -> { order(version: :asc) }, as: :auditable, class_name: 'Audited::Audit', inverse_of: :auditable, dependent: :delete_all

  attr_readonly :sku
  normalizes :sku, with: ->(sku) { sku.strip.upcase }
  normalizes :variant_name, with: ->(name) { name.strip.presence }
  # A form sends a blank text as an empty string, which a product without the field must not store.
  normalizes :name, :description, :bonus, with: ->(text) { text.presence }
  # A form sends a blank price type as an empty string.
  normalizes :price_type, with: ->(price_type) { price_type.presence }

  before_validation :assign_account
  before_validation :generate_sku, on: :create, if: -> { sku.blank? }
  # Switching to Contact for Price without a new price clears the old one.
  before_validation -> { self.price = nil }, if: -> { contact_for_price? && price_type_changed? && !price_changed? }
  # The chunk of a promotion names its active products (see AiAgents::KnowledgeIndexer), so renaming, archiving, restoring,
  # or deleting one changes the promotions it is linked to. Those of a deleted product are touched before its links go.
  after_update -> { promotions.touch_all }, if: -> { saved_change_to_name? || saved_change_to_archived_at? } # rubocop:disable Rails/SkipsModelValidations
  before_destroy -> { promotions.touch_all }, prepend: true # rubocop:disable Rails/SkipsModelValidations
  after_commit -> { ai_agent.schedule_training }, unless: :destroyed_by_association

  validates :sku, presence: true, length: { maximum: 64 }, format: { with: SKU_FORMAT }, uniqueness: { scope: :ai_agent_id }
  validates :name, presence: true, length: { maximum: 255 }, unless: :variant?
  validates :description, :bonus, length: { maximum: 5_000 }
  validates :price_type, inclusion: { in: PRICE_TYPES }, allow_nil: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0, less_than: 10**13 }, unless: -> { contact_for_price? || variable? }
  validates :price, absence: true, if: :contact_for_price?
  validates :stock, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 2**31 }, allow_nil: true
  validates(*SALE_FIELDS, absence: true, if: :variable?)
  validates :variants, presence: true, on: :create, if: :variable?
  validates :parent, :variant_name, presence: true, if: :variant?
  validates :variant_name, length: { maximum: 255 }, if: :variant?
  validates :variant_name, uniqueness: { scope: :parent_id, case_sensitive: false, conditions: -> { where(archived_at: nil) } },
                           if: -> { variant? && !archived_at? }
  validates :name, :description, :brand_id, :category_id, absence: true, if: :variant?
  validates :parent, :variant_name, absence: true, unless: :variant?
  validate :variable_parent_of_this_agent, if: -> { variant? && parent }
  validate :sku_distinct_from_siblings, if: -> { variant? && parent&.new_record? }
  validate :name_distinct_from_active_siblings, if: -> { variant? && !archived_at? && parent&.new_record? }
  validate :options_of_this_agent
  validate :type_changed_only_by_conversion, on: :update, if: :product_type_changed?
  validate :unchanged_while_archived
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

  # A new variant of this variable product, of its agent; attributes are those of the variant (see #add_variant!).
  def build_variant(attributes)
    variants.build(attributes.to_h.merge(ai_agent: ai_agent, product_type: 'variant'))
  end

  # Adds a variant to this variable product while holding a lock on it, so of two variants with the same name added at once
  # the second waits for the first and then fails the check of its name.
  def add_variant!(attributes)
    with_lock { build_variant(attributes).tap(&:save!) }
  end

  # Copies a simple or variable product, with its variants, to the target agent. options: the copy in the target agent of
  # each option of this agent, by id (see AiAgent::ProductOption#copy_to!).
  def copy_to!(target_agent, options)
    copy = copy_in(target_agent, options)
    copy.variants = variants.map { |variant| variant.copy_in(target_agent, options) }
    copy.tap(&:save!)
  end

  protected

  def copy_in(target_agent, options)
    copy = target_agent.products.new(attributes.slice(*COPIED_FIELDS))
    copy.assign_attributes(brand: options[brand_id], category: options[category_id], price_unit: options[price_unit_id])
    copy.image.attach(io: StringIO.new(image.download), filename: image.filename.to_s, content_type: image.content_type) if image.attached?
    copy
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

  def variable_parent_of_this_agent
    errors.add(:parent, :invalid) unless parent.variable? && parent.ai_agent_id == ai_agent_id
  end

  # The uniqueness checks of variants created with their parent cannot see each other, so their SKUs, and the names of
  # the active ones, are compared here (a copy of an agent creates archived variants too).
  def sku_distinct_from_siblings
    errors.add(:sku, :taken) if (parent.variants.to_a - [self]).any? { |sibling| sibling.sku == sku }
  end

  def name_distinct_from_active_siblings
    siblings = parent.variants.to_a - [self]
    errors.add(:variant_name, :taken) if siblings.any? { |sibling| !sibling.archived_at? && sibling.variant_name&.casecmp?(variant_name) }
  end

  # Only archiving or restoring changes an archived product, or a variant of an archived variable product; a new variant of
  # an archived variable product is refused too. A copy of an agent creates archived products, which are new.
  def unchanged_while_archived
    archived = archived_at_in_database.present? || parent&.archived_at_in_database.present?
    return unless archived && (new_record? || (changed - ['archived_at']).any? || attachment_changes.any?)

    errors.add(:base, I18n.t('ai_agents.products.errors.archived'))
  end

  def type_changed_only_by_conversion
    errors.add(:product_type, :invalid) unless product_type_was == 'simple' && variable?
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
