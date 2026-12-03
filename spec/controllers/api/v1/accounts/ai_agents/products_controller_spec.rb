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

    it 'returns a page of the products with page, with their count' do
      stub_const('Api::V1::Accounts::AiAgents::ProductsController::RESULTS_PER_PAGE', 2)
      products = create_list(:ai_agent_product, 3, ai_agent: ai_agent)

      get base_url, params: { page: 2 }, headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].pluck('id')).to eq([products.first.id])
      expect(response.parsed_body['meta']).to eq('count' => 3, 'current_page' => 2)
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

    it 'generates the SKU when it is blank and leaves weight out' do
      post base_url, params: { sku: '', name: 'Konsultasi', price: '', price_type: 'contact_for_price', stock: '', weight: '100' },
                     headers: admin.create_new_auth_token

      expect(response).to have_http_status(:success)
      expect(ai_agent.products.last).to have_attributes(name: 'Konsultasi', sku: match(/\APRD-[A-Z0-9]{8}\z/), price: nil, stock: nil)
      expect(response.parsed_body).not_to have_key('weight')
      expect(AiAgent::Product.connection.select_value("SELECT weight FROM ai_agent_products WHERE id = #{ai_agent.products.last.id}")).to be_nil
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

  describe 'DELETE destroy' do
    it 'deletes the product' do
      product = create(:ai_agent_product, ai_agent: ai_agent)

      delete "#{base_url}/#{product.id}", headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(AiAgent::Product.exists?(product.id)).to be(false)
    end
  end

  describe 'POST bulk_destroy' do
    it 'deletes only the selected products of this AI agent' do
      selected = create_list(:ai_agent_product, 2, ai_agent: ai_agent)
      kept = create(:ai_agent_product, ai_agent: ai_agent)
      foreign = create(:ai_agent_product, ai_agent: create(:ai_agent, account: account))

      post "#{base_url}/bulk_destroy", params: { ids: selected.map(&:id) + [foreign.id] }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(ai_agent.products.pluck(:id)).to eq([kept.id])
      expect(AiAgent::Product.exists?(foreign.id)).to be(true)
    end

    it 'requires ids' do
      post "#{base_url}/bulk_destroy", headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns unauthorized for agents' do
      product = create(:ai_agent_product, ai_agent: ai_agent)

      post "#{base_url}/bulk_destroy", params: { ids: [product.id] }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(AiAgent::Product.exists?(product.id)).to be(true)
    end
  end
end
