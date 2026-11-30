require 'rails_helper'

RSpec.describe 'AI Agent inboxes API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:ai_agent) { create(:ai_agent, account: account, name: 'Sales AI') }
  let(:inbox) { create(:inbox, account: account) }
  let!(:connection) { create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox) }
  let(:url) { "/api/v1/accounts/#{account.id}/ai_agents/#{ai_agent.id}/inboxes/#{inbox.id}" }

  describe 'PATCH update' do
    it 'turns the AI agent off and on for the inbox and returns the inbox with the status' do
      patch url, params: { status: 'inactive' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(connection.reload).to be_inactive
      expect(response.parsed_body).to include('id' => inbox.id, 'ai_agent' => { 'id' => ai_agent.id, 'name' => 'Sales AI', 'status' => 'inactive' })

      patch url, params: { status: 'active' }, headers: admin.create_new_auth_token, as: :json

      expect(connection.reload).to be_active
      expect(response.parsed_body.dig('ai_agent', 'status')).to eq('active')
    end

    it 'rejects a status other than active or inactive' do
      patch url, params: { status: 'paused' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to eq('Status must be active or inactive')
      expect(connection.reload).to be_active
    end

    it 'returns not found for an inbox the AI agent is not connected to' do
      other_inbox = create(:inbox, account: account)

      patch "/api/v1/accounts/#{account.id}/ai_agents/#{ai_agent.id}/inboxes/#{other_inbox.id}",
            params: { status: 'inactive' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:not_found)
    end

    it 'leaves the other inboxes of the AI agent alone' do
      other_connection = create(:ai_agent_inbox, ai_agent: ai_agent, inbox: create(:inbox, account: account))

      patch url, params: { status: 'inactive' }, headers: admin.create_new_auth_token, as: :json

      expect(other_connection.reload).to be_active
    end

    it 'returns unauthorized for agents' do
      patch url, params: { status: 'inactive' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(connection.reload).to be_active
    end
  end

  describe 'GET inboxes' do
    it 'lists the AI agent and its status with each connected inbox' do
      create(:inbox_member, inbox: inbox, user: agent)
      unconnected = create(:inbox, account: account)
      create(:inbox_member, inbox: unconnected, user: agent)
      connection.inactive!

      get "/api/v1/accounts/#{account.id}/inboxes", headers: agent.create_new_auth_token, as: :json

      payload = response.parsed_body['payload'].index_by { |item| item['id'] }
      expect(payload[inbox.id]['ai_agent']).to eq('id' => ai_agent.id, 'name' => 'Sales AI', 'status' => 'inactive')
      expect(payload[unconnected.id]).not_to have_key('ai_agent')
    end
  end
end
