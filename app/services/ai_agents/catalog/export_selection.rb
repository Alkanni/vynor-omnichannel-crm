# Smart Export (#241): the products of an export file, by family. A simple product is alone, a variable product chosen
# whole comes with all its active variants, and a variant chosen without its variable product brings that product once,
# with the chosen variants only. Archived products, and the variants of archived ones, are never exported, and only the
# products of the agent are found, so an id of another agent or account is ignored.
class AiAgents::Catalog::ExportSelection
  PRELOADS = [:brand, :category, :price_unit, { variants: :price_unit }].freeze

  pattr_initialize :ai_agent

  # The simple and variable products that are not archived, newest first, as the product list shows them.
  def active_heads
    active.not_variant.order(id: :desc)
  end

  # heads: the simple and variable products chosen whole, in the order of the file. Each family is [head, variants].
  def families(heads)
    heads.includes(PRELOADS).map { |head| [head, head.variants.reject(&:archived_at?)] }
  end

  # The families of ids, the products chosen, of any type. A variant counts only when its variable product is not chosen.
  # Chosen variants keep the id order of a family chosen whole.
  def chosen(ids)
    products = active.where(id: ids)
    head_ids = products.not_variant.ids
    variants = products.variant.where.not(parent_id: head_ids).includes(:price_unit).order(:id).group_by(&:parent_id)
    families(active_heads.where(id: head_ids + variants.keys)).map { |head, all| [head, variants.fetch(head.id, all)] }
  end

  private

  def active
    ai_agent.products.where(archived_at: nil)
  end
end
