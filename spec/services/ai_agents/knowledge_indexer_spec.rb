require 'rails_helper'

RSpec.describe AiAgents::KnowledgeIndexer do
  let(:ai_agent) { create(:ai_agent) }
  let(:client) { instance_double(AiAgents::LlmClient) }
  let(:indexer) { described_class.new(ai_agent: ai_agent) }

  before do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
    create(:installation_config, name: 'AI_AGENT_EMBEDDING_MODEL', value: 'text-embedding-3-small')
    allow(AiAgents::LlmClient).to receive(:new).and_return(client)
    allow(client).to receive(:embed) { |texts, **| Array.new(texts.size) { Array.new(1536, 0.1) } }
  end

  it 'indexes ready knowledge sources and products and records the training time' do
    text = create(:ai_agent_knowledge_source, ai_agent: ai_agent)
    qa = create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Paket Detailing', price: 750_000, stock: 3, description: nil)
    create(:ai_agent_knowledge_source, ai_agent: ai_agent, source_type: :website, external_url: 'https://example.com', content: nil)

    indexer.perform

    expect(ai_agent.knowledge_chunks.pluck(:content)).to contain_exactly(
      "#{text.title}\n\n#{text.content}",
      "Q: #{qa.title}\nA: #{qa.content}",
      "Product: Paket Detailing\nPrice: IDR 750000.00\nStock: 3"
    )
    expect(ai_agent.knowledge_chunks.distinct.pluck(:embedding_model)).to eq(['text-embedding-3-small'])
    expect(client).to have_received(:embed).with(["#{text.title}\n\n#{text.content}"], input_type: :passage)
    expect(ai_agent.reload.trained_at).to be_present
  end

  it 'writes brand, category, the price by price type with its unit, stock, and bonus of a product, without its SKU' do
    create(:installation_config, name: 'AI_AGENT_PRODUCT_CURRENCY', value: 'USD')
    shell = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell')
    oil = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli Mesin')
    liter = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
    create(:ai_agent_product, ai_agent: ai_agent, sku: 'OLI-1', name: 'Helix', brand: shell, category: oil, price: 150_000, price_unit: liter,
                              stock: 20, bonus: 'Gratis pasang', description: 'Oli full synthetic')
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Roti Sobek', price: 0, price_type: 'fixed', stock: 0,
                              description: 'Gratis untuk pembeli pertama')
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Paket Servis', price: 500_000, price_type: 'starting_from', price_unit: liter, stock: 5,
                              description: nil)
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Mobil Bekas', price: 90_000_000, price_type: 'negotiable', stock: 1, description: nil)
    create(:ai_agent_product, ai_agent: ai_agent, name: 'Konsultasi', price: nil, price_type: 'contact_for_price', stock: nil, description: nil)

    indexer.perform

    expect(ai_agent.knowledge_chunks.pluck(:content)).to contain_exactly(
      "Product: Helix\nBrand: Shell\nCategory: Oli Mesin\nPrice: USD 150000.00 per Liter\nStock: 20\nBonus: Gratis pasang\n" \
      'Description: Oli full synthetic',
      "Product: Roti Sobek\nPrice: USD 0.00\nStock: 0 (out of stock)\nDescription: Gratis untuk pembeli pertama",
      "Product: Paket Servis\nPrice: starting from USD 500000.00 per Liter\nStock: 5",
      "Product: Mobil Bekas\nPrice: USD 90000000.00, negotiable\nStock: 1",
      "Product: Konsultasi\nPrice: not listed, the customer must confirm it with the staff\nStock: not recorded"
    )
    expect(ai_agent.knowledge_chunks.pluck(:content).join).not_to include('OLI-1', 'PRD-')
  end

  it 'writes a variable product as one chunk with a line of its own price, stock, and bonus per variant, and again when a variant changes' do
    shell = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell')
    oil = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli Mesin')
    liter = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
    product = ai_agent.products.new(product_type: 'variable', sku: 'HX', name: 'Helix Ultra', brand: shell, category: oil,
                                    description: 'Oli mesin full synthetic')
    product.build_variant(sku: 'HX-1L', variant_name: '5W-30 / 1L', price: 150_000, price_unit: liter, stock: 20,
                          bonus: "Gratis pemasangan\nGaransi 1 tahun")
    product.build_variant(variant_name: '5W-30 / 4L', price: 550_000, price_type: 'starting_from', stock: 0)
    product.build_variant(variant_name: '0W-20 / 1L', price_type: 'contact_for_price')
    product.save!

    indexer.perform

    expect(ai_agent.knowledge_chunks.sole).to have_attributes(chunkable: product, content: <<~TEXT.chomp)
      Product: Helix Ultra
      Brand: Shell
      Category: Oli Mesin
      Description: Oli mesin full synthetic
      Variants (each has its own price and stock):
      - 5W-30 / 1L: Price: IDR 150000.00 per Liter; Stock: 20; Bonus: Gratis pemasangan Garansi 1 tahun
      - 5W-30 / 4L: Price: starting from IDR 550000.00; Stock: 0 (out of stock)
      - 0W-20 / 1L: Price: not listed, the customer must confirm it with the staff; Stock: not recorded
    TEXT
    expect(ai_agent.knowledge_chunks.sole.content).not_to include('HX', 'PRD-')

    product.variants.second.update!(stock: 5)
    product.reload.update!(name: 'Helix Ultra Pro')
    indexer.perform

    expect(ai_agent.knowledge_chunks.sole.content).to start_with("Product: Helix Ultra Pro\n")
      .and include('- 5W-30 / 4L: Price: starting from IDR 550000.00; Stock: 5')
  end

  describe 'promotions' do
    # 10:00 on 25 November 2026 in Asia/Jakarta, the default timezone of an AI agent.
    before { travel_to(Time.utc(2026, 11, 25, 3, 0)) }

    def promotion_chunks
      ai_agent.knowledge_chunks.where(chunkable_type: AiAgent::Promotion.name).pluck(:content)
    end

    it 'writes the period, the products, and the details of each promotion that is not archived, as one chunk without a section' do
      products = [create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill'), create(:ai_agent_product, ai_agent: ai_agent, name: 'Oli Mesin')]
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Diskon November', description: 'Stabill Rp80.000', products: products,
                                  starts_on: Date.new(2026, 11, 1), ends_on: Date.new(2026, 11, 30))
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Gratis cuci', description: 'Gratis cuci untuk servis besar')
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Akhir tahun', description: 'Diskon 10%', starts_on: Date.new(2026, 12, 20))
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Oktober', description: 'Sudah lewat', ends_on: Date.new(2026, 11, 24))

      indexer.perform

      expect(promotion_chunks).to contain_exactly(
        "Promotion: Diskon November\nValid: from 1 November 2026 until 30 November 2026\nApplies to: Stabill, Oli Mesin\nDetails: Stabill Rp80.000",
        "Promotion: Gratis cuci\nValid: with no end date\nDetails: Gratis cuci untuk servis besar",
        "Promotion: Akhir tahun\nValid: from 20 December 2026 with no end date\nDetails: Diskon 10%"
      )
      expect(ai_agent.knowledge_chunks.where(chunkable_type: AiAgent::Promotion.name).pluck(:section)).to all(be_nil)
    end

    it 'rewrites a promotion when a product it applies to is renamed or deleted, and removes it once archived' do
      product = create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill')
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Diskon', description: 'Rp80.000', ends_on: Date.new(2026, 11, 25), products: [product])
      indexer.perform

      travel 1.minute
      product.update!(name: 'Stabill Plus')
      indexer.perform
      expect(promotion_chunks).to eq(["Promotion: Diskon\nValid: until 25 November 2026\nApplies to: Stabill Plus\nDetails: Rp80.000"])

      travel 1.minute
      product.destroy!
      indexer.perform
      expect(promotion_chunks).to eq(["Promotion: Diskon\nValid: until 25 November 2026\nDetails: Rp80.000"])

      # 00:00 on 26 November in Asia/Jakarta.
      travel_to(Time.utc(2026, 11, 25, 17, 0))
      indexer.perform
      expect(promotion_chunks).to be_empty
    end

    it 'leaves an archived product out of the products a promotion applies to, and names it again once restored (#238)' do
      products = [create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill'), create(:ai_agent_product, ai_agent: ai_agent, name: 'Oli Mesin')]
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Diskon', description: 'Rp80.000', products: products)
      indexer.perform

      travel 1.minute
      AiAgents::Catalog::Lifecycle.new(products.first).archive!
      indexer.perform
      expect(promotion_chunks).to eq(["Promotion: Diskon\nValid: with no end date\nApplies to: Oli Mesin\nDetails: Rp80.000"])

      travel 1.minute
      AiAgents::Catalog::Lifecycle.new(products.first.reload).restore!
      indexer.perform
      expect(promotion_chunks).to eq(["Promotion: Diskon\nValid: with no end date\nApplies to: Stabill, Oli Mesin\nDetails: Rp80.000"])
    end

    it 'removes a promotion when every linked product is archived and reindexes it when one is restored' do
      oil = create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill')
      filter = create(:ai_agent_product, ai_agent: ai_agent, name: 'Filter Oli')
      promotion = create(:ai_agent_promotion, ai_agent: ai_agent, products: [oil, filter])
      chunks = ai_agent.knowledge_chunks.where(chunkable: promotion)
      indexer.perform
      expect(chunks.sole.content).to include('Applies to: Stabill, Filter Oli')

      travel 1.minute
      AiAgents::Catalog::Lifecycle.new(oil).archive!
      AiAgents::Catalog::Lifecycle.new(filter).archive!
      indexer.perform
      expect(chunks).to be_empty

      travel 1.minute
      AiAgents::Catalog::Lifecycle.new(oil.reload).restore!
      indexer.perform
      expect(chunks.sole.content).to include("Applies to: Stabill\n")
    end
  end

  it 'logs each batch it embedded without the texts, with the request log on' do
    create(:installation_config, name: 'AI_AGENT_REQUEST_LOG_ENABLED', value: 'true')
    allow(AiAgents::LlmClient).to receive(:new).and_call_original
    stub_request(:post, 'https://api.openai.com/v1/embeddings').to_return do |request|
      { status: 200, headers: { 'Content-Type' => 'application/json' },
        body: { data: JSON.parse(request.body)['input'].map { { embedding: Array.new(1536, 0.1) } } }.to_json }
    end
    stub_const('AiAgents::KnowledgeIndexer::EMBEDDING_BATCH_SIZE', 2)
    content = "Pembuka.\n\n# Syarat\n\n#{(['kata'] * 400).join(' ')}\n\n# Biaya\n\nRp10.000"
    text = create(:ai_agent_knowledge_source, ai_agent: ai_agent, content: content)

    indexer.perform

    log = AiAgent::RequestLog.sole
    expect(log).to have_attributes(source: 'indexing', status: 'ok', conversation_id: nil, input: { 'embedding_model' => 'text-embedding-3-small' })
    expect(log.steps.map { |step| step.slice('step', 'input', 'output', 'model') }).to eq(
      [[2, 2], [2, 2]].map do |chunks, vectors|
        { 'step' => 'embedding', 'input' => { 'chunkable_type' => 'AiAgent::KnowledgeSource', 'chunkable_id' => text.id, 'chunks' => chunks },
          'output' => { 'vectors' => vectors, 'dimensions' => 1536 }, 'model' => 'text-embedding-3-small' }
      end
    )
    expect(log.attributes.to_json).not_to include('Pembuka', 'Rp10.000')
  end

  it 'leaves out archived products and the archived variants of a variable product, and writes them again once restored (#238)' do
    simple = create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill', price: 80_000, stock: 2, description: nil)
    variable = create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Helix', description: nil, variant_names: %w[1L 4L])
    indexer.perform
    expect(ai_agent.knowledge_chunks.count).to eq(2)

    travel 1.minute
    AiAgents::Catalog::Lifecycle.new(simple).archive!
    AiAgents::Catalog::Lifecycle.new(variable.variants.second).archive!
    indexer.perform
    expect(ai_agent.knowledge_chunks.pluck(:chunkable_id, :content)).to eq(
      [[variable.id, "Product: Helix\nVariants (each has its own price and stock):\n- 1L: Price: IDR 150000.00; Stock: 10"]]
    )

    travel 1.minute
    AiAgents::Catalog::Lifecycle.new(variable.reload).archive!
    indexer.perform
    expect(ai_agent.knowledge_chunks).to be_empty

    travel 1.minute
    AiAgents::Catalog::Lifecycle.new(variable.reload).restore!
    AiAgents::Catalog::Lifecycle.new(simple.reload).restore!
    indexer.perform
    expect(ai_agent.knowledge_chunks.order(:chunkable_id).pluck(:content)).to eq(
      ["Product: Stabill\nPrice: IDR 80000.00\nStock: 2",
       "Product: Helix\nVariants (each has its own price and stock):\n- 1L: Price: IDR 150000.00; Stock: 10"]
    )
  end

  it 'stores the section of each chunk of a text source, and none for a Q&A entry or a product' do
    content = "Pembuka.\n\n# Syarat\n\n#{(['kata'] * 400).join(' ')}\n\n# Biaya\n\nRp10.000"
    text = create(:ai_agent_knowledge_source, ai_agent: ai_agent, content: content)
    create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
    create(:ai_agent_product, ai_agent: ai_agent)

    indexer.perform

    expect(ai_agent.knowledge_chunks.where(chunkable: text).order(:id).pluck(:section)).to eq([0, 1, 1, 2])
    expect(ai_agent.knowledge_chunks.where.not(chunkable: text).pluck(:section)).to eq([nil, nil])
  end

  it 'embeds chunks again when the embedding model changes, whatever its vector size' do
    create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
    indexer.perform

    InstallationConfig.find_by(name: 'AI_AGENT_EMBEDDING_MODEL').update!(value: 'nvidia/nvidia/nemotron-3-embed-1b')
    allow(client).to receive(:embed) { |texts, **| Array.new(texts.size) { Array.new(2048, 0.2) } }
    indexer.perform

    chunk = ai_agent.knowledge_chunks.sole
    expect(chunk.embedding_model).to eq('nvidia/nvidia/nemotron-3-embed-1b')
    expect(chunk.embedding.size).to eq(2048)
  end

  it 'embeds only records that changed since the last run and drops deleted ones' do
    text = create(:ai_agent_knowledge_source, ai_agent: ai_agent)
    qa = create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
    indexer.perform

    text.update!(content: 'Buka setiap hari pukul 08.00 - 17.00.')
    qa.destroy!
    indexer.perform

    expect(client).to have_received(:embed).exactly(3).times
    expect(ai_agent.knowledge_chunks.pluck(:content)).to eq(["#{text.title}\n\nBuka setiap hari pukul 08.00 - 17.00."])
  end

  it 'leaves out sources that are re-syncing' do
    source = create(:ai_agent_knowledge_source, ai_agent: ai_agent, source_type: :website, external_url: 'https://example.com',
                                                content: 'Old page', status: :ready)
    indexer.perform
    source.update!(status: :pending)

    indexer.perform

    expect(ai_agent.knowledge_chunks).to be_empty
  end

  it 'only removes stale chunks when the API key is not configured' do
    qa = create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
    indexer.perform
    InstallationConfig.find_by(name: 'CAPTAIN_OPEN_AI_API_KEY').destroy!
    ai_agent.update_column(:trained_at, nil) # rubocop:disable Rails/SkipsModelValidations
    qa.destroy!
    create(:ai_agent_knowledge_source, ai_agent: ai_agent)

    indexer.perform

    expect(ai_agent.knowledge_chunks).to be_empty
    expect(client).to have_received(:embed).once
    expect(ai_agent.reload).to have_attributes(trained_at: nil, training_error: I18n.t('ai_agents.llm.errors.not_configured'),
                                               training_failed_at: be_present)
  end

  it 'records why the embedding request failed and raises it again so the job retries' do
    create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
    allow(client).to receive(:embed).and_raise(AiAgents::LlmError, 'The AI model request failed (TimeoutError)')

    expect { indexer.perform }.to raise_error(AiAgents::LlmError)
    expect(ai_agent.reload).to have_attributes(trained_at: nil, training_error: 'The AI model request failed (TimeoutError)',
                                               training_failed_at: be_present)
  end

  it 'clears the recorded error once a run completes' do
    ai_agent.update!(training_error: 'The AI model request failed (TimeoutError)', training_failed_at: 1.hour.ago)
    create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)

    indexer.perform

    expect(ai_agent.reload).to have_attributes(trained_at: be_present, training_error: nil, training_failed_at: nil)
  end

  context 'without an embedding model' do
    before { InstallationConfig.find_by(name: 'AI_AGENT_EMBEDDING_MODEL').update!(value: '') }

    it 'stores the chunks without embeddings for keyword search, even without an API key' do
      InstallationConfig.find_by(name: 'CAPTAIN_OPEN_AI_API_KEY').destroy!
      qa = create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)

      indexer.perform

      expect(ai_agent.knowledge_chunks.pluck(:content, :embedding)).to eq([["Q: #{qa.title}\nA: #{qa.content}", nil]])
      expect(client).not_to have_received(:embed)
      expect(ai_agent.reload.trained_at).to be_present
    end

    it 'embeds those chunks once an embedding model is set' do
      create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
      indexer.perform

      InstallationConfig.find_by(name: 'AI_AGENT_EMBEDDING_MODEL').update!(value: 'text-embedding-3-small')
      indexer.perform

      expect(client).to have_received(:embed).once
      expect(ai_agent.knowledge_chunks.sole.embedding).to eq(Array.new(1536, 0.1))
    end
  end
end
