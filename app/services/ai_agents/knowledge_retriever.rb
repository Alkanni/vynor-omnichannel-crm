# Finds the knowledge chunks an AI Agent sends to the model for a conversation, up to its Context Limit (see
# AiAgent::KnowledgeChunk.searchable for the chunks compared). With an embedding model the search is hybrid: the nearest
# chunks by embedding and the chunks sharing the most words with the question are combined with Reciprocal Rank Fusion,
# so vector search finds what means the same and keywords find exact names and numbers. Without one only the words count.
# A search for a reply (for_reply) whose query embedding fails or takes longer than QUERY_EMBEDDING_TIMEOUT is done by its
# words only, on the same chunks, so the reply is still made instead of handed off (#303); the Retrieval Test waits as
# long as RubyLLM does and reports the error instead. Chunks that are not relevant enough are left out of their list:
# those sharing no word with the question, and those farther than AI_AGENT_EMBEDDING_MAX_DISTANCE when it is set. No
# chunk at all means the model answers without knowledge.
# With a Context Expansion Radius the chunks next to the matches are sent too (see AiAgents::ContextExpansion).
#
# A promotion is searched only on the days it is active in the agent's timezone and while it has no linked products or
# at least one effectively active linked product, regardless of when its chunk was indexed (see AiAgent::Promotion).
# A reply gets at most one: only the best ranked promotion stays, and the places of the others
# go to the chunks after them. Once the conversation session mentioned AiAgent::Promotion::SESSION_LIMIT promotions, only
# those are searched (see AiAgent::Promotion.mentionable).
#
# A product chunk is searched while its product exists, and the content of one that is found is rendered from the product
# as it is now (in memory, the chunk is not saved): its embedding and stored text only match it, so the price and stock the
# model, the reply check, the Retrieval Test, and the request log get are current even before the product is indexed again
# or when that failed. A renamed product is found by its new name once it is indexed again.
#
# Only the latest customer message is searched (#300): earlier messages and agent replies stay out of the search, because
# with them the results leaned toward the earlier topic. The model still gets the whole history, but a follow-up that
# leaves out its subject ("How much for 4?") finds only what its own words match.
#
# When that message names a product category, the product list by category (see AiAgents::CategoryListing) is the last
# hit, and it takes one of the Context Limit places, so the search finds one chunk fewer (#322). It is found even before
# any chunk is indexed.
class AiAgents::KnowledgeRetriever
  MAX_QUERY_CHARACTERS = 4_000

  # How long, in seconds, a reply waits for the embedding of the customer message. It is sent once, without retries, so
  # the reply never waits longer (#303).
  QUERY_EMBEDDING_TIMEOUT = 5

  # Each list takes this many chunks, or the Context Limit when it is higher, and only the top context_limit chunks of the
  # fused ranking reach the model, so a lower limit sends less without changing the ranking. Smaller lists ranked some
  # answers lower in evals/ai-agent (#103).
  CANDIDATES = 40

  # Fusion settings, chosen with evals/ai-agent on lists of CANDIDATES: k evens out how much a top rank counts against a
  # lower one, and keywords count half as much as embeddings because they match on any shared word, however common.
  RRF_K = 20
  KEYWORD_WEIGHT = 0.5

  # rank starts at 1 and orders the chunks in the prompt. score is the RRF score: higher is closer, and it says nothing
  # about relevance on its own. A chunk sent as the neighbor of a match (see AiAgents::ContextExpansion) has no score, and
  # neighbor_of is the rank of that match. The product list by category has no score either, and categories are the
  # categories it lists; nil for every other hit.
  Hit = Data.define(:chunk, :rank, :score, :neighbor_of, :categories) do
    def initialize(chunk:, rank:, score:, neighbor_of: nil, categories: nil)
      super
    end
  end
  # mode: 'hybrid' with an embedding model, 'keyword' without one, and 'keyword_fallback' when the query embedding of the
  # reply failed or was late. queries: the latest customer message, none when it is blank. offer_rank is the rank of
  # the promotion a reply offers, the last of the hits, when there is one (see AiAgents::PromotionPrompt).
  Result = Data.define(:mode, :embedding_model, :queries, :hits, :offer_rank) do
    def initialize(mode:, embedding_model:, queries:, hits:, offer_rank: nil)
      super
    end

    # The hit of the one promotion of the prompt, in the knowledge or as the offer, else nil.
    def promotion_hit = hits.find { |hit| hit.chunk.chunkable_type == AiAgent::Promotion.name }

    def offer = (hits.find { |hit| hit.rank == offer_rank } if offer_rank)

    # Whether the hits have the product list by category (see AiAgents::CategoryListing).
    def category_list? = hits.any?(&:categories)

    # The hit the search scored highest, else nil. Neighbors of the matches have no score (see AiAgents::ContextExpansion).
    def best_match = hits.select(&:score).max_by(&:score)

    # The hits of the <knowledge> block: all but the offer.
    def knowledge_hits = hits.reject { |hit| hit.rank == offer_rank }

    # Whether the <knowledge> block has a variable product, whose text lists its variants (see AiAgents::KnowledgeIndexer).
    def variable_products?
      knowledge_hits.any? do |hit|
        hit.chunk.chunkable_type == AiAgent::Product.name && hit.chunk.content.include?(AiAgents::KnowledgeIndexer::VARIANTS_HEADING)
      end
    end

    # The promotion a sent reply mentions (see AiAgents::ConversationSession#promotion_ids). A reply of a strict agent
    # (validation, an AiAgents::ReplyValidator::Result) mentions the one it cites, unless it failed the check or is a
    # knowledge gap. Other agents cite nothing, so their reply counts the promotion its prompt had, whether it named it or not.
    def mentioned_promotion_id(validation)
      hit = promotion_hit
      return if hit.nil? || validation&.knowledge_gap?

      hit.chunk.chunkable_id if validation.nil? || validation.sources.include?(hit.rank)
    end
  end

  # The retrieval of a greeting's reply (see AiAgents::ScopeGuard::Result#greeting?), whatever the search that ran alongside
  # the scope check found (see AiAgents::ReplyGenerator): no mode, query, or hit, so its prompt has no knowledge and the
  # reply cites none.
  NOT_SEARCHED = Result.new(mode: nil, embedding_model: nil, queries: [].freeze, hits: [].freeze)

  # messages: { role: :user | :assistant, content: }, oldest first. mentioned_promotion_ids: the promotions the conversation
  # session mentioned (see AiAgents::ConversationSession#promotion_ids); none in the playground and the Retrieval Test.
  # for_reply: true for the search of a reply, which waits at most QUERY_EMBEDDING_TIMEOUT for its query embedding and
  # searches by keywords when it fails or is late.
  pattr_initialize [:ai_agent!, :messages!, :mentioned_promotion_ids, :for_reply]

  def perform
    embedding_model = AiAgents::LlmClient.embedding_model
    @mode = embedding_model ? 'hybrid' : 'keyword'
    queries = search_queries
    found = hits(embedding_model, queries)
    Result.new(mode: @mode, embedding_model: embedding_model, queries: queries, hits: found)
  end

  private

  def search_queries
    latest = messages.reverse_each.find { |message| message[:role] == :user }&.fetch(:content)
    latest.blank? ? [] : [latest.last(MAX_QUERY_CHARACTERS)]
  end

  # The request log gets the search after its embedding step, with the content of each chunk it found (see
  # AiAgents::RequestRecorder).
  def hits(embedding_model, queries)
    return [] if queries.empty?

    chunks = searched_chunks(embedding_model)
    searchable = chunks.exists?
    listing = AiAgents::CategoryListing.new(ai_agent: ai_agent, query: queries.sole).perform
    return [] unless searchable || listing

    vector = query_vector(queries) if embedding_model && searchable
    AiAgents::RequestRecorder.step(:retrieval, { mode: @mode, queries: queries }) do |step|
      with_listing(matched(chunks, queries.sole, vector, listing), listing).tap { |hits| step.output = { hits: hits.map { |hit| logged_hit(hit) } } }
    end
  end

  # The hits of the chunks the search finds, in the places of the Context Limit the product list by category leaves.
  def matched(chunks, query, vector, listing)
    with_current_products(ranked(chunks, query, vector, ai_agent.context_limit - (listing ? 1 : 0)))
  end

  def with_listing(hits, listing)
    listing ? [*hits, Hit.new(chunk: listing.chunk, rank: hits.size + 1, score: nil, categories: listing.categories)] : hits
  end

  # nil for a reply whose embedding failed or was late; the request log keeps the error of the embedding step.
  def query_vector(queries)
    AiAgents::LlmClient.new.embed(queries, input_type: :query, timeout: (QUERY_EMBEDDING_TIMEOUT if for_reply)).sole
  rescue AiAgents::LlmError
    raise unless for_reply

    @mode = 'keyword_fallback'
    nil
  end

  def searched_chunks(embedding_model)
    chunks = ai_agent.knowledge_chunks.searchable(embedding_model)
    promotion = AiAgent::Promotion.name
    product = AiAgent::Product.name
    mentionable = ai_agent.promotions.mentionable(ai_agent.current_date, Array(mentioned_promotion_ids)).select(:id)
    chunks.where.not(chunkable_type: [promotion, product])
          .or(chunks.where(chunkable_type: promotion, chunkable_id: mentionable))
          .or(chunks.where(chunkable_type: product, chunkable_id: ai_agent.products.effectively_active.select(:id)))
  end

  # Sets the content of each product hit to the text of its product now (see AiAgents::KnowledgeIndexer.chunks), and drops
  # the hit of a product archived since the search, so an archived product never reaches the model.
  def with_current_products(hits)
    product_hits = hits.select { |hit| hit.chunk.chunkable_type == AiAgent::Product.name }
    products = current_products(product_hits.map { |hit| hit.chunk.chunkable_id })
    current, inactive = product_hits.partition { |hit| products.key?(hit.chunk.chunkable_id) }
    current.each { |hit| hit.chunk.content = AiAgents::KnowledgeIndexer.chunks(products[hit.chunk.chunkable_id]).sole.text }
    hits - inactive
  end

  # The effectively active products of ids by id, with what their text names.
  def current_products(ids)
    ai_agent.products.effectively_active.includes(:brand, :category, :price_unit, variants: :price_unit).where(id: ids).index_by(&:id)
  end

  # limit: the places of the Context Limit left for the chunks.
  def ranked(chunks, query, vector, limit)
    scored = fused(chunks, query, vector)
    promotions = scored.select { |chunk, _score| chunk.chunkable_type == AiAgent::Promotion.name }
    matches = (scored - promotions.drop(1)).first(limit)
    radius = ai_agent.context_expansion_radius
    return matches.map.with_index(1) { |(chunk, score), rank| Hit.new(chunk: chunk, rank: rank, score: score) } if radius.zero?

    AiAgents::ContextExpansion.new(chunks: chunks, matches: matches, radius: radius, limit: limit).perform
  end

  # distance is the cosine distance of a chunk the embedding search found, nil for the others. The product list by
  # category also names its categories.
  def logged_hit(hit)
    chunk = hit.chunk
    logged = { rank: hit.rank, chunk_id: chunk.id, chunkable_type: chunk.chunkable_type, chunkable_id: chunk.chunkable_id, score: hit.score,
               distance: chunk.attributes['neighbor_distance'], neighbor_of: hit.neighbor_of, content: chunk.content }
    hit.categories ? logged.merge(categories: hit.categories.map(&:name)) : logged
  end

  # A chunk scores weight / (RRF_K + rank) for each list it is in, so one found by both searches ranks above one found
  # by a single search. The vector list goes first so that a chunk it found keeps its distance.
  def fused(chunks, query, vector)
    nearest = vector ? nearest_chunks(chunks, vector).to_a : []
    scores = Hash.new(0.0)
    [[nearest, 1.0], [keyword_matches(chunks, query), KEYWORD_WEIGHT]].each do |list, weight|
      list.each.with_index(1) { |chunk, rank| scores[chunk] += weight / (RRF_K + rank) }
    end
    scores.sort_by { |chunk, score| [-score, chunk.id] }
  end

  def nearest_chunks(chunks, vector)
    nearest = chunks.nearest_neighbors(:embedding, vector, distance: 'cosine').limit(candidates)
    max_distance = AiAgents::LlmClient.embedding_max_distance
    max_distance ? nearest.select { |chunk| chunk.neighbor_distance <= max_distance } : nearest
  end

  def keyword_matches(chunks, query)
    chunks.keyword_ranked(query).limit(candidates).select { |chunk| chunk.keyword_rank.positive? }
  end

  def candidates
    [CANDIDATES, ai_agent.context_limit].max
  end
end
