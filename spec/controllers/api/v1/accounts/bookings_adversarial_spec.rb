require 'rails_helper'

# Adversarial QA of the staff bookings API (#409): empty and extreme input, repeated submits, stale versions, bad
# credentials, and empty data. Examples marked pending reproduce an open bug and fail loudly once it is fixed.
RSpec.describe 'Bookings API under adversarial input', type: :request do
  let(:account) { create(:account) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:url) { "/api/v1/accounts/#{account.id}/bookings" }
  let(:headers) { administrator.create_new_auth_token }
  let(:new_booking) do
    { conversation_id: conversation.display_id, service: 'Cuci salon', customer_name: 'Budi', scheduled_at: '2027-01-05T03:00:00Z' }
  end

  before { account.enable_features!('bookings') }

  describe 'empty and extreme input' do
    it 'refuses a service of spaces and a missing or unreadable time without recording a booking' do
      post url, params: new_booking.merge(service: '   '), headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to eq(['service'])

      post url, params: new_booking.except(:scheduled_at), headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to eq(['scheduled_at'])

      post url, params: new_booking.merge(scheduled_at: 'besok jam 10'), headers: headers, as: :json
      expect(response.parsed_body).to eq('error' => 'Invalid time')
      expect(Booking.count).to eq(0)
    end

    it 'keeps notes of 5,000 characters and refuses 5,001' do
      post url, params: new_booking.merge(notes: 'a' * 5_001), headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['attributes']).to eq(['notes'])

      post url, params: new_booking.merge(notes: 'a' * 5_000), headers: headers, as: :json
      expect(response).to have_http_status(:created)
      expect(Booking.sole.notes.length).to eq(5_000)
    end

    it 'refuses fields that are not text and details that are not names with text' do
      [{ service: 5 }, { details: { 'Plat' => { 'nomor' => 'B 1' } } }, { details: 'B 1' },
       { details: { '' => 'B 1' } }].each do |fields|
        post url, params: new_booking.merge(fields), headers: headers, as: :json

        expect(response.parsed_body).to eq('error' => 'Invalid fields'), fields.inspect
      end
      expect(Booking.count).to eq(0)
    end

    it 'refuses unknown filters and treats a negative or unreadable page as the first page' do
      create(:booking, account: account, conversation: conversation)

      { status: 'bogus', review: 'bogus', sort: 'bogus;drop', from: 'kemarin', q: ['a'] }.each do |name, value|
        get url, params: { name => value }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_entity), name.to_s
      end
      %w[-5 abc 0].each do |page|
        get url, params: { page: page }, headers: headers, as: :json

        expect(response.parsed_body['payload'].size).to eq(1), page
      end
    end

    it 'searches LIKE wildcards literally' do
      percent = create(:booking, account: account, conversation: conversation, notes: 'Diskon 50%')
      create(:booking, account: account, conversation: conversation, notes: 'Tanpa diskon')

      get url, params: { q: '%' }, headers: headers, as: :json
      expect(response.parsed_body['payload'].pluck('id')).to eq([percent.id])

      get url, params: { q: '_' }, headers: headers, as: :json
      expect(response.parsed_body['payload']).to eq([])
    end

    it 'finds nothing for an id or contact beyond the integer range' do
      get "#{url}/100000000000000000000/history", headers: headers, as: :json
      expect(response).to have_http_status(:not_found)

      get url, params: { contact_id: '100000000000000000000' }, headers: headers, as: :json
      expect(response.parsed_body['payload']).to eq([])
    end

    it 'does not fail on a page beyond the offset range', pending: 'Bug #412: PG::NumericValueOutOfRange (500)' do
      get url, params: { page: '100000000000000000000' }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity).or have_http_status(:ok)
    end

    it 'refuses a range start beyond the database time range', pending: 'Bug #412: PG::DatetimeFieldOverflow (500)' do
      get url, params: { from: '300000-01-01T00:00:00Z' }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'refuses a search with a NUL byte', pending: 'Bug #412: ArgumentError string contains null byte (500)' do
      get url, params: { q: "a\u0000b" }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'refuses a booking beyond the database time range', pending: 'Bug #412: PG::DatetimeFieldOverflow (500)' do
      post url, params: new_booking.merge(scheduled_at: '300000-01-01T00:00:00Z'), headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'refuses a booking in the year 0000', pending: 'Bug #412: recorded as confirmed (201)' do
      post url, params: new_booking.merge(scheduled_at: '0000-01-01T00:00:00Z'), headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(Booking.count).to eq(0)
    end

    it 'refuses notes with a NUL byte', pending: 'Bug #412: ArgumentError string contains null byte (500)' do
      post url, params: new_booking.merge(notes: "a\u0000b"), headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'refuses a detail of a million characters', pending: 'Bug #412: recorded without a length limit (201)' do
      post url, params: new_booking.merge(details: { 'Catatan' => 'a' * 1_000_000 }), headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(Booking.count).to eq(0)
    end

    it 'refuses two thousand details', pending: 'Bug #412: recorded without a field limit (201)' do
      post url, params: new_booking.merge(details: (1..2_000).to_h { |index| ["Field #{index}", 'x'] }), headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(Booking.count).to eq(0)
    end

    it 'refuses a list of conversations', pending: 'Bug #412: recorded in one of the listed conversations (201)' do
      post url, params: new_booking.merge(conversation_id: [conversation.display_id, 2]), headers: headers, as: :json

      expect(response.parsed_body).to eq('error' => 'Invalid conversation')
    end
  end

  describe 'repeated submits, lost responses, and stale versions' do
    it 'records one booking when the same booking is submitted again, as after a double click or a lost response' do
      2.times { post url, params: new_booking, headers: headers, as: :json }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error_code']).to eq('booking_slot_taken')
      expect(Booking.count).to eq(1)
    end

    it 'keeps the first of two edits made on the same version' do
      booking = create(:booking, account: account, conversation: conversation)

      patch "#{url}/#{booking.id}", params: { version: 1, service: 'Ganti oli' }, headers: headers, as: :json
      expect(response).to have_http_status(:success)
      patch "#{url}/#{booking.id}", params: { version: 1, service: 'Spooring' }, headers: headers, as: :json

      expect(response.parsed_body['error_code']).to eq('booking_version_conflict')
      expect(booking.reload).to have_attributes(service: 'Ganti oli', version: 2)
    end

    it 'cancels once and answers a repeated cancellation as done, as after a double click or a lost response' do
      booking = create(:booking, account: account, conversation: conversation)
      cancel = { version: 1, status: 'cancelled', cancel_reason: 'Pelanggan berhalangan' }

      expect { 2.times { patch "#{url}/#{booking.id}", params: cancel, headers: headers, as: :json } }
        .to change { conversation.messages.activity.count }.by(1)

      expect(response).to have_http_status(:success)
      expect(booking.reload).to have_attributes(status: 'cancelled', version: 2)
      expect(booking.audits.where(comment: 'Pelanggan berhalangan').count).to eq(1)
    end

    it 'refuses a check of a version someone else changed meanwhile' do
      booking = create(:booking, account: account, conversation: conversation)
      booking.edit!({ service: 'Ganti oli' }, 1, administrator)

      post "#{url}/#{booking.id}/review", params: { version: 1 }, headers: headers, as: :json

      expect(response.parsed_body['error_code']).to eq('booking_version_conflict')
      expect(booking.reload.status).to be_nil
    end

    it 'refuses blank, oversized, and missing cancel reasons without cancelling' do
      booking = create(:booking, account: account, conversation: conversation)

      ['   ', nil, 'a' * 1_001].each do |reason|
        patch "#{url}/#{booking.id}", params: { version: 1, status: 'cancelled', cancel_reason: reason }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_entity), reason.inspect
      end
      expect(booking.reload).to have_attributes(status: nil, version: 1)
    end
  end

  describe 'missing, invalid, and expired credentials' do
    it 'refuses requests without a token, with a wrong token, or with an unknown API token' do
      [{}, headers.merge('access-token' => 'wrong'), { 'api_access_token' => 'wrong' }].each do |credentials|
        get url, headers: credentials, as: :json

        expect(response).to have_http_status(:unauthorized)
      end
    end

    it 'refuses a token past its lifespan and records nothing with it' do
      expired = headers

      travel(DeviseTokenAuth.token_lifespan + 1.minute) do
        post url, params: new_booking, headers: expired, as: :json
      end

      expect(response).to have_http_status(:unauthorized)
      expect(Booking.count).to eq(0)
    end

    it "refuses another account's bookings" do
      get "/api/v1/accounts/#{create(:account).id}/bookings", headers: headers, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'empty data' do
    it 'lists no bookings for an account that has none, and none for a range without bookings' do
      get url, headers: headers, as: :json
      expect(response.parsed_body).to eq('payload' => [], 'meta' => { 'count' => 0, 'current_page' => 1 })

      create(:booking, account: account, conversation: conversation, scheduled_at: Time.utc(2027, 1, 5, 3, 0))
      get url, params: { from: '2027-02-01T00:00:00Z', to: '2027-01-01T00:00:00Z' }, headers: headers, as: :json
      expect(response.parsed_body['payload']).to eq([])
    end

    it 'offers no fields or services for a conversation whose inbox has no AI agent' do
      get "#{url}/fields", params: { conversation_id: conversation.display_id }, headers: headers, as: :json

      expect(response.parsed_body).to eq('fields' => [], 'services' => [])
    end
  end
end
