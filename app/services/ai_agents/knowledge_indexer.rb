# Brings an agent's knowledge chunks in line with its ready knowledge sources, active simple and variable products (an
# active variant is part of the chunk of its variable product), and nonexpired promotions with no linked products or at
# least one effectively active linked product. Ineligible chunks go on the next run (see AiAgents::KnowledgeRetriever for
# the promotions and products searched).
# Records are re-embedded only when their updated_at differs from the version stored on their chunks,
# and a source that is re-syncing or failed is left out until it is ready again. Chunks record the embedding
# model they were embedded with; without an embedding model they are stored without vectors for keyword search.
# A run that cannot embed records why on the agent for the Knowledge page (a request error is raised again so the job
# retries); the next complete run clears it. Each chunk keeps the section of its source it came from (see
# AiAgents::KnowledgeRetriever for how its neighbors in that section are sent with it).
class AiAgents::KnowledgeIndexer
  EMBEDDING_BATCH_SIZE = 100
  VARIANTS_HEADING = 'Variants (each has its own price and stock):'.freeze
  # The rule a reply gets when its knowledge has a variable product (see AiAgents::ReplyGenerator); without one the prompt
  # stays as it was.
  VARIANT_INSTRUCTIONS = <<~TEXT.freeze
    A product listed with variants has its own price and stock for each variant. When the customer has not said which
    variant they mean, ask which one or name the variants; never give a variant the price, stock, or bonus of another.
  TEXT

  pattr_initialize [:ai_agent!]

  # The AiAgents::TextChunker::Chunk of each chunk of a record in document order, its text opening with the record's title.
  # A product, promotion, or Q&A is one chunk without a section.
  def self.chunks(record)
    return [AiAgents::TextChunker::Chunk.new(section: nil, text: product_text(record))] if record.is_a?(AiAgent::Product)
    return [AiAgents::TextChunker::Chunk.new(section: nil, text: promotion_text(record))] if record.is_a?(AiAgent::Promotion)
    return [AiAgents::TextChunker::Chunk.new(section: nil, text: "Q: #{record.title}\nA: #{record.content}")] if record.qa?

    AiAgents::TextChunker.split(record.content).map { |chunk| chunk.with(text: "#{record.title}\n\n#{chunk.text}") }
  end

  # The text the model reads about a product, also rendered from the product when a reply finds its chunk (see
  # AiAgents::KnowledgeRetriever). Blank fields are left out, except stock, whose blank means it is not recorded; the SKU
  # is internal and stays out. A variable product lists its active variants, one line each with its own price, stock, and
  # bonus.
  def self.product_text(product)
    return variable_product_text(product) if product.variable?

    [
      "Product: #{product.name}",
      ("Brand: #{product.brand.name}" if product.brand),
      ("Category: #{product.category.name}" if product.category),
      product_price(product),
      "Stock: #{product_stock(product)}",
      ("Bonus: #{product.bonus}" if product.bonus.present?),
      ("Description: #{product.description}" if product.description.present?)
    ].compact.join("\n")
  end
  private_class_method :product_text

  def self.variable_product_text(product)
    variants = product.variants.reject(&:archived_at?).map do |variant|
      details = [product_price(variant), "Stock: #{product_stock(variant)}", ("Bonus: #{variant.bonus.squish}" if variant.bonus.present?)]
      "- #{variant.variant_name}: #{details.compact.join('; ')}"
    end
    [
      "Product: #{product.name}",
      ("Brand: #{product.brand.name}" if product.brand),
      ("Category: #{product.category.name}" if product.category),
      ("Description: #{product.description}" if product.description.present?),
      VARIANTS_HEADING,
      *variants
    ].compact.join("\n")
  end
  private_class_method :variable_product_text

  def self.product_price(product)
    "Price: #{price_text(product)}"
  end
  private_class_method :product_price

  # The price of a simple product or a variant as the model reads it, also in the product list by category of a reply (see
  # AiAgents::CategoryListing).
  def self.price_text(product)
    return 'not listed, the customer must confirm it with the staff' if product.contact_for_price?

    price = "#{AiAgent::Product.currency} #{format('%.2f', product.price)}"
    price += " per #{product.price_unit.name}" if product.price_unit
    case product.price_type
    when 'starting_from' then "starting from #{price}"
    when 'negotiable' then "#{price}, negotiable"
    else price
    end
  end

  def self.product_stock(product)
    return 'not recorded' if product.stock.nil?

    product.stock.zero? ? '0 (out of stock)' : product.stock.to_s
  end
  private_class_method :product_stock

  # The dates are written like the current date in the prompt (see AiAgents::ReplyGenerator), so the reply check finds
  # their numbers in the chunk.
  def self.promotion_text(promotion)
    from = "from #{promotion.starts_on.strftime('%-d %B %Y')} " if promotion.starts_on
    to = promotion.ends_on ? "until #{promotion.ends_on.strftime('%-d %B %Y')}" : 'with no end date'
    product_names = promotion.products.effectively_active.order(:id).pluck(:name)
    [
      "Promotion: #{promotion.title}",
      "Valid: #{from}#{to}",
      ("Applies to: #{product_names.join(', ')}" if product_names.any?),
      "Details: #{promotion.description}"
    ].compact.join("\n")
  end
  private_class_method :promotion_text

  # The request log of the run has a step for each batch it embedded, without the texts, which the chunks keep (see
  # AiAgents::RequestRecorder).
  def perform
    @embedding_model = AiAgents::LlmClient.embedding_model
    AiAgents::RequestRecorder.record(ai_agent: ai_agent, source: :indexing, input: { embedding_model: @embedding_model }) { train }
  end

  private

  def train
    indexable = indexable_versions
    remove_stale_chunks(indexable)
    return record_failure(I18n.t('ai_agents.llm.errors.not_configured')) if @embedding_model && AiAgents::LlmClient.embedding_api_key.blank?

    index_changed_records(indexable)
    ai_agent.update_columns(trained_at: Time.current, training_error: nil, training_failed_at: nil) # rubocop:disable Rails/SkipsModelValidations
  rescue AiAgents::LlmError => e
    record_failure(e.message)
    raise
  end

  def index_changed_records(indexable)
    indexed = indexed_chunks.group(:chunkable_type, :chunkable_id).maximum(:chunkable_updated_at)
    indexable.each do |klass, versions|
      changed_ids = versions.reject { |id, version| indexed[[klass.name, id]] == version }.keys
      klass.where(id: changed_ids).find_each { |record| index(record) }
    end
  end

  def record_failure(message)
    ai_agent.update_columns(training_error: message, training_failed_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
  end

  def indexable_versions
    {
      AiAgent::KnowledgeSource => ai_agent.knowledge_sources.ready.where.not(content: [nil, '']).pluck(:id, :updated_at).to_h,
      AiAgent::Product => ai_agent.products.not_variant.effectively_active.pluck(:id, :updated_at).to_h,
      AiAgent::Promotion => ai_agent.promotions.with_eligible_products.where.not(id: ai_agent.promotions.status_on('archived', ai_agent.current_date))
                                    .pluck(:id, :updated_at).to_h
    }
  end

  def remove_stale_chunks(indexable)
    indexable.each do |klass, versions|
      ai_agent.knowledge_chunks.where(chunkable_type: klass.name).where.not(chunkable_id: versions.keys).delete_all
    end
  end

  # Chunks stored for keyword search or embedded with another model are embedded again with the current one.
  def indexed_chunks
    @embedding_model ? ai_agent.knowledge_chunks.where(embedding_model: @embedding_model) : ai_agent.knowledge_chunks
  end

  def index(record)
    version = record.updated_at
    chunks = self.class.chunks(record)
    texts = chunks.map(&:text)
    embeddings = @embedding_model ? texts.each_slice(EMBEDDING_BATCH_SIZE).flat_map { |batch| embed(record, batch) } : []

    record.with_lock do
      # The record changed while it was being embedded; the job queued by that change indexes it.
      next unless record.updated_at == version

      ai_agent.knowledge_chunks.where(chunkable: record).delete_all
      chunks.zip(embeddings).each do |chunk, embedding|
        AiAgent::KnowledgeChunk.create!(account_id: ai_agent.account_id, ai_agent: ai_agent, chunkable: record, chunkable_updated_at: version,
                                        content: chunk.text, section: chunk.section, embedding: embedding, embedding_model: @embedding_model)
      end
    end
  end

  # The step of the batch holds the embedding step of the client, so its texts stay out of the log.
  def embed(record, batch)
    input = { chunkable_type: record.class.name, chunkable_id: record.id, chunks: batch.size }
    AiAgents::RequestRecorder.step(:embedding, input, model: @embedding_model) do |step|
      client.embed(batch, input_type: :passage).tap { |vectors| step.output = { vectors: vectors.size, dimensions: vectors.first&.size } }
    end
  end

  def client
    @client ||= AiAgents::LlmClient.new
  end
end
