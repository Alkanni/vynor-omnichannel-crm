require 'rails_helper'

# Conversation lists load their message data through Conversations::MessageSummaryLoader and preload what the
# conversation payload reads, so the number of SQL statements of a list must not grow with its conversations.
RSpec.describe 'Conversation list queries', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account) }
  let(:ai_agent) { create(:ai_agent, account: account) }
  let(:status_filter) { { payload: [{ attribute_key: 'status', filter_operator: 'equal_to', values: %w[open pending] }] } }

  before { create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox) }

  # Each conversation has its own assignee, so per-assignee lookups would grow with the list too
  def create_conversation
    assignee = create(:user, account: account, role: :agent)
    conversation = create(:conversation, account: account, inbox: inbox, contact: contact, assignee: assignee, agent_last_seen_at: 1.hour.ago)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, sender: contact)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :outgoing, sender: assignee)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :activity, sender: nil)
    conversation
  end

  def statement_count(&)
    count = 0
    callback = ->(_name, _start, _finish, _id, payload) { count += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record', &)
    expect(response).to have_http_status(:success)
    count
  end

  shared_examples 'a list whose queries do not grow with its conversations' do |payload_path|
    it 'runs the same number of statements for 2 and for 5 conversations' do
      2.times { create_conversation }
      request_list
      for_two = statement_count { request_list }
      expect(response.parsed_body.dig(*payload_path).size).to eq(2)

      3.times { create_conversation }
      for_five = statement_count { request_list }
      expect(response.parsed_body.dig(*payload_path).size).to eq(5)

      expect(for_five).to eq(for_two)
    end
  end

  describe 'GET /api/v1/accounts/{account.id}/conversations' do
    def request_list
      get "/api/v1/accounts/#{account.id}/conversations", params: { status: 'all' }, headers: admin.create_new_auth_token, as: :json
    end

    it_behaves_like 'a list whose queries do not grow with its conversations', %w[data payload]

    it 'renders each conversation as the conversation renders alone' do
      without_messages = create(:conversation, account: account, inbox: inbox, contact: contact)
      activity_only = create(:conversation, account: account, inbox: inbox, contact: contact, agent_last_seen_at: nil)
      create(:message, account: account, inbox: inbox, conversation: activity_only, message_type: :activity, sender: nil)
      never_seen = create_conversation.tap { |conversation| conversation.update!(agent_last_seen_at: nil) }
      answered_by_ai = create_conversation.tap(&:pending!)
      open_for_humans = create_conversation.tap(&:open!)
      conversations = [without_messages, activity_only, never_seen, answered_by_ai, open_for_humans]

      request_list
      list = response.parsed_body.dig('data', 'payload').index_by { |conversation| conversation['id'] }

      expect(list[answered_by_ai.display_id].dig('meta', 'ai_agent')).to eq('id' => ai_agent.id, 'name' => ai_agent.name, 'active' => true)
      expect(list[open_for_humans.display_id].dig('meta', 'ai_agent', 'active')).to be(false)
      expect(list[never_seen.display_id]['unread_count']).to eq(1)
      expect(list[activity_only.display_id]['last_non_activity_message']).to be_nil
      expect(list[without_messages.display_id]['messages']).to eq([])
      conversations.each do |conversation|
        get "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}", headers: admin.create_new_auth_token, as: :json

        expect(list[conversation.display_id]).to eq(response.parsed_body)
      end
    end
  end

  describe 'POST /api/v1/accounts/{account.id}/conversations/filter' do
    def request_list
      post "/api/v1/accounts/#{account.id}/conversations/filter", headers: admin.create_new_auth_token, params: status_filter, as: :json
    end

    it_behaves_like 'a list whose queries do not grow with its conversations', %w[payload]
  end

  describe 'GET /api/v1/accounts/{account.id}/contacts/{contact.id}/conversations' do
    def request_list
      get "/api/v1/accounts/#{account.id}/contacts/#{contact.id}/conversations", headers: admin.create_new_auth_token, as: :json
    end

    it 'reads messages with the same number of statements for 2 and for 5 conversations' do
      message_statements = lambda do
        statements = []
        callback = ->(_name, _start, _finish, _id, payload) { statements << payload[:sql] if payload[:sql].include?('FROM "messages"') }
        ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') { request_list }
        statements.size
      end
      2.times { create_conversation }
      for_two = message_statements.call

      3.times { create_conversation }
      for_five = message_statements.call

      expect(response.parsed_body['payload'].size).to eq(5)
      expect(for_five).to eq(for_two)
    end
  end
end
