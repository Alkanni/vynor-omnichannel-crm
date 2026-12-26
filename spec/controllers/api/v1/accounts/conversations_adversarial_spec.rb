require 'rails_helper'

# Adversarial QA of conversation and contact lists and status changes (#409). Examples marked pending reproduce an
# open bug and fail loudly once it is fixed.
RSpec.describe 'Conversations API under adversarial input', type: :request do
  let(:account) { create(:account) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:conversation) { create(:conversation, account: account, status: :open) }
  let(:headers) { administrator.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}" }
  let(:toggle_status) { "#{base}/conversations/#{conversation.display_id}/toggle_status" }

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

  it 'refuses an unknown status without changing the conversation', pending: "Bug #413: ArgumentError 'bogus' is not a valid status (500)" do
    post toggle_status, params: { status: 'bogus' }, headers: headers, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(conversation.reload).to be_open
  end

  it 'refuses an unreadable snooze time without snoozing', pending: 'Bug #413: Date::Error invalid date (500)' do
    post toggle_status, params: { status: 'snoozed', snoozed_until: 'garbage' }, headers: headers, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(conversation.reload).to be_open
  end

  %w[conversations contacts].each do |list|
    it "does not fail on a #{list} page beyond the offset range", pending: 'Bug #413: PG::NumericValueOutOfRange (500)' do
      get "#{base}/#{list}", params: { page: '100000000000000000000' }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity).or have_http_status(:ok)
    end
  end
end
