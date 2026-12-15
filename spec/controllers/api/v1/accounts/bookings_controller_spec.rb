require 'rails_helper'

RSpec.describe 'Bookings API', type: :request do
  let(:account) { create(:account) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:other_inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:url) { "/api/v1/accounts/#{account.id}/bookings" }
  let!(:tomorrow) { create(:booking, account: account, conversation: conversation, scheduled_at: Time.utc(2026, 11, 20, 3, 0)) }
  let!(:later) do
    create(:booking, account: account, conversation: create(:conversation, account: account, inbox: other_inbox), status: :confirmed,
                     scheduled_at: Time.utc(2026, 11, 22, 3, 0), details: { 'Plat nomor' => 'B 1' }, reviewed_version: 1,
                     reviewed_at: Time.utc(2026, 11, 19, 3, 0), reviewed_by: administrator)
  end
  let(:version_conflict) do
    { 'message' => "Booking ##{tomorrow.id} has changed since you loaded it. Load it again and check the latest data.",
      'error_code' => 'booking_version_conflict' }
  end

  before do
    account.enable_features!('bookings')
    create(:inbox_member, user: agent, inbox: inbox)
  end

  describe 'GET /api/v1/accounts/{account.id}/bookings' do
    it 'lists every booking of the account for an administrator, soonest first, with its contact, conversation, and agent' do
      get url, headers: administrator.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['payload'].pluck('id')).to eq([tomorrow.id, later.id])
      expect(response.parsed_body['payload'].last).to eq(
        'id' => later.id, 'status' => 'confirmed', 'version' => 1, 'review_condition' => 'checked', 'reviewed_at' => '2026-11-19T03:00:00Z',
        'reviewed_by' => { 'id' => administrator.id, 'name' => administrator.name }, 'cancel_reason' => nil, 'rescheduled_from_id' => nil,
        'scheduled_at' => '2026-11-22T03:00:00Z', 'service' => 'Cuci salon',
        'customer_name' => 'Budi', 'notes' => nil, 'details' => { 'Plat nomor' => 'B 1' }, 'ai_agent' => nil,
        'contact' => { 'id' => later.contact.id, 'name' => later.contact.name, 'phone_number' => later.contact.phone_number },
        'conversation' => { 'id' => later.conversation.id, 'display_id' => later.conversation.display_id, 'inbox_id' => other_inbox.id },
        'created_at' => later.created_at.iso8601
      )
      expect(response.parsed_body['meta']).to eq('count' => 2, 'current_page' => 1)
    end

    it 'returns the AI agent that requested a booking and its notes, without a status or a check yet' do
      ai_agent = create(:ai_agent, account: account, name: 'CS Bengkel')
      tomorrow.update!(ai_agent: ai_agent, notes: 'Bawa STNK')

      get url, headers: administrator.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].first).to include('ai_agent' => { 'id' => ai_agent.id, 'name' => 'CS Bengkel' }, 'notes' => 'Bawa STNK',
                                                               'status' => nil, 'version' => 1, 'review_condition' => 'unchecked',
                                                               'reviewed_at' => nil, 'reviewed_by' => nil)
    end

    it 'returns 25 bookings per page with the total count' do
      create_list(:booking, 24, account: account, conversation: conversation, scheduled_at: Time.utc(2026, 11, 25, 3, 0))
      last = Booking.order(:id).last
      headers = administrator.create_new_auth_token

      get url, headers: headers, as: :json
      expect(response.parsed_body['payload'].size).to eq(25)
      expect(response.parsed_body['meta']).to eq('count' => 26, 'current_page' => 1)

      get url, params: { page: 2 }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([last.id])
      expect(response.parsed_body['meta']).to eq('count' => 26, 'current_page' => 2)
    end

    it 'lists only the bookings of the inboxes an agent is a member of' do
      get url, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].pluck('id')).to eq([tomorrow.id])
    end

    it 'filters by status, time range with the end left out, and contact' do
      headers = administrator.create_new_auth_token

      get url, params: { status: %w[confirmed cancelled] }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([later.id])
      get url, params: { from: '2026-11-21T00:00:00+07:00', to: '2026-11-23T00:00:00+07:00' }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([later.id])
      get url, params: { to: '2026-11-20T03:00:00Z' }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to be_empty
      get url, params: { from: '2026-11-22T03:00:00Z' }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([later.id])
      get url, params: { status: ['', 'confirmed'] }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([later.id])
      get url, params: { contact_id: tomorrow.contact_id }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([tomorrow.id])
    end

    it 'filters by review: the open bookings no one checked, and the open bookings whose latest version no one checked' do
      recheck = create(:booking, account: account, conversation: conversation, status: :rescheduled, version: 2, reviewed_version: 1,
                                 scheduled_at: Time.utc(2026, 11, 21, 3, 0))
      create(:booking, account: account, conversation: conversation, status: :cancelled, scheduled_at: Time.utc(2026, 11, 21, 4, 0))
      headers = administrator.create_new_auth_token

      get url, params: { review: 'unchecked' }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([tomorrow.id])
      get url, params: { review: 'needs_check' }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([tomorrow.id, recheck.id])
      expect(response.parsed_body['payload'].pluck('review_condition')).to eq(%w[unchecked recheck_required])
      get url, params: { review: 'needs_check', status: 'rescheduled' }, headers: headers
      expect(response.parsed_body['payload'].pluck('id')).to eq([recheck.id])
    end

    it 'lists the next booking first and those that passed after, the latest first, and the bookings to check before them' do
      past = create(:booking, account: account, conversation: conversation, status: :confirmed, scheduled_at: Time.utc(2026, 11, 19, 3, 0),
                              reviewed_version: 1)
      same_time = create(:booking, account: account, conversation: conversation, scheduled_at: Time.utc(2026, 11, 22, 3, 0))
      headers = administrator.create_new_auth_token

      travel_to(Time.utc(2026, 11, 21, 3, 0)) do
        get url, params: { sort: 'upcoming' }, headers: headers
        expect(response.parsed_body['payload'].pluck('id')).to eq([later.id, same_time.id, tomorrow.id, past.id])
        get url, params: { sort: 'needs_check' }, headers: headers
        expect(response.parsed_body['payload'].pluck('id')).to eq([same_time.id, tomorrow.id, later.id, past.id])
      end
    end

    it 'sorts by time, when recorded, customer name whatever the case, status from new to cancelled, or last change' do
      cancelled = create(:booking, account: account, conversation: conversation, status: :cancelled, customer_name: 'andi',
                                   scheduled_at: Time.utc(2026, 11, 21, 3, 0), created_at: 1.day.ago)
      rescheduled = create(:booking, account: account, conversation: conversation, status: :rescheduled, customer_name: 'Citra',
                                     scheduled_at: Time.utc(2026, 11, 23, 3, 0), created_at: 2.days.ago)
      tomorrow.update!(customer_name: 'Dewi')
      headers = administrator.create_new_auth_token
      expectations = {
        'scheduled_at' => [tomorrow, cancelled, later, rescheduled], '-scheduled_at' => [rescheduled, later, cancelled, tomorrow],
        '-created_at' => [later, tomorrow, cancelled, rescheduled], 'created_at' => [rescheduled, cancelled, tomorrow, later],
        'customer_name' => [cancelled, later, rescheduled, tomorrow], '-customer_name' => [tomorrow, rescheduled, later, cancelled],
        'status' => [tomorrow, later, rescheduled, cancelled], '-status' => [cancelled, rescheduled, later, tomorrow],
        '-updated_at' => [tomorrow, rescheduled, cancelled, later]
      }

      expectations.each do |sort, bookings|
        get url, params: { sort: sort }, headers: headers
        expect(response.parsed_body['payload'].pluck('id')).to eq(bookings.map(&:id)), sort
      end
    end

    it 'searches the notes, the details, and the contact\'s phone number, whatever the case' do
      tomorrow.update!(notes: 'Bawa STNK')
      tomorrow.contact.update!(phone_number: '+6281234567890')
      headers = administrator.create_new_auth_token

      { 'stnk' => [tomorrow], 'b 1' => [later], '81234567' => [tomorrow], 'Budi' => [], '100%' => [] }.each do |query, bookings|
        get url, params: { q: query }, headers: headers
        expect(response.parsed_body['payload'].pluck('id')).to eq(bookings.map(&:id)), query
      end
    end

    it 'returns unprocessable entity for an unknown sort, or a search that is not text' do
      headers = administrator.create_new_auth_token

      ['scheduled_at desc', '-upcoming', 'id', ['status']].each do |sort|
        get url, params: { sort: sort }, headers: headers
        expect(response).to have_http_status(:unprocessable_entity), sort.to_s
      end
      get url, params: { q: %w[stnk] }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns unprocessable entity for an unknown status or review, or a time that does not parse' do
      headers = administrator.create_new_auth_token

      %w[done requested completed no_show].each do |status|
        get url, params: { status: status }, headers: headers
        expect(response).to have_http_status(:unprocessable_entity), status
      end
      get url, params: { review: 'checked' }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
      get url, params: { review: %w[unchecked] }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
      get url, params: { from: 'besok' }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
      get url, params: { to: 'kemarin' }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns unauthorized while the account lacks the bookings feature, and without a login' do
      account.disable_features!('bookings')

      get url, headers: administrator.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      get url, as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    it 'lists a booking under the contact its contact was merged into' do
      base_contact = create(:contact, account: account)
      ContactMergeAction.new(account: account, base_contact: base_contact, mergee_contact: tomorrow.contact).perform
      headers = administrator.create_new_auth_token

      get url, headers: headers, as: :json
      expect(response).to have_http_status(:success)
      expect(response.parsed_body['payload'].pluck('id')).to eq([tomorrow.id, later.id])

      get url, params: { contact_id: base_contact.id }, headers: headers
      expect(response.parsed_body['payload'].sole).to include('id' => tomorrow.id, 'contact' => a_hash_including('id' => base_contact.id))
    end
  end

  describe 'POST /api/v1/accounts/{account.id}/bookings' do
    let(:ai_agent) do
      create(:ai_agent, account: account, booking_confirmed_message: 'Booking dikonfirmasi.', booking_services: ['Servis berkala'],
                        booking_fields: [{ 'name' => 'Plat nomor', 'description' => '', 'type' => 'text', 'options' => [], 'required' => true },
                                         { 'name' => 'Mobil', 'description' => '', 'type' => 'choice', 'options' => %w[Avanza Xenia],
                                           'required' => false }])
    end
    let(:fields) do
      { conversation_id: conversation.display_id, service: ' Poles body ', customer_name: 'Rina', scheduled_at: '2026-11-25T03:00:00Z',
        notes: ' ', details: { 'Plat nomor' => ' B 9 XY ' } }
    end

    before { create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox) }

    it 'records a booked booking checked by its recorder for the conversation, notes who recorded it, and does not message the customer' do
      freeze_time { post url, params: fields, headers: agent.create_new_auth_token, as: :json }

      expect(response).to have_http_status(:created)
      booking = conversation.bookings.order(:id).last
      expect(booking).to have_attributes(status: 'confirmed', service: 'Poles body', customer_name: 'Rina', notes: nil,
                                         scheduled_at: Time.utc(2026, 11, 25, 3, 0), details: { 'Plat nomor' => 'B 9 XY' },
                                         contact: conversation.contact, ai_agent: ai_agent, version: 1, reviewed_version: 1, reviewed_by: agent)
      expect(booking.audits.sole).to have_attributes(action: 'create', user: agent)
      expect(response.parsed_body).to include('id' => booking.id, 'status' => 'confirmed', 'version' => 1, 'review_condition' => 'checked',
                                              'reviewed_at' => booking.reviewed_at.iso8601,
                                              'reviewed_by' => { 'id' => agent.id, 'name' => agent.name })
      expect(conversation.messages.activity.pluck(:content))
        .to include("#{agent.name} recorded booking ##{booking.id}: Poles body, 2026-11-25 10:00 WIB")
      expect(conversation.messages.outgoing).to be_empty
    end

    it 'accepts a time that has passed, for a visit recorded afterwards' do
      post url, params: fields.merge(scheduled_at: '2020-01-10T03:00:00Z'), headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:created)
    end

    it 'records a booking with a required field empty and values outside the services and options, which only guide the staff' do
      post url, params: fields.merge(details: { 'Plat nomor' => '', 'Mobil' => 'Innova' }), headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:created)
      expect(conversation.bookings.order(:id).last).to have_attributes(service: 'Poles body', details: { 'Plat nomor' => '', 'Mobil' => 'Innova' })
    end

    it 'refuses a booking without a service or a time, or with fields that are not text' do
      headers = agent.create_new_auth_token

      [{ service: ' ' }, { scheduled_at: '' }, { scheduled_at: 'besok' }, { service: 12 }, { details: 'B 9 XY' },
       { details: { 'Plat nomor' => 9 } }].each do |change|
        expect { post url, params: fields.merge(change), headers: headers, as: :json }.not_to change(Booking, :count)
        expect(response).to have_http_status(:unprocessable_entity), change.inspect
      end
    end

    it 'refuses a booking without a conversation, and does not find a conversation that does not exist' do
      headers = agent.create_new_auth_token

      expect { post url, params: fields.except(:conversation_id), headers: headers, as: :json }.not_to change(Booking, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to eq('Missing conversation_id')

      post url, params: fields.merge(conversation_id: 999_999), headers: headers, as: :json
      expect(response).to have_http_status(:not_found)
    end

    it 'does not find a conversation outside the agent\'s inboxes, and needs the bookings feature' do
      other = create(:conversation, account: account, inbox: other_inbox)
      post url, params: fields.merge(conversation_id: other.display_id), headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)

      account.disable_features!('bookings')
      post url, params: fields, headers: administrator.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      post url, params: fields, as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'GET /api/v1/accounts/{account.id}/bookings/fields' do
    it 'returns the booking fields and services of the AI agent of the conversation\'s inbox, none without one' do
      headers = agent.create_new_auth_token
      get "#{url}/fields", params: { conversation_id: conversation.display_id }, headers: headers
      expect(response.parsed_body).to eq('fields' => [], 'services' => [])

      fields = [{ 'name' => 'Plat nomor', 'description' => 'Contoh: D 1234 ABC', 'type' => 'text', 'options' => [], 'required' => true },
                { 'name' => 'Mobil', 'description' => '', 'type' => 'choice', 'options' => %w[Avanza Xenia], 'required' => false }]
      ai_agent = create(:ai_agent, account: account, booking_fields: fields, booking_services: ['Servis berkala', 'Ganti oli'])
      create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox)
      get "#{url}/fields", params: { conversation_id: conversation.display_id }, headers: headers
      expect(response.parsed_body).to eq('fields' => fields, 'services' => ['Servis berkala', 'Ganti oli'])

      outside = create(:conversation, account: account, inbox: other_inbox)
      get "#{url}/fields", params: { conversation_id: outside.display_id }, headers: headers
      expect(response).to have_http_status(:not_found)

      get "#{url}/fields", headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'PATCH /api/v1/accounts/{account.id}/bookings/:id' do
    it 'changes the fields of a booking at its version, keeps it checked by the user, and notes each change without messaging the customer' do
      tomorrow.update!(status: :confirmed, reviewed_version: 1, reviewed_by: administrator, details: { 'Plat nomor' => 'B 1' },
                       ai_agent: create(:ai_agent, account: account, booking_confirmed_message: 'Booking dikonfirmasi.'))
      headers = agent.create_new_auth_token

      patch "#{url}/#{tomorrow.id}", params: { version: 1, service: 'Poles body', scheduled_at: '2026-11-20T07:00:00Z', notes: 'Bawa STNK',
                                               details: { 'Plat nomor' => 'B 2' } }, headers: headers, as: :json

      expect(response.parsed_body).to include('id' => tomorrow.id, 'status' => 'confirmed', 'version' => 2, 'review_condition' => 'checked',
                                              'reviewed_by' => { 'id' => agent.id, 'name' => agent.name })
      expect(tomorrow.reload).to have_attributes(status: 'confirmed', service: 'Poles body', scheduled_at: Time.utc(2026, 11, 20, 7, 0),
                                                 notes: 'Bawa STNK', details: { 'Plat nomor' => 'B 2' }, version: 2, reviewed_version: 2)
      expect(conversation.messages.activity.pluck(:content).last)
        .to eq("#{agent.name} changed booking ##{tomorrow.id}: Service: Cuci salon → Poles body; Scheduled at: 2026-11-20 10:00 WIB → " \
               '2026-11-20 14:00 WIB; Notes: - → Bawa STNK; Details: Plat nomor B 1 → Plat nomor B 2')
      expect(conversation.messages.outgoing).to be_empty

      expect { patch "#{url}/#{tomorrow.id}", params: { version: 2, service: ' Poles body ' }, headers: headers, as: :json }
        .not_to change(Message, :count)
      expect(response).to have_http_status(:success)
      expect(tomorrow.reload.version).to eq(2)
    end

    it 'keeps an unchecked booking unchecked and without a status after an edit' do
      patch "#{url}/#{tomorrow.id}", params: { version: 1, service: 'Poles body' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('status' => nil, 'version' => 2, 'review_condition' => 'unchecked', 'reviewed_by' => nil)
    end

    it 'refuses an edit or a check at a version that is not the latest, and changes nothing' do
      tomorrow.update!(version: 2)
      headers = agent.create_new_auth_token

      expect do
        patch "#{url}/#{tomorrow.id}", params: { version: 1, service: 'Poles body' }, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body).to eq(version_conflict)

        post "#{url}/#{tomorrow.id}/review", params: { version: 1 }, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body).to eq(version_conflict)

        patch "#{url}/#{tomorrow.id}", params: { version: 1, status: 'cancelled', cancel_reason: 'Pelanggan sakit' }, headers: headers, as: :json
        expect(response.parsed_body).to eq(version_conflict)
      end.not_to(change { [Message.count, Audited::Audit.count] })
      expect(tomorrow.reload).to have_attributes(status: nil, service: 'Cuci salon', version: 2, reviewed_version: nil)
    end

    it 'refuses a change without a version, or with one that is not a whole number' do
      headers = agent.create_new_auth_token

      [{}, { version: '1' }, { version: 1.5 }, { version: nil }].each do |version|
        patch "#{url}/#{tomorrow.id}", params: { service: 'Poles body', **version }, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_entity), version.inspect
        expect(response.parsed_body['error']).to eq('Invalid version')

        post "#{url}/#{tomorrow.id}/review", params: version, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_entity), version.inspect
      end
      expect(tomorrow.reload).to have_attributes(service: 'Cuci salon', status: nil)
    end

    it 'cancels a booking at its version with the reason, adds a version, and tells the customer' do
      tomorrow.update!(ai_agent: create(:ai_agent, account: account, booking_cancelled_message: 'Booking {{booking.service}} dibatalkan.'))

      patch "#{url}/#{tomorrow.id}", params: { version: 1, status: 'cancelled', cancel_reason: ' Pelanggan sakit ', service: 'Lain' },
                                     headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('status' => 'cancelled', 'cancel_reason' => 'Pelanggan sakit', 'version' => 2,
                                              'review_condition' => 'not_applicable', 'service' => 'Cuci salon')
      expect(tomorrow.reload).to have_attributes(status: 'cancelled', cancel_reason: 'Pelanggan sakit', version: 2, service: 'Cuci salon')
      expect(conversation.messages.activity.pluck(:content)).to eq(["#{agent.name} cancelled booking ##{tomorrow.id}. Reason: Pelanggan sakit"])
      expect(conversation.messages.outgoing.pluck(:content)).to eq(['Booking Cuci salon dibatalkan.'])
      expect(tomorrow.audits.last).to have_attributes(audited_changes: { 'status' => [nil, 'cancelled'] }, comment: 'Pelanggan sakit', user: agent)
    end

    it 'changes nothing when a cancelled booking is cancelled again, even at the version it had before' do
      headers = agent.create_new_auth_token
      patch "#{url}/#{tomorrow.id}", params: { version: 1, status: 'cancelled', cancel_reason: 'Pelanggan sakit' }, headers: headers, as: :json

      expect do
        patch "#{url}/#{tomorrow.id}", params: { version: 1, status: 'cancelled', cancel_reason: 'Lain' }, headers: headers, as: :json
      end.not_to(change { [Message.count, Audited::Audit.count] })
      expect(response).to have_http_status(:success)
      expect(tomorrow.reload).to have_attributes(status: 'cancelled', cancel_reason: 'Pelanggan sakit', version: 2)
    end

    it 'refuses a cancellation without a reason or with a reason over 1,000 characters, and any other status' do
      headers = agent.create_new_auth_token

      [{}, { cancel_reason: ' ' }, { cancel_reason: nil }, { cancel_reason: 5 }, { cancel_reason: 'a' * 1_001 }].each do |reason|
        patch "#{url}/#{tomorrow.id}", params: { version: 1, status: 'cancelled', **reason }, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_entity), reason.inspect
      end
      %w[confirmed rescheduled requested done].each do |status|
        patch "#{url}/#{tomorrow.id}", params: { version: 1, status: status }, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_entity), status
        expect(response.parsed_body['error']).to eq('Invalid status')
      end
      patch "#{url}/#{tomorrow.id}", params: { version: 1, color: 'Lain' }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(tomorrow.reload).to have_attributes(status: nil, cancel_reason: nil, version: 1)
      expect(conversation.messages).to be_empty
    end

    it 'does not change, check, or book a cancelled booking, nor take fields that are not text' do
      headers = agent.create_new_auth_token

      patch "#{url}/#{tomorrow.id}", params: { version: 1, service: 12 }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      tomorrow.update!(status: :cancelled, version: 2)
      patch "#{url}/#{tomorrow.id}", params: { version: 2, service: 'Poles body' }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to eq('A cancelled booking cannot be changed')
      post "#{url}/#{tomorrow.id}/review", params: { version: 2 }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to eq('A cancelled booking cannot be checked')
      expect(tomorrow.reload).to have_attributes(status: 'cancelled', service: 'Cuci salon', version: 2, reviewed_version: nil)
      expect(conversation.messages).to be_empty
    end

    it 'does not find a booking outside the agent\'s inboxes or of another account' do
      params = { version: 1, status: 'cancelled', cancel_reason: 'Pelanggan sakit' }
      patch "#{url}/#{later.id}", params: params, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)

      elsewhere = create(:booking)
      patch "#{url}/#{elsewhere.id}", params: params, headers: administrator.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)
      expect([later.reload, elsewhere.reload].map(&:cancelled?)).to eq([false, false])
    end

    it 'returns unauthorized while the account lacks the bookings feature' do
      account.disable_features!('bookings')

      patch "#{url}/#{tomorrow.id}", params: { version: 1, status: 'cancelled', cancel_reason: 'Pelanggan sakit' },
                                     headers: administrator.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(tomorrow.reload.status).to be_nil
    end
  end

  describe 'POST /api/v1/accounts/{account.id}/bookings/:id/review' do
    it 'books an unchecked booking at its version, records who checked it, and tells the customer' do
      tomorrow.update!(ai_agent: create(:ai_agent, account: account, booking_confirmed_message: 'Booking {{booking.service}} dikonfirmasi.'))

      freeze_time { post "#{url}/#{tomorrow.id}/review", params: { version: 1 }, headers: agent.create_new_auth_token, as: :json }

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('id' => tomorrow.id, 'status' => 'confirmed', 'version' => 1, 'review_condition' => 'checked',
                                              'reviewed_at' => tomorrow.reload.reviewed_at.iso8601,
                                              'reviewed_by' => { 'id' => agent.id, 'name' => agent.name })
      expect(tomorrow).to have_attributes(status: 'confirmed', reviewed_version: 1, reviewed_by: agent)
      expect(conversation.messages.activity.pluck(:content)).to eq(["#{agent.name} checked booking ##{tomorrow.id}, now Booked"])
      expect(conversation.messages.outgoing.pluck(:content)).to eq(['Booking Cuci salon dikonfirmasi.'])
      expect(tomorrow.audits.last).to have_attributes(audited_changes: { 'status' => [nil, 'confirmed'], 'reviewed_version' => [nil, 1] },
                                                      user: agent)
    end

    it 'checks a booking to check again at its latest version, and changes nothing the second time' do
      tomorrow.update!(status: :rescheduled, version: 2, reviewed_version: 1)
      headers = agent.create_new_auth_token

      post "#{url}/#{tomorrow.id}/review", params: { version: 2 }, headers: headers, as: :json
      expect(response.parsed_body).to include('status' => 'confirmed', 'version' => 2, 'review_condition' => 'checked')

      expect { post "#{url}/#{tomorrow.id}/review", params: { version: 2 }, headers: headers, as: :json }
        .not_to(change { [Message.count, Audited::Audit.count] })
      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('status' => 'confirmed', 'review_condition' => 'checked')
    end

    it 'does not find a booking outside the agent\'s inboxes, and needs the bookings feature' do
      post "#{url}/#{later.id}/review", params: { version: 1 }, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)

      account.disable_features!('bookings')
      post "#{url}/#{tomorrow.id}/review", params: { version: 1 }, headers: administrator.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(tomorrow.reload.status).to be_nil
    end
  end

  # `later` holds a slot: it is confirmed, in an inbox the agent is not a member of, recorded by another AI agent.
  describe 'a slot a confirmed booking holds (#210)' do
    let(:slot_taken) do
      { 'message' => "Booking ##{later.id} is already confirmed for Ganti oli at 2026-11-22 10:00 WIB. Choose another time or service.",
        'error_code' => 'booking_slot_taken' }
    end
    let(:fields) do
      { conversation_id: conversation.display_id, service: 'ganti OLI', customer_name: 'Rina', scheduled_at: '2026-11-22T03:00:00Z' }
    end

    before { later.update!(service: 'Ganti oli', ai_agent: create(:ai_agent, account: account)) }

    it 'refuses a new booking at its time and service whatever the case, naming only that booking, and records nothing' do
      headers = agent.create_new_auth_token

      expect { post url, params: fields, headers: headers, as: :json }.not_to(change { [Booking.count, Message.count] })
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body).to eq(slot_taken)
    end

    it 'takes another service at that time, or that service at another time' do
      headers = agent.create_new_auth_token

      [{ service: 'Tune up' }, { scheduled_at: '2026-11-22T03:15:00Z' }].each do |change|
        post url, params: fields.merge(change), headers: headers, as: :json
        expect(response).to have_http_status(:created), change.inspect
      end
    end

    it 'leaves the slot free while that booking is not confirmed' do
      headers = administrator.create_new_auth_token

      [nil, 'cancelled', 'rescheduled'].each do |status|
        later.update!(status: status)
        post url, params: fields, headers: headers, as: :json

        expect(response).to have_http_status(:created), status
        Booking.find(response.parsed_body['id']).destroy!
      end
    end

    it 'refuses to move a confirmed booking into it, and still takes other changes or a booking without a status' do
      tomorrow.update!(status: :confirmed)
      headers = administrator.create_new_auth_token

      expect do
        patch "#{url}/#{tomorrow.id}", params: { version: 1, service: 'Ganti Oli', scheduled_at: '2026-11-22T03:00:00Z' }, headers: headers,
                                       as: :json
      end.not_to change(Message, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body).to eq(slot_taken)
      expect(tomorrow.reload).to have_attributes(service: 'Cuci salon', scheduled_at: Time.utc(2026, 11, 20, 3, 0), version: 1)

      patch "#{url}/#{later.id}", params: { version: 1, service: 'GANTI OLI', notes: 'Bawa STNK', details: { 'Plat nomor' => 'B 2' } },
                                  headers: headers, as: :json
      expect(response).to have_http_status(:success)

      unchecked = create(:booking, account: account, conversation: conversation)
      patch "#{url}/#{unchecked.id}", params: { version: 1, service: 'Ganti oli', scheduled_at: '2026-11-22T03:00:00Z' }, headers: headers,
                                      as: :json
      expect(response).to have_http_status(:success)
      expect(unchecked.reload).to have_attributes(status: nil, service: 'Ganti oli', scheduled_at: Time.utc(2026, 11, 22, 3, 0))
    end

    it 'refuses to book a booking in it with a check, without telling the customer, and still cancels that booking' do
      unchecked = create(:booking, account: account, conversation: conversation, service: 'Ganti oli', scheduled_at: Time.utc(2026, 11, 22, 3, 0),
                                   ai_agent: create(:ai_agent, account: account, booking_confirmed_message: 'Booking dikonfirmasi.'))
      headers = agent.create_new_auth_token

      expect { post "#{url}/#{unchecked.id}/review", params: { version: 1 }, headers: headers, as: :json }.not_to change(Message, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body).to eq(slot_taken)
      expect(unchecked.reload).to have_attributes(status: nil, reviewed_version: nil)

      patch "#{url}/#{unchecked.id}", params: { version: 1, status: 'cancelled', cancel_reason: 'Slot penuh' }, headers: headers, as: :json
      expect(response).to have_http_status(:success)
      expect(unchecked.reload).to be_cancelled
    end
  end

  describe 'GET /api/v1/accounts/{account.id}/bookings/:id/history (#225)' do
    let(:ai_agent) { create(:ai_agent, account: account, name: 'CS Bengkel') }
    let(:booking) do
      Booking.audit_as(ai_agent) do
        create(:booking, account: account, conversation: conversation, scheduled_at: Time.utc(2026, 11, 21, 3, 0),
                         details: { 'Plat nomor' => 'B 1' })
      end
    end

    it 'lists who recorded and changed the booking, oldest first, with each value before and after' do
      headers = agent.create_new_auth_token
      patch "#{url}/#{booking.id}", params: { version: 1, service: 'Poles body', details: { 'Plat nomor' => 'B 2' } }, headers: headers, as: :json
      post "#{url}/#{booking.id}/review", params: { version: 2 }, headers: headers, as: :json

      get "#{url}/#{booking.id}/history", headers: headers, as: :json

      expect(response).to have_http_status(:success)
      created, edited, confirmed = booking.audits.to_a
      staff = { 'type' => 'User', 'id' => agent.id, 'name' => agent.name }
      expect(response.parsed_body['payload']).to eq(
        [{ 'id' => created.id, 'action' => 'create', 'actor' => { 'type' => 'AiAgent', 'id' => ai_agent.id, 'name' => 'CS Bengkel' },
           'changes' => [{ 'field' => 'status', 'from' => nil, 'to' => nil },
                         { 'field' => 'service', 'from' => nil, 'to' => 'Cuci salon' },
                         { 'field' => 'customer_name', 'from' => nil, 'to' => 'Budi' },
                         { 'field' => 'scheduled_at', 'from' => nil, 'to' => '2026-11-21T03:00:00.000Z' },
                         { 'field' => 'notes', 'from' => nil, 'to' => nil },
                         { 'field' => 'details', 'from' => nil, 'to' => { 'Plat nomor' => 'B 1' } },
                         { 'field' => 'reviewed_version', 'from' => nil, 'to' => nil }],
           'comment' => nil, 'created_at' => created.created_at.iso8601 },
         { 'id' => edited.id, 'action' => 'update', 'actor' => staff,
           'changes' => [{ 'field' => 'service', 'from' => 'Cuci salon', 'to' => 'Poles body' },
                         { 'field' => 'details', 'from' => { 'Plat nomor' => 'B 1' }, 'to' => { 'Plat nomor' => 'B 2' } }],
           'comment' => nil, 'created_at' => edited.created_at.iso8601 },
         { 'id' => confirmed.id, 'action' => 'update', 'actor' => staff,
           'changes' => [{ 'field' => 'status', 'from' => nil, 'to' => 'confirmed' },
                         { 'field' => 'reviewed_version', 'from' => nil, 'to' => 2 }],
           'comment' => nil, 'created_at' => confirmed.created_at.iso8601 }]
      )
    end

    it 'names the user of an access token, no one for a change without a user, and no name once the user is deleted' do
      post "#{url}/#{tomorrow.id}/review", params: { version: 1 }, headers: { api_access_token: agent.access_token.token }, as: :json
      expect(response).to have_http_status(:success)
      staff = { 'type' => 'User', 'id' => agent.id }

      get "#{url}/#{tomorrow.id}/history", headers: administrator.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].pluck('actor')).to eq([nil, staff.merge('name' => agent.name)])

      agent.destroy!
      get "#{url}/#{tomorrow.id}/history", headers: administrator.create_new_auth_token, as: :json
      expect(response.parsed_body['payload'].pluck('actor')).to eq([nil, staff.merge('name' => nil)])
    end

    it 'does not find a booking outside the conversations of the user, or of another account' do
      get "#{url}/#{later.id}/history", headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)

      get "#{url}/#{create(:booking).id}/history", headers: administrator.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)
    end

    it 'returns unauthorized while the account lacks the bookings feature, and without a login' do
      account.disable_features!('bookings')

      get "#{url}/#{tomorrow.id}/history", headers: administrator.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      get "#{url}/#{tomorrow.id}/history", as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
