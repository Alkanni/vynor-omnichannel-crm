require 'rails_helper'

# Adversarial QA of conversation and contact lists and status changes (#409, #413).
RSpec.describe 'Conversations API under adversarial input', type: :request do
  let(:account) { create(:account) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:conversation) { create(:conversation, account: account, status: :open) }
  let(:headers) { administrator.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}" }
  let(:toggle_status) { "#{base}/conversations/#{conversation.display_id}/toggle_status" }
  let(:invalid_pages) { %w[0 -1 abc 10001 100000000000000000000] }

  it 'lists no conversations and no contacts for an empty account' do
    get "#{base}/conversations", headers: headers, as: :json
    expect(response.parsed_body['data']).to include('payload' => [], 'meta' => include('all_count' => 0))

    get "#{base}/contacts", headers: headers, as: :json
    expect(response.parsed_body['payload']).to eq([])
  end

  it 'refuses another account and an expired token' do
    get "/api/v1/accounts/#{create(:account).id}/conversations", headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)

    expired = headers
    travel(DeviseTokenAuth.token_lifespan + 1.minute) { get "#{base}/conversations", headers: expired, as: :json }
    expect(response).to have_http_status(:unauthorized)
  end

  it 'resolves a conversation once when the status change is sent twice' do
    2.times { post toggle_status, params: { status: 'resolved' }, headers: headers, as: :json }

    expect(response).to have_http_status(:success)
    expect(conversation.reload).to be_resolved
  end

  it 'refuses an unknown status without changing the conversation' do
    ['bogus', ['open'], 1].each do |status|
      post toggle_status, params: { status: status }, headers: headers, as: :json

      expect(response.parsed_body['error']).to eq('status must be open, resolved, pending or snoozed'), status.inspect
    end
    expect(conversation.reload).to be_open
  end

  it 'snoozes until a valid Unix time' do
    snooze_until = 2.days.from_now.to_i

    post toggle_status, params: { status: 'snoozed', snoozed_until: snooze_until }, headers: headers, as: :json

    expect(response).to have_http_status(:success)
    expect(conversation.reload.snoozed_until.to_i).to eq(snooze_until)
  end

  it 'refuses an unreadable or too distant snooze time without snoozing' do
    ['garbage', '', '-5', Time.utc(2101).to_i].each do |snoozed_until|
      post toggle_status, params: { status: 'snoozed', snoozed_until: snoozed_until }, headers: headers, as: :json

      expect(response.parsed_body['error']).to eq('snoozed_until must be a Unix time in seconds before 2101'), snoozed_until.inspect
    end
    expect(conversation.reload).to be_open
  end

  %w[conversations contacts].each do |list|
    it "refuses a #{list} page outside 1 to 10,000 and lists the first page without one" do
      invalid_pages.each do |page|
        get "#{base}/#{list}", params: { page: page }, headers: headers, as: :json

        expect(response.parsed_body['error']).to eq('Invalid page'), page
      end
      get "#{base}/#{list}", params: { page: '1' }, headers: headers, as: :json
      expect(response).to have_http_status(:success)
    end
  end
end
