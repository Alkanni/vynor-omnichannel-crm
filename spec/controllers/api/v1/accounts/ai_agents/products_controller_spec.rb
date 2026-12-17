require 'rails_helper'

RSpec.describe 'AI Agent products API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:ai_agent) { create(:ai_agent, account: account) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/ai_agents/#{ai_agent.id}/products" }
  let(:brand) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell') }
  let(:unit) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter') }

  describe 'GET index' do
    it 'returns all products of the AI agent, newest first, filtered by name or SKU, with the currency of their prices' do
      stabill = create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill', sku: 'STB-01', brand: brand, price_unit: unit)
      jok = create(:ai_agent_product, ai_agent: ai_agent, name: 'Jok Mobil Lederlux', price: nil, price_type: 'contact_for_price', stock: nil)
      create(:ai_agent_product, ai_agent: create(:ai_agent, account: account), name: 'Jok Lain')

      get base_url, headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].pluck('id')).to eq([jok.id, stabill.id])
      expect(response.parsed_body['payload'].first).to include('price' => nil, 'price_type' => 'contact_for_price', 'stock' => nil, 'brand' => nil)
      expect(response.parsed_body['payload'].last).to include(
        'sku' => 'STB-01', 'product_type' => 'simple', 'brand' => { 'id' => brand.id, 'kind' => 'brand', 'name' => 'Shell' },
        'price_unit' => { 'id' => unit.id, 'kind' => 'price_unit', 'name' => 'Liter' }, 'category' => nil, 'price_type' => nil
      )
      expect(response.parsed_body['currency']).to eq('IDR')
      expect(response.parsed_body).not_to have_key('meta')

      get base_url, params: { q: 'jok' }, headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].pluck('id')).to eq([jok.id])

      get base_url, params: { q: 'stb-0' }, headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].pluck('id')).to eq([stabill.id])
    end

    it 'returns a page of the products with page, with their count and the count of each category' do
      stub_const('Api::V1::Accounts::AiAgents::ProductsController::RESULTS_PER_PAGE', 2)
      products = create_list(:ai_agent_product, 3, ai_agent: ai_agent)

      get base_url, params: { page: 2 }, headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].pluck('id')).to eq([products.first.id])
      expect(response.parsed_body['meta']).to eq('count' => 3, 'current_page' => 2, 'category_counts' => { 'none' => 3 })
    end

    it 'returns unauthorized for agents' do
      get base_url, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'POST create' do
    it 'creates a product with an image, a normalized SKU, and its options, recording who created it' do
      image = fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png')

      post base_url, params: { sku: ' oli-hx-1l ', name: 'Helix', description: 'Oli mesin', price: '150000', price_type: 'starting_from',
                               price_unit_id: unit.id, brand_id: brand.id, category_id: '', stock: '0', bonus: 'Gratis pasang', image: image },
                     headers: admin.create_new_auth_token

      expect(response).to have_http_status(:success)
      product = ai_agent.products.last
      expect(product).to have_attributes(sku: 'OLI-HX-1L', name: 'Helix', price: 150_000, price_type: 'starting_from', price_unit: unit,
                                         brand: brand, category: nil, stock: 0, bonus: 'Gratis pasang', account_id: account.id)
      expect(product.image).to be_attached
      expect(product.audits.sole).to have_attributes(action: 'create', user: admin)
      expect(response.parsed_body).to include('sku' => 'OLI-HX-1L', 'image_url' => be_present)
    end

    it 'generates the SKU when it is blank' do
      post base_url, params: { sku: '', name: 'Konsultasi', price: '', price_type: 'contact_for_price', stock: '' },
                     headers: admin.create_new_auth_token

      expect(response).to have_http_status(:success)
      expect(ai_agent.products.last).to have_attributes(name: 'Konsultasi', sku: match(/\APRD-[A-Z0-9]{8}\z/), price: nil, stock: nil)
    end

    it 'rejects invalid products' do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'PRD-001')
      foreign_brand = create(:ai_agent_product_option, kind: 'brand')

      post base_url, params: { sku: 'prd-001', name: '', price: '-5', stock: '1.5', brand_id: foreign_brand.id, category_id: brand.id },
                     headers: admin.create_new_auth_token

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to contain_exactly('sku', 'name', 'price', 'stock', 'brand', 'category')
    end

    it 'rejects a price with Contact for Price and a missing one without it' do
      post base_url, params: { name: 'Konsultasi', price: '100', price_type: 'contact_for_price' }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)

      post base_url, params: { name: 'Konsultasi', price: '', price_type: 'negotiable' }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
      expect(ai_agent.products.count).to eq(0)
    end

    it 'rejects non image files' do
      file = fixture_file_upload(Rails.root.join('spec/assets/sample.pdf'), 'application/pdf')

      post base_url, params: { name: 'Stabill', price: '1', image: file }, headers: admin.create_new_auth_token

      expect(response).to have_http_status(:unprocessable_entity)
      expect(ai_agent.products.count).to eq(0)
    end
  end

  describe 'PATCH update' do
    it 'updates the product, keeping its SKU' do
      product = create(:ai_agent_product, ai_agent: ai_agent, sku: 'PRD-001')

      patch "#{base_url}/#{product.id}", params: { sku: 'PRD-999', stock: '5', price: '1600000.50', bonus: 'Gratis' },
                                         headers: admin.create_new_auth_token

      expect(response).to have_http_status(:success)
      expect(product.reload).to have_attributes(sku: 'PRD-001', stock: 5, price: BigDecimal('1600000.50'), bonus: 'Gratis')
      expect(product.audits.last).to have_attributes(action: 'update', user: admin)
      expect(product.audits.last.audited_changes.keys).to contain_exactly('stock', 'price', 'bonus')

      patch "#{base_url}/#{product.id}", params: { stock: '' }, headers: admin.create_new_auth_token

      expect(product.reload).to have_attributes(stock: nil, price: BigDecimal('1600000.50'))
    end

    it 'clears the price when the price type becomes Contact for Price, and writes no history for an edit without changes' do
      product = create(:ai_agent_product, ai_agent: ai_agent, price: 50_000)

      patch "#{base_url}/#{product.id}", params: { price_type: 'contact_for_price' }, headers: admin.create_new_auth_token
      expect(product.reload).to have_attributes(price_type: 'contact_for_price', price: nil)

      expect do
        patch "#{base_url}/#{product.id}", params: { name: product.name, price: '', stock: product.stock.to_s }, headers: admin.create_new_auth_token
      end.not_to change(Audited::Audit, :count)
      expect(response).to have_http_status(:success)
    end

    it 'returns not found for a product of another AI agent, without changing it' do
      product = create(:ai_agent_product, ai_agent: create(:ai_agent, account: account), stock: 1)

      patch "#{base_url}/#{product.id}", params: { stock: '5' }, headers: admin.create_new_auth_token

      expect(response).to have_http_status(:not_found)
      expect(product.reload.stock).to eq(1)
    end

    it 'returns unauthorized for agents' do
      product = create(:ai_agent_product, ai_agent: ai_agent, stock: 1)

      patch "#{base_url}/#{product.id}", params: { stock: '5' }, headers: agent.create_new_auth_token

      expect(response).to have_http_status(:unauthorized)
      expect(product.reload.stock).to eq(1)
    end
  end

  describe 'archive and restore (#238)' do
    # Fixed SKUs, so a generated one never matches the searches below (#287).
    let(:parent) do
      build(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Helix Ultra', sku: 'HX', variant_names: %w[1L 4L 5L]).tap do |product|
        product.variants.zip(%w[HX-A HX-B HX-C]) { |variant, sku| variant.sku = sku }
        product.save!
      end
    end

    def listed(status)
      get base_url, params: { status: status }, headers: admin.create_new_auth_token, as: :json
      response.parsed_body['payload'].to_h { |product| [product['id'], product['variants']&.pluck('variant_name')] }
    end

    it 'archives a variable product, keeping its variants as they were, and restores the variants active before (AC1)', :aggregate_failures do
      variants = parent.variants.to_a
      skus = [parent, *variants].map(&:sku)
      post "#{base_url}/#{variants.third.id}/archive", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('id' => variants.third.id, 'archived_at' => be_present)

      post "#{base_url}/#{parent.id}/archive", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)
      expect(listed('active')).to be_empty
      expect(listed('archived')).to eq(parent.id => %w[1L 4L 5L])

      post "#{base_url}/#{parent.id}/restore", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)
      expect(listed('active')).to eq(parent.id => %w[1L 4L])
      expect(listed('archived')).to eq(parent.id => %w[5L])
      expect(AiAgent::Product.where(id: [parent.id, *variants.map(&:id)]).order(:id).pluck(:sku)).to eq(skus)
    end

    it 'lists and searches the products of each status', :aggregate_failures do
      simple = create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill', sku: 'STB')
      archived = create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill Lama', sku: 'STB-OLD')
      AiAgents::Catalog::Lifecycle.new(archived).archive!
      AiAgents::Catalog::Lifecycle.new(parent.variants.third).archive!

      expect(listed('active')).to eq(parent.id => %w[1L 4L], simple.id => nil)
      expect(listed(nil)).to eq(listed('active'))
      expect(listed('archived')).to eq(archived.id => nil, parent.id => %w[5L])

      { %w[active stb] => [simple.id], %w[archived stb] => [archived.id], %w[active 5l] => [], %w[archived 5l] => [parent.id],
        %w[archived 4l] => [] }.each do |(status, query), ids|
        get base_url, params: { status: status, q: query, page: 1 }, headers: admin.create_new_auth_token, as: :json
        expect(response.parsed_body['payload'].pluck('id')).to eq(ids), [status, query].inspect
        expect(response.parsed_body['meta']['count']).to eq(ids.size)
      end
    end

    it 'rejects an unknown status' do
      get base_url, params: { status: 'deleted' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'refuses the last active variant, a variant of an archived product, a variant name taken meanwhile, and an archived SKU (AC2)',
       :aggregate_failures do
      first, second, third = parent.variants.to_a
      post "#{base_url}/#{second.id}/archive", headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{third.id}/archive", headers: admin.create_new_auth_token, as: :json

      post "#{base_url}/#{first.id}/archive", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['message']).to match(/last active variant/)

      post "#{base_url}/#{parent.id}/archive", headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{second.id}/restore", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['message']).to match(/variable product is archived/)

      post "#{base_url}/#{parent.id}/restore", headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{parent.id}/variants", params: { variant_name: '4l', price: '1' }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)
      post "#{base_url}/#{second.id}/restore", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to eq(['variant_name'])

      post base_url, params: { sku: third.sku.downcase, name: 'Baru', price: '1' }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      post "#{base_url}/#{parent.id}/variants", params: { sku: third.sku, variant_name: '6L', price: '1' }, headers: admin.create_new_auth_token,
                                                as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect([second, third].map { |variant| variant.reload.archived_at }).to all(be_present)
    end

    it 'refuses to edit an archived product or to add a variant to one until it is restored' do
      simple = create(:ai_agent_product, ai_agent: ai_agent, stock: 1)
      post "#{base_url}/#{simple.id}/archive", headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{parent.id}/archive", headers: admin.create_new_auth_token, as: :json

      patch "#{base_url}/#{simple.id}", params: { stock: '5' }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['message']).to eq('Archived products cannot be changed. Restore the product first')
      post "#{base_url}/#{parent.id}/variants", params: { variant_name: '6L', price: '1' }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      post "#{base_url}/#{simple.id}/restore", headers: admin.create_new_auth_token, as: :json
      patch "#{base_url}/#{simple.id}", params: { stock: '5' }, headers: admin.create_new_auth_token, as: :json
      expect(simple.reload).to have_attributes(stock: 5, archived_at: nil)
    end

    it 'has no delete any more (AC3)' do
      product = create(:ai_agent_product, ai_agent: ai_agent)

      delete "#{base_url}/#{product.id}", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)
      post "#{base_url}/bulk_destroy", params: { ids: [product.id] }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)
      expect(AiAgent::Product.exists?(product.id)).to be(true)
    end

    it 'returns not found for a product of another AI agent or account, without changing it' do
      [create(:ai_agent_product, ai_agent: create(:ai_agent, account: account)), create(:ai_agent_product)].each do |product|
        post "#{base_url}/#{product.id}/archive", headers: admin.create_new_auth_token, as: :json
        expect(response).to have_http_status(:not_found)
        expect(product.reload.archived_at).to be_nil
      end
    end

    it 'returns unauthorized to agents archiving or restoring (AC7)' do
      simple = create(:ai_agent_product, ai_agent: ai_agent)
      archived = create(:ai_agent_product, ai_agent: ai_agent).tap { |product| AiAgents::Catalog::Lifecycle.new(product).archive! }

      post "#{base_url}/#{simple.id}/archive", headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      post "#{base_url}/#{archived.id}/restore", headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect([simple.reload.archived_at, archived.reload.archived_at]).to match([nil, be_present])
    end
  end

  describe 'POST bulk_archive' do
    it 'archives each selected product of this AI agent and rejects those the rules refuse, with the reason (AC3)' do
      selected = create(:ai_agent_product, ai_agent: ai_agent)
      archived = create(:ai_agent_product, ai_agent: ai_agent).tap { |product| AiAgents::Catalog::Lifecycle.new(product).archive! }
      parent = create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: ['1L'])
      kept = create(:ai_agent_product, ai_agent: ai_agent)
      foreign = create(:ai_agent_product, ai_agent: create(:ai_agent, account: account))

      post "#{base_url}/bulk_archive", params: { ids: [selected.id, archived.id, parent.variants.first.id, foreign.id] },
                                       headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to match(
        'archived' => [selected.id],
        'rejected' => [{ 'id' => archived.id, 'message' => 'This product is already archived' },
                       { 'id' => parent.variants.first.id, 'message' => match(/last active variant/) }]
      )
      expect(ai_agent.products.effectively_active.order(:id).ids).to eq([parent.id, parent.variants.first.id, kept.id])
      expect(foreign.reload.archived_at).to be_nil
    end

    it 'requires ids' do
      post "#{base_url}/bulk_archive", headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns unauthorized for agents (AC7)' do
      product = create(:ai_agent_product, ai_agent: ai_agent)

      post "#{base_url}/bulk_archive", params: { ids: [product.id] }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(product.reload.archived_at).to be_nil
    end
  end

  describe 'GET history (#238)' do
    it 'lists who created, edited, archived, and restored the product and its variants, when, and the values before and after (AC6)',
       :aggregate_failures do
      shell = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell')
      variants = [{ sku: 'HX-1L', variant_name: '1L', price: '150000' }, { sku: 'HX-4L', variant_name: '4L', price: '550000' }]
      post base_url, params: { product_type: 'variable', sku: 'HX', name: 'Helix', variants: variants }, headers: admin.create_new_auth_token,
                     as: :json
      parent = ai_agent.products.variable.sole
      first, second = parent.variants.to_a
      patch "#{base_url}/#{second.id}", params: { price: '560000' }, headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{second.id}/archive", headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{first.id}/archive", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      post "#{base_url}/#{parent.id}/archive", headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{parent.id}/restore", headers: admin.create_new_auth_token, as: :json
      patch "#{base_url}/#{parent.id}", params: { brand_id: shell.id }, headers: admin.create_new_auth_token, as: :json

      get "#{base_url}/#{parent.id}/history", headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      entries = response.parsed_body['payload']
      expect(entries.map { |entry| [entry['action'], entry['target']['sku'], entry['comment']] }).to eq(
        [%w[create HX] + [nil], %w[create HX-1L] + [nil], %w[create HX-4L] + [nil], %w[update HX-4L] + [nil], %w[update HX-4L archive],
         %w[update HX archive], %w[update HX restore], %w[update HX] + [nil]]
      )
      expect(entries).to all(include('actor' => { 'type' => 'User', 'id' => admin.id, 'name' => admin.name }, 'created_at' => be_present))
      expect(entries.first['changes']).to include({ 'field' => 'name', 'from' => nil, 'to' => 'Helix' })
      expect(entries.third['target']).to eq('id' => second.id, 'sku' => 'HX-4L', 'variant_name' => '4L')
      expect(entries.fourth['changes']).to eq([{ 'field' => 'price', 'from' => '550000.0', 'to' => '560000.0' }])
      expect(entries.fifth['changes']).to match([{ 'field' => 'archived_at', 'from' => nil, 'to' => be_present }])
      expect(entries.last['changes']).to eq([{ 'field' => 'brand_id', 'from' => nil, 'to' => 'Shell' }])
      expect(entries.first.keys).to contain_exactly('id', 'action', 'target', 'actor', 'changes', 'comment', 'created_at')

      get "#{base_url}/#{second.id}/history", headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].map { |entry| entry['target']['id'] }).to eq([second.id] * 3)
    end

    it 'returns not found for a product of another AI agent or account (AC6)' do
      [create(:ai_agent_product, ai_agent: create(:ai_agent, account: account)), create(:ai_agent_product)].each do |product|
        get "#{base_url}/#{product.id}/history", headers: admin.create_new_auth_token, as: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    it 'returns unauthorized for agents (AC7)' do
      product = create(:ai_agent_product, ai_agent: ai_agent)

      get "#{base_url}/#{product.id}/history", headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'variable products and variants (#237)' do
    let(:parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Helix Ultra', brand: brand, variant_names: ['5W-30 / 1L']) }
    let(:variant) { parent.variants.first }

    it 'lists simple and variable products, each variable product once with its variants, and finds one by a variant name or SKU' do
      simple = create(:ai_agent_product, ai_agent: ai_agent, name: 'Stabill', sku: 'STB')
      second = parent.add_variant!(sku: 'HX-4L', variant_name: '5W-30 / 4L', price: 550_000, price_unit: unit, stock: 0)

      get base_url, params: { page: 1 }, headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].pluck('id')).to eq([parent.id, simple.id])
      expect(response.parsed_body['meta']['count']).to eq(2)
      listed = response.parsed_body['payload'].first
      expect(listed).to include('product_type' => 'variable', 'name' => 'Helix Ultra', 'brand' => include('name' => 'Shell'), 'price' => nil,
                                'stock' => nil, 'variant_name' => nil, 'parent_id' => nil)
      expect(listed['variants']).to match(
        [include('id' => variant.id, 'product_type' => 'variant', 'variant_name' => '5W-30 / 1L', 'parent_id' => parent.id, 'name' => nil,
                 'price' => 150_000.0, 'stock' => 10),
         include('id' => second.id, 'sku' => 'HX-4L', 'variant_name' => '5W-30 / 4L', 'price' => 550_000.0, 'stock' => 0,
                 'price_unit' => include('name' => 'Liter'))]
      )
      expect(response.parsed_body['payload'].last).not_to have_key('variants')

      %w[4l hx-4].each do |query|
        get base_url, params: { q: query }, headers: admin.create_new_auth_token, as: :json
        expect(response.parsed_body['payload'].pluck('id')).to eq([parent.id]), query
      end
    end

    it 'creates a variable product with its variants in one request, recording who created each' do
      post base_url, params: { product_type: 'variable', sku: 'HX', name: 'Helix Ultra', description: 'Oli mesin', brand_id: brand.id,
                               variants: [{ sku: 'hx-1l', variant_name: '5W-30 / 1L', price: '150000', price_unit_id: unit.id, stock: '20',
                                            bonus: 'Gratis pasang' },
                                          { sku: '', variant_name: '5W-30 / 4L', price: '', price_type: 'contact_for_price', stock: '' }] },
                     headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      product = ai_agent.products.variable.sole
      expect(product).to have_attributes(sku: 'HX', name: 'Helix Ultra', brand: brand, price: nil, stock: nil)
      expect(product.variants.map { |item| [item.sku, item.variant_name, item.price, item.price_type, item.stock, item.price_unit] }).to match(
        [['HX-1L', '5W-30 / 1L', 150_000, nil, 20, unit], [match(/\APRD-[A-Z0-9]{8}\z/), '5W-30 / 4L', nil, 'contact_for_price', nil, nil]]
      )
      expect([product, *product.variants].map { |item| item.audits.sole.user }).to eq([admin, admin, admin])
      expect(response.parsed_body).to include('product_type' => 'variable', 'variants' => all(include('product_type' => 'variant')))
    end

    it 'rejects a variable product without variants, with variant names alike, with a taken SKU, or with a price, saving nothing' do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'SIMPLE-1')
      [
        { name: 'Helix' },
        { name: 'Helix', variants: [{ variant_name: '5W-30 / 1L', price: '1' }, { variant_name: ' 5w-30 / 1l ', price: '2' }] },
        { name: 'Helix', variants: [{ sku: 'simple-1', variant_name: '1L', price: '1' }] },
        { name: 'Helix', price: '1', variants: [{ variant_name: '1L', price: '1' }] }
      ].each do |params|
        post base_url, params: params.merge(product_type: 'variable'), headers: admin.create_new_auth_token, as: :json

        expect(response).to have_http_status(:unprocessable_entity), params.inspect
      end
      expect(ai_agent.products.count).to eq(1)
    end

    it 'adds a variant with its own or a generated SKU and an image to a variable product' do
      image = fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png')

      post "#{base_url}/#{parent.id}/variants", params: { sku: 'hx-4l', variant_name: '5W-30 / 4L', price: '550000', price_type: 'starting_from',
                                                          stock: '3', bonus: 'Gratis', image: image },
                                                headers: admin.create_new_auth_token
      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('sku' => 'HX-4L', 'product_type' => 'variant', 'parent_id' => parent.id, 'image_url' => be_present)

      post "#{base_url}/#{parent.id}/variants", params: { variant_name: '0W-20 / 1L', price: '160000' }, headers: admin.create_new_auth_token,
                                                as: :json
      expect(response.parsed_body['sku']).to match(/\APRD-[A-Z0-9]{8}\z/)
      expect(parent.variants.reload.map(&:variant_name)).to eq(['5W-30 / 1L', '5W-30 / 4L', '0W-20 / 1L'])
      expect(parent.variants.second.audits.sole.user).to eq(admin)
    end

    it 'rejects a variant of a simple product or a variant, or with a name the parent has, and finds no parent of another agent or account' do
      simple = create(:ai_agent_product, ai_agent: ai_agent)
      other_agent = create(:ai_agent_variable_product, ai_agent: create(:ai_agent, account: account))
      other_account = create(:ai_agent_variable_product)

      [[simple, :unprocessable_entity], [variant, :unprocessable_entity], [parent, :unprocessable_entity], [other_agent, :not_found],
       [other_account, :not_found]].each do |product, status|
        post "#{base_url}/#{product.id}/variants", params: { variant_name: '5w-30 / 1l', price: '1' }, headers: admin.create_new_auth_token, as: :json

        expect(response).to have_http_status(status), product.inspect
      end
      expect(AiAgent::Product.variant.count).to eq(3)
    end

    it 'returns unauthorized to agents adding a variant' do
      post "#{base_url}/#{parent.id}/variants", params: { variant_name: '4L', price: '1' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(parent.variants.count).to eq(1)
    end

    it 'edits what the variants share on the parent and what is their own on a variant, never the SKU or the product type' do
      patch "#{base_url}/#{parent.id}", params: { name: 'Helix Ultra Pro', description: 'Baru', brand_id: '', sku: 'X', product_type: 'simple' },
                                        headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)
      expect(parent.reload).to have_attributes(name: 'Helix Ultra Pro', description: 'Baru', brand: nil, product_type: 'variable', sku: parent.sku)
      expect(response.parsed_body['variants'].sole).to include('variant_name' => '5W-30 / 1L', 'price' => 150_000.0)

      patch "#{base_url}/#{variant.id}", params: { variant_name: ' 5W-30 / 1 Liter ', price: '155000', stock: '', sku: 'X', product_type: 'simple' },
                                         headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)
      expect(variant.reload).to have_attributes(variant_name: '5W-30 / 1 Liter', price: 155_000, stock: nil, sku: variant.sku,
                                                product_type: 'variant')
      expect(parent.reload).to have_attributes(name: 'Helix Ultra Pro', description: 'Baru')
      expect(variant.audits.last).to have_attributes(user: admin, audited_changes: include('variant_name', 'price', 'stock'))
    end

    it 'rejects fields of another product type' do
      patch "#{base_url}/#{parent.id}", params: { price: '1', stock: '2' }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to contain_exactly('price', 'stock')

      patch "#{base_url}/#{variant.id}", params: { name: 'Helix 1L', brand_id: brand.id }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to contain_exactly('name', 'brand_id')
    end
  end

  describe 'convert and move (#239)' do
    let(:parent) { create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Helix Ultra', variant_names: %w[1L 4L]) }
    let(:target) { create(:ai_agent_variable_product, ai_agent: ai_agent, name: 'Rimula', brand: brand, variant_names: %w[5L]) }
    let(:product) do
      create(:ai_agent_product, ai_agent: ai_agent, sku: 'OLI-001', name: 'Helix', price: 150_000, price_type: 'starting_from', price_unit: unit,
                                bonus: 'Gratis', stock: 12)
    end

    it 'converts a simple product to a variable one whose first variant sells as it did (AC1)' do
      post "#{base_url}/#{product.id}/convert", params: { variant_name: '1L', sku: 'oli-001-1l' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('id' => product.id, 'sku' => 'OLI-001', 'product_type' => 'variable', 'name' => 'Helix', 'price' => nil,
                                              'price_type' => nil, 'price_unit' => nil, 'stock' => nil, 'bonus' => nil)
      expect(response.parsed_body['variants'].sole).to include('sku' => 'OLI-001-1L', 'variant_name' => '1L', 'price' => 150_000.0,
                                                               'price_type' => 'starting_from', 'price_unit' => include('name' => 'Liter'),
                                                               'stock' => 12, 'bonus' => 'Gratis')
    end

    it 'refuses a blank variant name, a taken SKU, and a product that is not simple, changing nothing (AC2)', :aggregate_failures do
      [[product, { variant_name: ' ', sku: '' }, /Variant name can't be blank/],
       [product, { variant_name: '1L', sku: parent.sku }, /Sku has already/],
       [parent, { variant_name: '5L' }, /Only a simple product/], [parent.variants.first, { variant_name: '5L' }, /Only a simple product/]]
        .each do |record, params, message|
        post "#{base_url}/#{record.id}/convert", params: params, headers: admin.create_new_auth_token, as: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body['message']).to match(message)
      end
      expect(product.reload).to have_attributes(product_type: 'simple', price: 150_000, stock: 12)
      expect(ai_agent.products.count).to eq(4)
    end

    it 'moves a variant to another variable product, keeping what it sells (AC3)' do
      variant = parent.variants.first

      post "#{base_url}/#{variant.id}/move", params: { parent_id: target.id }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('id' => variant.id, 'parent_id' => target.id, 'sku' => variant.sku, 'price' => 150_000.0, 'stock' => 10)
      expect(target.variants.reload.map(&:variant_name)).to eq(%w[1L 5L])
    end

    it 'refuses the last active variant, a name the target has, and a target that is not an active variable product (AC4)', :aggregate_failures do
      simple = create(:ai_agent_product, ai_agent: ai_agent)
      archived = create(:ai_agent_variable_product, ai_agent: ai_agent).tap { |record| AiAgents::Catalog::Lifecycle.new(record).archive! }
      target.variants.first.update!(variant_name: '1l')

      [[target.variants.first, parent, /last active variant/], [parent.variants.first, target, /Variant name has already been taken/],
       [parent.variants.second, simple, /Parent is invalid/], [parent.variants.second, archived, /Archived products/],
       [parent.variants.second, parent, /already belongs/], [simple, parent, /Only a variant/]].each do |record, destination, message|
        post "#{base_url}/#{record.id}/move", params: { parent_id: destination.id }, headers: admin.create_new_auth_token, as: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body['message']).to match(message)
      end
      post "#{base_url}/#{parent.variants.second.id}/move", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(parent.variants.reload.count).to eq(2)
    end

    it 'finds no product or target of another AI agent or account (AC4)', :aggregate_failures do
      variant = parent.variants.first
      [create(:ai_agent_variable_product, ai_agent: create(:ai_agent, account: account)), create(:ai_agent_variable_product)].each do |foreign|
        post "#{base_url}/#{variant.id}/move", params: { parent_id: foreign.id }, headers: admin.create_new_auth_token, as: :json
        expect(response).to have_http_status(:not_found)
        post "#{base_url}/#{foreign.variants.first.id}/move", params: { parent_id: parent.id }, headers: admin.create_new_auth_token, as: :json
        expect(response).to have_http_status(:not_found)
        post "#{base_url}/#{foreign.id}/convert", params: { variant_name: '1L' }, headers: admin.create_new_auth_token, as: :json
        expect(response).to have_http_status(:not_found)
      end
      expect(variant.reload.parent).to eq(parent)
    end

    it 'returns unauthorized to agents converting or moving (AC6)' do
      post "#{base_url}/#{product.id}/convert", params: { variant_name: '1L' }, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      post "#{base_url}/#{parent.variants.first.id}/move", params: { parent_id: target.id }, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)

      expect(product.reload.product_type).to eq('simple')
      expect(parent.variants.count).to eq(2)
    end

    it 'shows a convert and a move with who made them, in the history of both variable products of the move (AC5)', :aggregate_failures do
      post "#{base_url}/#{product.id}/convert", params: { variant_name: '1L', sku: 'OLI-001-1L' }, headers: admin.create_new_auth_token, as: :json
      post "#{base_url}/#{product.variants.first.id}/move", params: { parent_id: target.id }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      moved = parent.variants.second
      post "#{base_url}/#{moved.id}/move", params: { parent_id: product.id }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)

      get "#{base_url}/#{product.id}/history", headers: admin.create_new_auth_token, as: :json
      entries = response.parsed_body['payload']
      expect(entries.map { |entry| [entry['action'], entry['target']['sku'], entry['comment']] }).to eq(
        [%w[create OLI-001] + [nil], %w[update OLI-001 convert], %w[create OLI-001-1L] + [nil], ['update', moved.sku, 'move']]
      )
      expect(entries.drop(1)).to all(include('actor' => include('id' => admin.id)))
      expect(entries.second['changes']).to eq(
        [{ 'field' => 'product_type', 'from' => 'simple', 'to' => 'variable' }, { 'field' => 'price', 'from' => '150000.0', 'to' => nil },
         { 'field' => 'price_type', 'from' => 'starting_from', 'to' => nil }, { 'field' => 'price_unit_id', 'from' => 'Liter', 'to' => nil },
         { 'field' => 'stock', 'from' => 12, 'to' => nil }, { 'field' => 'bonus', 'from' => 'Gratis', 'to' => nil }]
      )
      expect(entries.third['changes']).to include({ 'field' => 'price', 'from' => nil, 'to' => '150000.0' },
                                                  { 'field' => 'stock', 'from' => nil, 'to' => 12 })
      expect(entries.last['changes']).to eq([{ 'field' => 'parent_id', 'from' => 'Helix Ultra', 'to' => 'Helix' }])

      get "#{base_url}/#{parent.id}/history", headers: admin.create_new_auth_token, as: :json
      entries = response.parsed_body['payload']
      expect(entries.map { |entry| [entry['action'], entry['target']['id'], entry['comment']] }.last(2)).to eq(
        [['create', moved.id, nil], ['update', moved.id, 'move']]
      )
    end
  end

  describe 'GET export (#241)' do
    let(:export_url) { "#{base_url}/export" }
    let!(:oil) do
      build(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'SHL', name: 'Shell Helix', variant_names: %w[1L 4L]).tap do |product|
        product.variants.each_with_index { |variant, index| variant.sku = "SHL-#{index + 1}" }
        product.save!
      end
    end
    let!(:filter) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'FLT', name: 'Filter Oli') }
    let!(:wiper) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'WPR', name: 'Wiper') }
    let(:other_product) { create(:ai_agent_product, ai_agent: create(:ai_agent, account: account), name: 'Filter Lain') }

    def exported_skus
      CSV.parse(response.body, headers: true).pluck('sku')
    end

    it 'exports all active products as XLSX or CSV (AC1)' do
      get "#{export_url}.csv", params: { mode: 'all' }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:success)
      expect(response.headers['Content-Disposition']).to include("products-#{Time.zone.today.iso8601}.csv")
      expect(exported_skus).to eq([wiper.sku, filter.sku, oil.sku, *oil.variants.map(&:sku)])

      get "#{export_url}.xlsx", params: { mode: 'all' }, headers: admin.create_new_auth_token
      expect(response.body).to start_with('PK')
      expect(response.headers['Content-Disposition']).to include('.xlsx')
    end

    it 'exports the chosen products, ignoring those of another agent or account (AC1, AC4)' do
      get "#{export_url}.csv", params: { mode: 'selected', ids: [oil.variants.second.id, wiper.id, other_product.id] },
                               headers: admin.create_new_auth_token

      expect(exported_skus).to eq([wiper.sku, oil.sku, oil.variants.second.sku])
    end

    it 'exports every product the search finds, on all pages of the list (AC1)' do
      stub_const('Api::V1::Accounts::AiAgents::ProductsController::RESULTS_PER_PAGE', 1)
      other_product

      get "#{export_url}.csv", params: { mode: 'filtered', q: 'fil' }, headers: admin.create_new_auth_token
      expect(exported_skus).to eq([filter.sku])

      get "#{export_url}.csv", params: { mode: 'filtered', q: '4l' }, headers: admin.create_new_auth_token
      expect(exported_skus).to eq([oil.sku, *oil.variants.map(&:sku)])

      get "#{export_url}.csv", params: { mode: 'filtered', q: 'shl-1' }, headers: admin.create_new_auth_token
      expect(exported_skus).to eq(%w[SHL SHL-1 SHL-2])
    end

    it 'refuses an unknown format or mode, and a selection without ids' do
      requests = [["#{export_url}.xls", { mode: 'all' }], ["#{export_url}.csv", { mode: 'archived' }], ["#{export_url}.csv", { mode: 'selected' }]]
      requests.each do |url, params|
        get url, params: params, headers: admin.create_new_auth_token
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    it 'returns unauthorized for agents (AC4)' do
      get "#{export_url}.csv", params: { mode: 'all' }, headers: agent.create_new_auth_token

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'categories (#321)' do
    let(:oil) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli') }
    let(:service) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Layanan') }
    let!(:helix) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'HLX', name: 'Helix', category: oil) }
    let!(:rimula) { create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'RML', name: 'Rimula', category: oil, variant_names: %w[1L 4L]) }
    let!(:tune_up) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'TUN', name: 'Tune Up', category: service) }
    let!(:wiper) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'WPR', name: 'Wiper') }
    let(:foreign_category) { create(:ai_agent_product_option, ai_agent: create(:ai_agent, account: account), kind: 'category', name: 'Oli') }

    def listed(params)
      get base_url, params: params, headers: admin.create_new_auth_token, as: :json
      response.parsed_body
    end

    it 'lists the products of a category, or those without one, with the counts of the list before that filter (AC1–AC3)' do
      counts = { oil.id.to_s => 2, service.id.to_s => 1, 'none' => 1 }
      expect(listed(page: 1)['meta']).to eq('count' => 4, 'current_page' => 1, 'category_counts' => counts)

      body = listed(page: 1, category_id: oil.id)
      expect(body['payload'].pluck('id')).to eq([rimula.id, helix.id])
      expect(body['payload'].first['variants'].pluck('variant_name')).to eq(%w[1L 4L])
      expect(body['meta']).to eq('count' => 2, 'current_page' => 1, 'category_counts' => counts)

      expect(listed(page: 1, category_id: 'none')['payload'].pluck('id')).to eq([wiper.id])
    end

    it 'keeps the category with the search, on the archived list, and on the list without pages (AC4)' do
      body = listed(page: 1, category_id: oil.id, q: '4l')
      expect(body['payload'].pluck('id')).to eq([rimula.id])
      expect(body['meta']['category_counts']).to eq(oil.id.to_s => 1)

      AiAgents::Catalog::Lifecycle.new(tune_up).archive!
      body = listed(page: 1, status: 'archived', category_id: service.id)
      expect(body['payload'].pluck('id')).to eq([tune_up.id])
      expect(body['meta']['category_counts']).to eq(service.id.to_s => 1)
      expect(listed(page: 1, category_id: service.id)['payload']).to be_empty

      body = listed(category_id: oil.id)
      expect(body['payload'].pluck('id')).to eq([rimula.id, helix.id])
      expect(body).not_to have_key('meta')
    end

    it 'refuses a category of another agent, an option of another kind, and one that does not exist (AC5)' do
      [foreign_category.id, brand.id, 0, 'oli'].each do |category_id|
        get base_url, params: { page: 1, category_id: category_id }, headers: admin.create_new_auth_token, as: :json

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body['error']).to eq('Invalid category')
      end
    end

    describe 'POST bulk_update_category' do
      it 'sets the category of each chosen product, with its history and training, and rejects variants and products the rules refuse (AC8)' do
        archived = create(:ai_agent_product, ai_agent: ai_agent).tap { |product| AiAgents::Catalog::Lifecycle.new(product).archive! }
        foreign = create(:ai_agent_product, ai_agent: create(:ai_agent, account: account))
        variant = rimula.variants.first
        Redis::Alfred.delete(format(Redis::Alfred::AI_AGENT_TRAINING_SCHEDULED, id: ai_agent.id))

        expect do
          post "#{base_url}/bulk_update_category", params: { ids: [helix.id, wiper.id, rimula.id, variant.id, archived.id, foreign.id],
                                                             category_id: service.id },
                                                   headers: admin.create_new_auth_token, as: :json
        end.to have_enqueued_job(AiAgents::IndexKnowledgeJob)

        expect(response).to have_http_status(:success)
        expect(response.parsed_body).to match(
          'updated' => [helix.id, rimula.id, wiper.id],
          'rejected' => [{ 'id' => variant.id, 'message' => match(/A variant has the category of its variable product/) },
                         { 'id' => archived.id, 'message' => match(/Archived products cannot be changed/) }]
        )
        expect([helix, rimula, wiper, archived].map { |product| product.reload.category }).to eq([service, service, service, nil])
        expect(foreign.reload.category_id).to be_nil
        expect(helix.audits.last).to have_attributes(action: 'update', user: admin, audited_changes: { 'category_id' => [oil.id, service.id] })
      end

      it 'leaves the chosen products without a category with none' do
        post "#{base_url}/bulk_update_category", params: { ids: [helix.id, rimula.id], category_id: 'none' }, headers: admin.create_new_auth_token,
                                                 as: :json

        expect(response.parsed_body).to eq('updated' => [helix.id, rimula.id], 'rejected' => [])
        expect([helix.reload.category_id, rimula.reload.category_id]).to eq([nil, nil])
      end

      it 'requires ids and a category of this AI agent' do
        requests = [{ category_id: service.id }, { ids: [helix.id] }, { ids: [helix.id], category_id: foreign_category.id }]
        requests.each do |params|
          post "#{base_url}/bulk_update_category", params: params, headers: admin.create_new_auth_token, as: :json

          expect(response).to have_http_status(:unprocessable_entity)
        end
        expect(helix.reload.category).to eq(oil)
      end

      it 'returns unauthorized for agents (AC10)' do
        post "#{base_url}/bulk_update_category", params: { ids: [helix.id], category_id: service.id }, headers: agent.create_new_auth_token, as: :json

        expect(response).to have_http_status(:unauthorized)
        expect(helix.reload.category).to eq(oil)
      end
    end

    it 'exports every product of the category, with the search too, as Filtered (AC9)' do
      export = lambda do |params|
        get "#{base_url}/export.csv", params: params.merge(mode: 'filtered'), headers: admin.create_new_auth_token
        CSV.parse(response.body, headers: true).pluck('sku')
      end

      expect(export.call(category_id: oil.id)).to eq([rimula.sku, *rimula.variants.map(&:sku), helix.sku])
      expect(export.call(category_id: oil.id, q: 'hlx')).to eq([helix.sku])
      expect(export.call(category_id: 'none')).to eq([wiper.sku])

      get "#{base_url}/export.csv", params: { mode: 'filtered', category_id: foreign_category.id }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
