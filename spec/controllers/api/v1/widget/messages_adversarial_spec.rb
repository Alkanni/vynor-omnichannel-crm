require 'rails_helper'

# Adversarial QA of the public widget messages API (#409, #413): empty, extreme, and malformed content and tokens.
RSpec.describe 'Widget messages API under adversarial input', type: :request do
  let(:account) { create(:account) }
  let(:web_widget) { create(:channel_widget, account: account) }
  let(:contact) { create(:contact, account: account, email: nil) }
  let(:contact_inbox) { create(:contact_inbox, contact: contact, inbox: web_widget.inbox) }
  let!(:conversation) { create(:conversation, contact: contact, account: account, inbox: web_widget.inbox, contact_inbox: contact_inbox) }
  let(:token) { Widget::TokenService.new(payload: { source_id: contact_inbox.source_id, inbox_id: web_widget.inbox.id }).generate_token }
  let(:customer_messages) { conversation.messages.incoming }

  def send_message(content, auth_token = token)
    post api_v1_widget_messages_url, params: { website_token: web_widget.website_token, message: { content: content } },
                                     headers: { 'X-Auth-Token' => auth_token }, as: :json
  end

  it 'shows an empty history for a new conversation' do
    get api_v1_widget_messages_url, params: { website_token: web_widget.website_token }, headers: { 'X-Auth-Token' => token }, as: :json

    expect(response.parsed_body['payload']).to eq([])
  end

  it 'refuses content longer than 150,000 characters' do
    send_message('a' * 150_001)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(customer_messages.count).to eq(0)
  end

  it 'saves a message once when it is retried with the same echo id' do
    2.times do
      post api_v1_widget_messages_url, params: { website_token: web_widget.website_token, message: { content: 'Halo', echo_id: 'temp-1' } },
                                       headers: { 'X-Auth-Token' => token }, as: :json
    end

    expect(customer_messages.where(content: 'Halo').count).to eq(1)
  end

  it 'saves nothing for a garbled token or an unknown website token' do
    send_message('Halo', 'garbage.token.value')
    expect(response).to have_http_status(:not_found)

    post api_v1_widget_messages_url, params: { website_token: 'unknown', message: { content: 'Halo' } },
                                     headers: { 'X-Auth-Token' => token }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(Message.incoming.count).to eq(0)
  end

  it 'refuses content with a NUL byte' do
    send_message("a\u0000b")

    expect(response.parsed_body['error']).to eq('content must be text without NUL bytes')
    expect(customer_messages.count).to eq(0)
  end

  it 'opens no conversation for a refused first message' do
    conversation.destroy!

    expect { send_message('   ') }.not_to change(Conversation, :count)
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'keeps a message with an attachment and no text' do
    post api_v1_widget_messages_url,
         params: { website_token: web_widget.website_token,
                   message: { attachments: [fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png')] } },
         headers: { 'X-Auth-Token' => token }

    expect(response).to have_http_status(:success)
    expect(customer_messages.sole.attachments.count).to eq(1)
  end

  [['spaces', '   '], ['empty text', ''], ['a list', %w[a b]]].each do |label, content|
    it "refuses #{label} as content" do
      send_message(content)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(customer_messages.count).to eq(0)
    end
  end
end
