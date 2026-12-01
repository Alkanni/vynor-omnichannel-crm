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

    it 'takes the open conversations of the chosen scope over when turning the AI agent on' do
      connection.inactive!

      patch url, params: { status: 'active', takeover: 'all' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(connection.reload).to have_attributes(status: 'active', generation: 1)
      expect(AiAgents::TakeoverJob).to have_been_enqueued.with(connection, 1, 'all', admin)
    end

    it 'returns the conversations it took over when turning the AI agent off' do
      patch url, params: { status: 'inactive' }, headers: admin.create_new_auth_token, as: :json

      expect(AiAgents::RestoreJob).to have_been_enqueued.with(connection, 1, admin)
    end

    it 'rejects a takeover scope other than none, unassigned, or all' do
      connection.inactive!

      patch url, params: { status: 'active', takeover: 'everything' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to eq('Takeover must be none, unassigned, or all')
      expect(connection.reload).to be_inactive
      expect(AiAgents::TakeoverJob).not_to have_been_enqueued
    end
  end

  describe 'GET open_conversations' do
    before do
      connection.inactive!
      create_list(:conversation, 2, account: account, inbox: inbox)
      create(:conversation, account: account, inbox: inbox, assignee: agent)
      create(:conversation, account: account, inbox: inbox).resolved!
      create(:conversation, account: account)
    end

    it 'counts the open conversations without an assignee and those people handle' do
      get "#{url}/open_conversations", headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to eq('unassigned' => 2, 'assigned' => 1)
    end

    it 'returns unauthorized for agents' do
      get "#{url}/open_conversations", headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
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
