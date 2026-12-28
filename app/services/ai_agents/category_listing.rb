# The product list by category a reply gets when the latest customer message names one of the agent's categories (#322),
# so a question about a whole category ("ada layanan apa saja?") gets every active product of it, not only those that
# happen to rank within the Context Limit of the knowledge search (see AiAgents::KnowledgeRetriever).
#
# A category is named when the words of one part of its name appear in the message in that order, whatever their case,
# with the word forms of keyword search ("olinya" names "Oli", see AiAgent::KnowledgeChunk::TEXT_SEARCH_CONFIG); no model is
# asked. A name is split into parts at NAME_SEPARATORS (#448), so "Oli & Pelumas" is named by "oli", by "pelumas", or by
# both, while a name without them, such as "Suku Cadang", is one part named only by its whole words in that order.
# A category without an effectively active product gets no list.
#
# The list is rendered from the products as they are now, like the product hits of the search, so a new product, a renamed
# category, or a changed price shows at once, before the knowledge is indexed again. Categories and their products follow
# their names. Each product is a line with its price, a variable product with each of its active variants and their prices,
# up to MAX_PRODUCTS products in all, and each category says how many of its products are not listed.
class AiAgents::CategoryListing
  # The most products one list names, so a large category costs a bounded number of prompt tokens (#322).
  MAX_PRODUCTS = 30
  HEADING = 'Product list by category:'.freeze
  # Follows the knowledge of a reply whose knowledge has the list (see .instructions); without one the prompt stays as it was.
  INSTRUCTIONS = <<~TEXT.freeze
    The knowledge has a product list by category for a category the customer named. When the customer asks what that
    category has, name its products from the list. When the list says that more products are not listed, say that there
    are more and offer to narrow the choice down, and never name a product that is not in the knowledge.
  TEXT
  # A PostgreSQL regular expression, matched regardless of case: &, /, a comma, +, and the whole words "dan" and "and"
  # (\m and \M are word boundaries), with the spaces around them. The empty parts a separator leaves at either end of a
  # name, or a name of separators only, name no category.
  NAME_SEPARATORS = '\s*(?:[&/,+]|\m(?:dan|and)\M)\s*'.freeze
  NAMED = "EXISTS (SELECT 1 FROM regexp_split_to_table(name, :separators, 'i') AS part WHERE part <> '' AND " \
          "to_tsvector('#{AiAgent::KnowledgeChunk::TEXT_SEARCH_CONFIG}', :query) @@ " \
          "phraseto_tsquery('#{AiAgent::KnowledgeChunk::TEXT_SEARCH_CONFIG}', part))".freeze

  # categories: the AiAgent::ProductOption categories the list has. chunk: an unsaved knowledge chunk with its text.
  Result = Data.define(:categories, :chunk)

  pattr_initialize [:ai_agent!, :query!]

  # The rules for the list of an AiAgents::KnowledgeRetriever::Result, nil for one without it.
  def self.instructions(retrieval)
    INSTRUCTIONS if retrieval.category_list?
  end

  # nil when the query names no category with an effectively active product.
  def perform
    return if named_categories.empty?

    counts = products.where(category: named_categories).group(:category_id).count
    return if counts.empty?

    categories = named_categories.select { |category| counts.key?(category.id) }
    chunk = AiAgent::KnowledgeChunk.new(account_id: ai_agent.account_id, ai_agent_id: ai_agent.id, chunkable_type: AiAgent::ProductOption.name,
                                        content: text(categories, counts))
    Result.new(categories: categories, chunk: chunk)
  end

  private

  def named_categories
    @named_categories ||= ai_agent.product_options.where(kind: 'category').where(NAMED, query: query, separators: NAME_SEPARATORS)
                                  .order(:name, :id).to_a
  end

  # Variants have no category of their own: they belong to the category of their variable product.
  def products
    ai_agent.products.not_variant.effectively_active
  end

  # counts: the number of active products of each category, by id.
  def text(categories, counts)
    listed = products.in_order_of(:category_id, categories.map(&:id)).order(:name, :id).limit(MAX_PRODUCTS)
                     .includes(:price_unit, variants: :price_unit).group_by(&:category_id)
    [HEADING, *categories.map { |category| category_text(category, counts[category.id], listed.fetch(category.id, [])) }].join("\n")
  end

  def category_text(category, count, products)
    listed = products.size == count ? 'all listed' : "#{products.size} listed, #{count - products.size} not listed"
    ["Category: #{category.name} (#{count} active #{'product'.pluralize(count)}, #{listed})", *products.map { |product| product_line(product) }]
      .join("\n")
  end

  def product_line(product)
    return "- #{product.name} (price: #{AiAgents::KnowledgeIndexer.price_text(product)})" unless product.variable?

    variants = product.variants.reject(&:archived_at?).map do |variant|
      "#{variant.variant_name}, price: #{AiAgents::KnowledgeIndexer.price_text(variant)}"
    end
    "- #{product.name} (variants: #{variants.join('; ')})"
  end
end
