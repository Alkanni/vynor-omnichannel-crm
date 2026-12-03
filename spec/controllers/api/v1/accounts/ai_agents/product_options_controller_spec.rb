require 'rails_helper'

RSpec.describe 'AI Agent product options API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:ai_agent) { create(:ai_agent, account: account) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/ai_agents/#{ai_agent.id}/product_options" }

  describe 'GET index' do
    it 'returns the options of the AI agent by name, of one kind with kind, matching q' do
      shell = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'shell')
      castrol = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Castrol')
      liter = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
      create(:ai_agent_product_option, ai_agent: create(:ai_agent, account: account), name: 'Lain')

      get base_url, headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].pluck('id')).to eq([castrol.id, liter.id, shell.id])
      expect(response.parsed_body['payload'].first).to eq('id' => castrol.id, 'kind' => 'brand', 'name' => 'Castrol')

      get base_url, params: { kind: 'brand', q: 'SHE' }, headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].pluck('id')).to eq([shell.id])
    end

    it 'rejects an unknown kind' do
      get base_url, params: { kind: 'color' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'POST create' do
    it 'creates an option, refusing a name the kind has already regardless of case' do
      post base_url, params: { kind: 'brand', name: ' Shell ' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('kind' => 'brand', 'name' => 'Shell')
      expect(ai_agent.product_options.sole.audits.sole).to have_attributes(action: 'create', user: admin)

      post base_url, params: { kind: 'brand', name: 'shell' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to eq(['name'])
    end
  end

  describe 'PATCH update' do
    it 'renames the option, which the products that use it show' do
      option = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli')
      product = create(:ai_agent_product, ai_agent: ai_agent, category: option)

      patch "#{base_url}/#{option.id}", params: { name: 'Oli Mesin', kind: 'brand' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(option.reload).to have_attributes(name: 'Oli Mesin', kind: 'category')
      expect(product.reload.category.name).to eq('Oli Mesin')
      expect(option.audits.last).to have_attributes(user: admin, audited_changes: { 'name' => ['Oli', 'Oli Mesin'] })
    end

    it 'returns not found for an option of another AI agent, without changing it' do
      option = create(:ai_agent_product_option, ai_agent: create(:ai_agent, account: account), name: 'Oli')

      patch "#{base_url}/#{option.id}", params: { name: 'Baru' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:not_found)
      expect(option.reload.name).to eq('Oli')
    end
  end

  describe 'DELETE destroy' do
    it 'deletes an option no product uses and refuses one in use' do
      used = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell')
      create(:ai_agent_product, ai_agent: ai_agent, brand: used)
      unused = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Castrol')

      delete "#{base_url}/#{used.id}", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to include('Shell is used by products')

      delete "#{base_url}/#{unused.id}", headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:success)
      expect(ai_agent.product_options.pluck(:id)).to eq([used.id])
    end
  end

  it 'returns unauthorized for agents on every action, without changes' do
    option = create(:ai_agent_product_option, ai_agent: ai_agent, name: 'Shell')
    headers = agent.create_new_auth_token

    get base_url, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    post base_url, params: { kind: 'brand', name: 'Castrol' }, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    patch "#{base_url}/#{option.id}", params: { name: 'Baru' }, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    delete "#{base_url}/#{option.id}", headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(ai_agent.product_options.pluck(:name)).to eq(['Shell'])
  end
end
