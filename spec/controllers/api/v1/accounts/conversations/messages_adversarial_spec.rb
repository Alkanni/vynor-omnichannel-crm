require 'rails_helper'

# Adversarial QA of staff replies (#409, #413): repeated sends, empty and extreme content, and bad credentials.
RSpec.describe 'Conversation messages API under adversarial input', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:channel) do
    create(:channel_whatsapp, account: account, provider: 'whatsapp_cloud', validate_provider_config: false, sync_templates: false)
  end
  let(:conversation) { create(:conversation, account: account, inbox: channel.inbox) }
  let(:url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/messages" }
  let(:headers) { agent.create_new_auth_token }
  let(:replies) { conversation.messages.outgoing }

  before { create(:inbox_member, user: agent, inbox: channel.inbox) }

  def send_reply_jobs
    ActiveJob::Base.queue_adapter.enqueued_jobs.count { |job| job['job_class'] == 'SendReplyJob' }
  end

  it 'saves and delivers two replies with the same text but different echo ids' do
    post url, params: { content: 'Siap', echo_id: 'first-send' }, headers: headers, as: :json
    post url, params: { content: 'Siap', echo_id: 'second-send' }, headers: headers, as: :json

    expect(replies.where(content: 'Siap').count).to eq(2)
    expect(send_reply_jobs).to eq(2)
  end

  it 'refuses content longer than 150,000 characters and content with a NUL byte' do
    post url, params: { content: 'a' * 150_001 }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    post url, params: { content: "a\u0000b" }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(replies.count).to eq(0)
  end

  it 'answers not found for a conversation that does not exist' do
    post "/api/v1/accounts/#{account.id}/conversations/undefined/messages", params: { content: 'Halo' }, headers: headers, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it 'refuses a reply with an expired token without saving it' do
    expired = headers

    travel(DeviseTokenAuth.token_lifespan + 1.minute) { post url, params: { content: 'Halo' }, headers: expired, as: :json }

    expect(response).to have_http_status(:unauthorized)
    expect(replies.count).to eq(0)
  end

  [['spaces', '   '], ['empty text', ''], ['no content', nil]].each do |label, content|
    it "refuses a reply of #{label} without attachments" do
      post url, params: { content: content }.compact, headers: headers, as: :json

      expect(response.parsed_body['error']).to eq('A text message needs content or an attachment')
      expect(replies.count).to eq(0)
    end
  end

  [['a list', %w[a b]], ['an object', { 'a' => 1 }], ['a number', 5]].each do |label, content|
    it "refuses #{label} as content" do
      post url, params: { content: content }, headers: headers, as: :json

      expect(response.parsed_body['error']).to eq('content must be text without NUL bytes')
      expect(replies.count).to eq(0)
    end
  end

  it 'keeps a reply with an attachment and no text, and bot content types and templates without text' do
    post url, params: { attachments: [fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png')] }, headers: headers
    expect(response).to have_http_status(:success)

    post url, params: { content_type: 'input_select', content_attributes: { items: [{ title: 'Ya', value: 'ya' }] } }, headers: headers, as: :json
    expect(response).to have_http_status(:success)

    post url, params: { template_params: { name: 'promo', category: 'MARKETING', language: 'id', processed_params: {} } }, headers: headers, as: :json
    expect(response).to have_http_status(:success)
    expect(replies.count).to eq(3)
  end
end
