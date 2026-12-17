require 'rails_helper'

RSpec.describe AiAgents::KnowledgeRetriever do
  let(:ai_agent) { create(:ai_agent, context_limit: 2) }
  let(:source) { create(:ai_agent_knowledge_source, ai_agent: ai_agent) }
  let(:query_vector) { Array.new(1536) { |index| index.zero? ? 1.0 : 0.0 } }
  let(:close_vector) { Array.new(1536) { |index| index < 2 ? 1.0 : 0.0 } }
  let(:far_vector) { Array.new(1536) { |index| index == 2 ? 1.0 : 0.0 } }
  let(:embedding_requests) { [] }

  def create_chunk(content, embedding: nil, embedding_model: nil, section: nil, chunkable: source)
    ai_agent.knowledge_chunks.create!(account: ai_agent.account, chunkable: chunkable, chunkable_updated_at: chunkable.updated_at,
                                      content: content, embedding: embedding, embedding_model: embedding_model, section: section)
  end

  before do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
    stub_request(:post, 'https://api.openai.com/v1/embeddings').to_return do |request|
      body = JSON.parse(request.body)
      embedding_requests << body
      { status: 200, headers: { 'Content-Type' => 'application/json' }, body: { data: body['input'].map { { embedding: query_vector } } }.to_json }
    end
  end

  context 'with an embedding model' do
    before { create(:installation_config, name: 'AI_AGENT_EMBEDDING_MODEL', value: 'text-embedding-3-small') }

    it 'fuses the nearest chunks of the current embedding model and the keyword matches, one hit per chunk up to the context limit' do
      ai_agent.update!(context_limit: 3)
      create_chunk('Jam buka lama', embedding: query_vector, embedding_model: 'old-model')
      farthest = create_chunk('Jam buka setiap hari', embedding: far_vector, embedding_model: 'text-embedding-3-small')
      closest = create_chunk('Alamat toko', embedding: query_vector, embedding_model: 'text-embedding-3-small')
      both = create_chunk('Jam operasional', embedding: close_vector, embedding_model: 'text-embedding-3-small')
      create_chunk('Harga cuci', embedding: Array.new(1536) { |index| index < 3 ? 1.0 : 0.0 }, embedding_model: 'text-embedding-3-small')

      result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform

      expect(result).to have_attributes(mode: 'hybrid', embedding_model: 'text-embedding-3-small')
      # The lists hold more chunks than the context limit, so the farthest chunk counts its fourth place by embedding too.
      expect(result.hits.map { |hit| [hit.chunk, hit.rank] }).to eq([[both, 1], [farthest, 2], [closest, 3]])
      expect(result.hits.map(&:score)).to match([be_within(1e-9).of(1.5 / 22), be_within(1e-9).of((1 / 24.0) + (0.5 / 21)),
                                                 be_within(1e-9).of(1 / 21.0)])
      expect(embedding_requests.sole['input']).to eq(['query: Jam buka?'])
    end

    it 'takes as many chunks per list as the context limit when it is above the candidates' do
      stub_const("#{described_class}::CANDIDATES", 1)
      closest = create_chunk('Alamat toko', embedding: query_vector, embedding_model: 'text-embedding-3-small')
      next_closest = create_chunk('Harga cuci', embedding: close_vector, embedding_model: 'text-embedding-3-small')
      create_chunk('Jam buka', embedding: far_vector, embedding_model: 'text-embedding-3-small')

      result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform

      expect(result.hits.map(&:chunk)).to eq([closest, next_closest])
    end

    it 'leaves out chunks farther than the max embedding distance unless they share a word with the query' do
      create(:installation_config, name: 'AI_AGENT_EMBEDDING_MAX_DISTANCE', value: '0.5')
      keyword_match = create_chunk('Jam buka', embedding: far_vector, embedding_model: 'text-embedding-3-small')
      closest = create_chunk('Alamat toko', embedding: query_vector, embedding_model: 'text-embedding-3-small')
      create_chunk('Harga cuci', embedding: far_vector, embedding_model: 'text-embedding-3-small')

      result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform

      expect(result.hits.map { |hit| [hit.chunk, hit.rank] }).to eq([[closest, 1], [keyword_match, 2]])
    end

    it 'returns no chunks when none is within the max embedding distance or shares a word with the query' do
      create(:installation_config, name: 'AI_AGENT_EMBEDDING_MAX_DISTANCE', value: '0.5')
      create_chunk('Alamat toko', embedding: far_vector, embedding_model: 'text-embedding-3-small')

      expect(described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform.hits).to be_empty
    end

    it 'embeds and scores only the latest customer message of a follow-up' do
      chunk = create_chunk('Alamat toko', embedding: query_vector, embedding_model: 'text-embedding-3-small')
      messages = [{ role: :user, content: 'Ada Roti Keju?' }, { role: :assistant, content: 'Ada.' }, { role: :user, content: 'Kalau beli 4?' }]

      result = described_class.new(ai_agent: ai_agent, messages: messages).perform

      expect(embedding_requests.sole['input']).to eq(['query: Kalau beli 4?'])
      expect(result.hits.sole).to have_attributes(chunk: chunk, rank: 1, score: be_within(1e-9).of(1 / 21.0))
    end

    it 'searches the same chunks of a reply by keywords when its query embedding fails or is late, and says so in its mode and the request log' do
      create(:installation_config, name: 'AI_AGENT_REQUEST_LOG_ENABLED', value: 'true')
      stub_request(:post, 'https://api.openai.com/v1/embeddings').to_timeout
      create_chunk('Jam buka lama', embedding: query_vector, embedding_model: 'old-model')
      match = create_chunk('Jam buka setiap hari', embedding: far_vector, embedding_model: 'text-embedding-3-small')
      create_chunk('Alamat toko', embedding: query_vector, embedding_model: 'text-embedding-3-small')

      result = AiAgents::RequestRecorder.record(ai_agent: ai_agent, source: :playground, input: {}) do
        described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }], for_reply: true).perform
      end

      expect(result).to have_attributes(mode: 'keyword_fallback', embedding_model: 'text-embedding-3-small')
      expect(result.hits.map { |hit| [hit.chunk, hit.rank] }).to eq([[match, 1]])
      log = AiAgent::RequestLog.sole
      expect(log.status).to eq('ok')
      expect(log.steps.map { |step| step.slice('step', 'error_class') })
        .to eq([{ 'step' => 'embedding', 'error_class' => 'AiAgents::LlmError' }, { 'step' => 'retrieval', 'error_class' => nil }])
      expect(log.steps.last['input']).to eq('mode' => 'keyword_fallback', 'queries' => ['Jam buka?'])
    end

    context 'when the embedding endpoint does not answer' do
      let(:server) { TCPServer.new('127.0.0.1', 0) }

      before { create(:installation_config, name: 'AI_AGENT_EMBEDDING_ENDPOINT', value: "http://127.0.0.1:#{server.addr[1]}") }

      after { server.close }

      it 'waits at most QUERY_EMBEDDING_TIMEOUT for the query embedding of a reply, then searches by keywords' do
        stub_const("#{described_class}::QUERY_EMBEDDING_TIMEOUT", 1)
        match = create_chunk('Jam buka setiap hari', embedding: far_vector, embedding_model: 'text-embedding-3-small')
        started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

        result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }], for_reply: true).perform

        expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at).to be_between(1, 1.9)
        expect(result).to have_attributes(mode: 'keyword_fallback', hits: [have_attributes(chunk: match, rank: 1)])
      end
    end

    it 'raises the error of a failed query embedding of a search that is not for a reply, as for the Retrieval Test' do
      stub_request(:post, 'https://api.openai.com/v1/embeddings').to_timeout
      create_chunk('Jam buka setiap hari', embedding: far_vector, embedding_model: 'text-embedding-3-small')

      expect { described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform }
        .to raise_error(AiAgents::LlmError)
    end

    it 'does not embed the query when no chunk uses the current embedding model' do
      create_chunk('Model lama', embedding: query_vector, embedding_model: 'old-model')

      expect(described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform.hits).to be_empty
      expect(embedding_requests).to be_empty
    end

    it 'searches only active promotions and keeps the best ranked one, giving the places of the others to the next chunks' do
      travel_to(Time.utc(2026, 11, 25, 3, 0))
      ai_agent.update!(context_limit: 3)
      model = 'text-embedding-3-small'
      archived = create(:ai_agent_promotion, ai_agent: ai_agent, ends_on: Date.new(2026, 11, 24))
      create_chunk('Diskon lama', embedding: query_vector, embedding_model: model, chunkable: archived)
      best = create_chunk('Diskon oli', embedding: query_vector, embedding_model: model, chunkable: create(:ai_agent_promotion, ai_agent: ai_agent))
      create_chunk('Diskon ban', embedding: close_vector, embedding_model: model, chunkable: create(:ai_agent_promotion, ai_agent: ai_agent))
      knowledge = [create_chunk('Alamat toko', embedding: close_vector, embedding_model: model),
                   create_chunk('Harga cuci', embedding: far_vector, embedding_model: model)]

      hits = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform.hits

      expect(hits.map(&:chunk)).to eq([best, *knowledge])
    end
  end

  context 'without an embedding model' do
    it 'ranks chunks by the words they share with the query' do
      partial = create_chunk('Harga detailing mobil')
      create_chunk('Jam buka setiap hari')
      full = create_chunk('Harga detailing interior Rp750.000')
      create_chunk('Harga cuci')

      result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'harga detailing interior' }]).perform

      expect(result).to have_attributes(mode: 'keyword', embedding_model: nil)
      expect(result.hits.map { |hit| [hit.chunk, hit.rank] }).to eq([[full, 1], [partial, 2]])
      expect(result.hits.map(&:score)).to all(be > 0)
      expect(result.hits.first.score).to be > result.hits.last.score
      expect(embedding_requests).to be_empty
    end

    it 'matches Indonesian word forms' do
      match = create_chunk('Pemesanan dibuat 3 hari sebelumnya')
      create_chunk('Jam buka setiap hari')

      expect(described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'pesan' }]).perform.hits.map(&:chunk)).to eq([match])
    end

    it 'leaves out chunks that share no word with the query' do
      match = create_chunk('Harga detailing mobil')
      create_chunk('Jam buka setiap hari')

      expect(described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'harga cuci' }]).perform.hits.map(&:chunk)).to eq([match])
    end
  end

  describe 'products' do
    let(:messages) { [{ role: :user, content: 'harga roti sobek' }] }
    let(:product) do
      create(:ai_agent_product, ai_agent: ai_agent, name: 'Roti Sobek', price: 25_000, stock: 12, description: nil,
                                brand: create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Vynor'))
    end

    it 'sends a product as it is now, whatever its chunk holds, without changing the chunk' do
      chunk = create_chunk("Product: Roti Sobek\nPrice: IDR 20000.00\nStock: 12", chunkable: product)
      product.update!(price: 27_000)
      product.brand.update!(name: 'Vynor Bakery')

      hits = described_class.new(ai_agent: ai_agent, messages: messages).perform.hits

      expect(hits.map { |hit| [hit.chunk.id, hit.chunk.content] })
        .to eq([[chunk.id, "Product: Roti Sobek\nBrand: Vynor Bakery\nPrice: IDR 27000.00\nStock: 12"]])
      expect(chunk.reload.content).to eq("Product: Roti Sobek\nPrice: IDR 20000.00\nStock: 12")
    end

    it 'leaves out the chunk of a deleted product before it is removed' do
      create_chunk('Product: Roti Sobek', chunkable: product)
      match = create_chunk('Roti sobek dibuat setiap pagi')
      product.destroy!

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.map(&:chunk)).to eq([match])
    end

    it 'sends a variable product with its variants as they are now, and says the knowledge has one' do
      variable = create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Roti Sobek', description: nil, variant_names: ['Cokelat'])
      create_chunk("Product: Roti Sobek\nVariants (each has its own price and stock):\n- Cokelat: Price: IDR 150000.00; Stock: 10",
                   chunkable: variable)
      variable.add_variant!(variant_name: 'Keju', price: 27_000, stock: 0)

      result = described_class.new(ai_agent: ai_agent, messages: messages).perform

      expect(result.hits.sole.chunk.content).to eq(
        "Product: Roti Sobek\nVariants (each has its own price and stock):\n- Cokelat: Price: IDR 150000.00; Stock: 10\n" \
        '- Keju: Price: IDR 27000.00; Stock: 0 (out of stock)'
      )
      expect(result.variable_products?).to be(true)
    end

    it 'leaves out the chunk of an archived product before it is removed, and finds it again once restored (AC4, #238)' do
      product_chunk = create_chunk('Product: Roti Sobek', chunkable: product)
      match = create_chunk('Roti sobek dibuat setiap pagi')
      AiAgents::Catalog::Lifecycle.new(product).archive!

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.map(&:chunk)).to eq([match])

      AiAgents::Catalog::Lifecycle.new(product.reload).restore!
      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.map(&:chunk)).to contain_exactly(product_chunk, match)
    end

    it 'sends a variable product with its active variants only, and leaves it out once archived (AC4, #238)' do
      variable = create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Roti Sobek', description: nil, variant_names: %w[Cokelat Keju])
      create_chunk("Product: Roti Sobek\nVariants (each has its own price and stock):\n- Cokelat: Price: IDR 150000.00; Stock: 10\n" \
                   '- Keju: Price: IDR 150000.00; Stock: 10', chunkable: variable)
      AiAgents::Catalog::Lifecycle.new(variable.variants.second).archive!

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.sole.chunk.content)
        .to eq("Product: Roti Sobek\nVariants (each has its own price and stock):\n- Cokelat: Price: IDR 150000.00; Stock: 10")

      AiAgents::Catalog::Lifecycle.new(variable.reload).archive!
      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits).to be_empty
    end

    it 'drops the hit of a product archived after the search found it (#238)' do
      create_chunk('Product: Roti Sobek', chunkable: product)
      match = create_chunk('Roti sobek dibuat setiap pagi')
      retriever = described_class.new(ai_agent: ai_agent, messages: messages)
      allow(retriever).to receive(:ranked).and_wrap_original do |ranked, *args|
        ranked.call(*args).tap { AiAgents::Catalog::Lifecycle.new(product).archive! }
      end

      expect(retriever.perform.hits.map(&:chunk)).to eq([match])
    end

    it 'says the knowledge has no variable product when it has only simple products' do
      create_chunk('Product: Roti Sobek', chunkable: product)

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.variable_products?).to be(false)
    end
  end

  describe 'promotions' do
    let(:messages) { [{ role: :user, content: 'promo diskon oli mesin' }] }

    # 10:00 on 25 November 2026 in Asia/Jakarta, the default timezone of an AI agent.
    before do
      travel_to(Time.utc(2026, 11, 25, 3, 0))
      ai_agent.update!(context_limit: 3)
    end

    it 'searches a promotion only from its start date through its end date in the timezone of the AI agent, without indexing it again' do
      scheduled = create_chunk('Promo diskon oli', chunkable: create(:ai_agent_promotion, ai_agent: ai_agent, starts_on: Date.new(2026, 11, 26)))
      create_chunk('Promo diskon mesin', chunkable: create(:ai_agent_promotion, ai_agent: ai_agent, ends_on: Date.new(2026, 11, 24)))
      knowledge = create_chunk('Ganti oli mesin')

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.map(&:chunk)).to eq([knowledge])

      # 00:00 on 26 November in Asia/Jakarta.
      travel_to(Time.utc(2026, 11, 25, 17, 0))
      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.map(&:chunk)).to contain_exactly(scheduled, knowledge)
    end

    it 'skips a stale promotion chunk when its linked product is archived and finds it again after restore' do
      oil = create(:ai_agent_product, ai_agent: ai_agent)
      promotion = create(:ai_agent_promotion, ai_agent: ai_agent, products: [oil])
      linked = create_chunk('Promo diskon oli mesin', chunkable: promotion)
      general = create_chunk('Promo diskon', chunkable: create(:ai_agent_promotion, ai_agent: ai_agent))
      retriever = described_class.new(ai_agent: ai_agent, messages: messages)
      expect(retriever.perform.promotion_hit.chunk).to eq(linked)

      AiAgents::Catalog::Lifecycle.new(oil).archive!
      expect(retriever.perform.promotion_hit.chunk).to eq(general)

      AiAgents::Catalog::Lifecycle.new(oil.reload).restore!
      expect(retriever.perform.promotion_hit.chunk).to eq(linked)
    end

    it 'keeps a promotion eligible while a linked variant has an active parent' do
      oil = create(:ai_agent_variable_product, ai_agent: ai_agent)
      filter = create(:ai_agent_product, ai_agent: ai_agent)
      promotion = create(:ai_agent_promotion, ai_agent: ai_agent, products: [oil.variants.first, filter])
      chunk = create_chunk('Promo diskon oli mesin', chunkable: promotion)
      retriever = described_class.new(ai_agent: ai_agent, messages: messages)

      AiAgents::Catalog::Lifecycle.new(filter).archive!
      expect(retriever.perform.promotion_hit.chunk).to eq(chunk)

      AiAgents::Catalog::Lifecycle.new(oil.reload).archive!
      expect(retriever.perform.promotion_hit).to be_nil
    end

    it 'keeps only the best ranked promotion and gives the places of the others to the next chunks' do
      best = create_chunk('Promo diskon oli mesin', chunkable: create(:ai_agent_promotion, ai_agent: ai_agent))
      create_chunk('Promo diskon oli', chunkable: create(:ai_agent_promotion, ai_agent: ai_agent))
      create_chunk('Promo diskon', chunkable: create(:ai_agent_promotion, ai_agent: ai_agent))
      knowledge = [create_chunk('Ganti oli mesin'), create_chunk('Ganti oli')]

      hits = described_class.new(ai_agent: ai_agent, messages: messages).perform.hits

      expect(hits.map { |hit| [hit.chunk, hit.rank] }).to eq([[best, 1], [knowledge[0], 2], [knowledge[1], 3]])
    end

    it 'searches only the promotions the session mentioned once it mentioned as many as the session limit' do
      mentioned = create_list(:ai_agent_promotion, AiAgent::Promotion::SESSION_LIMIT, ai_agent: ai_agent)
      earlier = create_chunk('Promo diskon', chunkable: mentioned.first)
      fourth = create_chunk('Promo diskon oli mesin', chunkable: create(:ai_agent_promotion, ai_agent: ai_agent))
      knowledge = create_chunk('Ganti oli')
      search = ->(ids) { described_class.new(ai_agent: ai_agent, messages: messages, mentioned_promotion_ids: ids).perform.hits.map(&:chunk) }

      expect(search.call(mentioned.first(2).map(&:id))).to eq([fourth, knowledge])
      expect(search.call(mentioned.map(&:id))).to eq([earlier, knowledge])
    end
  end

  describe AiAgents::KnowledgeRetriever::Result do
    let(:promotion) { create(:ai_agent_promotion, ai_agent: ai_agent) }
    let(:result) do
      hits = [create_chunk('Ganti oli'), create_chunk('Promo diskon', chunkable: promotion)].map.with_index(1) do |chunk, rank|
        AiAgents::KnowledgeRetriever::Hit.new(chunk: chunk, rank: rank, score: 0.1)
      end
      described_class.new(mode: 'keyword', embedding_model: nil, queries: ['promo'], hits: hits)
    end

    it 'counts the promotion of a strict reply only when the reply cites it and passes the check' do
      validation = ->(**attributes) { AiAgents::ReplyValidator::Result.new(decision: 'answer', sources: [1], blocked_reason: nil, **attributes) }

      expect(result.mentioned_promotion_id(validation.call(sources: [1, 2]))).to eq(promotion.id)
      expect(result.mentioned_promotion_id(validation.call)).to be_nil
      expect(result.mentioned_promotion_id(validation.call(sources: [2], blocked_reason: 'unsupported_number'))).to be_nil
      expect(result.mentioned_promotion_id(validation.call(decision: 'knowledge_gap', sources: [2]))).to be_nil
    end

    it 'counts the promotion of the prompt for a reply of an agent with the scope off, which cites nothing' do
      expect(result.mentioned_promotion_id(nil)).to eq(promotion.id)
      expect(result.with(hits: result.hits.first(1)).mentioned_promotion_id(nil)).to be_nil
    end
  end

  describe 'context expansion' do
    let(:messages) { [{ role: :user, content: 'harga detailing interior' }] }
    let!(:chunks) do
      ['Langkah 1: daftar.', 'Harga detailing interior Rp750.000', 'Langkah 3: bayar.', 'Harga detailing mobil'].map do |content|
        create_chunk(content, section: 0)
      end
    end

    before { ai_agent.update!(context_limit: 4) }

    it 'sends the matches alone, in the order and with the ranks and scores of the search, at radius 0' do
      ai_agent.update!(context_expansion_radius: 0)

      hits = described_class.new(ai_agent: ai_agent, messages: messages).perform.hits

      expect(hits.map { |hit| [hit.chunk, hit.rank, hit.neighbor_of] }).to eq([[chunks[1], 1, nil], [chunks[3], 2, nil]])
      expect(hits.first.score).to be > hits.last.score
    end

    it 'adds the neighbors of the matches in document order, within the context limit, at a radius above 0' do
      ai_agent.update!(context_expansion_radius: 0)
      scores = described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.to_h { |hit| [hit.chunk, hit.score] }
      ai_agent.update!(context_expansion_radius: 1)

      hits = described_class.new(ai_agent: ai_agent, messages: messages).perform.hits

      expect(hits.map { |hit| [hit.chunk, hit.rank, hit.neighbor_of] }).to eq(
        [[chunks[0], 1, 2], [chunks[1], 2, nil], [chunks[2], 3, 2], [chunks[3], 4, nil]]
      )
      expect(hits.map(&:score)).to eq([nil, scores[chunks[1]], nil, scores[chunks[3]]])
    end
  end

  describe 'queries' do
    let(:reply) { { role: :assistant, content: 'Ada, Rp27.000.' } }

    it 'searches a first message on its own' do
      result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Jam buka?' }]).perform

      expect(result.queries).to eq(['Jam buka?'])
    end

    it 'searches only the last message of a burst' do
      messages = [reply, { role: :user, content: 'Jam buka?' }, { role: :user, content: 'Hari Minggu juga?' }]

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.queries).to eq(['Hari Minggu juga?'])
    end

    it 'searches only the latest customer message after a reply, without the earlier messages or the reply' do
      messages = [{ role: :user, content: 'Ada Roti Keju?' }, reply, { role: :user, content: 'Kalau beli 4?' }]

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.queries).to eq(['Kalau beli 4?'])
    end

    it 'limits the query' do
      messages = [{ role: :user, content: 'Ada Roti Keju?' }, reply, { role: :user, content: 'b' * 5_000 }]

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.queries).to eq(['b' * 4_000])
    end

    it 'leaves out chunks matching only an earlier message' do
      create_chunk('Roti Keju lembut')
      follow_up = create_chunk('Harga total termasuk kemasan')
      messages = [{ role: :user, content: 'Ada Roti Keju?' }, reply, { role: :user, content: 'Harga total?' }]

      expect(described_class.new(ai_agent: ai_agent, messages: messages).perform.hits.map(&:chunk)).to eq([follow_up])
    end
  end

  it 'returns no chunks for a blank query' do
    create_chunk('Jam buka')

    expect(described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: ' ' }]).perform.hits).to be_empty
  end

  describe 'product list by category' do
    let(:services) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Layanan') }
    let(:list) { "Product list by category:\nCategory: Layanan (1 active product, all listed)\n- Cuci Mobil (price: IDR 50000.00)" }

    before { create(:ai_agent_product, ai_agent: ai_agent, category: services, name: 'Cuci Mobil', price: 50_000) }

    it 'sends the list of a named category as the last hit, in place of one chunk of the context limit, and logs its categories (Q4)' do
      create(:installation_config, name: 'AI_AGENT_REQUEST_LOG_ENABLED', value: 'true')
      best = create_chunk('Layanan servis apa saja tersedia')
      create_chunk('Ada layanan cuci')

      result = AiAgents::RequestRecorder.record(ai_agent: ai_agent, source: :playground, input: {}) do
        described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Ada layanan apa saja?' }]).perform
      end

      expect(result.hits.map(&:rank)).to eq([1, 2])
      expect(result.hits.first.chunk).to eq(best)
      expect(result.hits.last).to have_attributes(score: nil, neighbor_of: nil, categories: [services])
      expect(result.hits.last.chunk).to have_attributes(new_record?: true, chunkable_type: 'AiAgent::ProductOption', content: list)
      expect(result.category_list?).to be(true)
      expect(AiAgent::RequestLog.sole.steps.last['output']['hits'].last)
        .to include('rank' => 2, 'chunk_id' => nil, 'chunkable_type' => 'AiAgent::ProductOption', 'score' => nil, 'content' => list,
                    'categories' => ['Layanan'])
    end

    it 'keeps the hits as they were when the message names no category (AC4)' do
      chunks = [create_chunk('Cuci mobil setiap hari'), create_chunk('Harga cuci mobil')]

      result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Harga cuci mobil?' }]).perform

      expect(result.hits.map(&:chunk)).to match_array(chunks)
      expect(result.hits.map(&:categories)).to all(be_nil)
      expect(result.category_list?).to be(false)
    end

    it 'sends the list before any chunk is indexed, without embedding the query' do
      create(:installation_config, name: 'AI_AGENT_EMBEDDING_MODEL', value: 'text-embedding-3-small')

      result = described_class.new(ai_agent: ai_agent, messages: [{ role: :user, content: 'Layanannya apa saja?' }], for_reply: true).perform

      expect(result.hits.sole).to have_attributes(rank: 1, categories: [services])
      expect(result.hits.sole.chunk.content).to eq(list)
      expect(embedding_requests).to be_empty
    end
  end
end
