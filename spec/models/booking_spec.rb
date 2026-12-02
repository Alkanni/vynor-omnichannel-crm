require 'rails_helper'

RSpec.describe Booking do
  let(:booking) { create(:booking) }

  it 'starts without a status, at version 1, and unchecked' do
    expect(booking).to have_attributes(status: nil, version: 1, reviewed_version: nil, review_condition: 'unchecked')
  end

  it 'keeps the stored value of each status' do
    expect(described_class.statuses).to eq('confirmed' => 1, 'cancelled' => 2, 'rescheduled' => 5)
  end

  it 'needs a service, a customer name, and a time' do
    expect(described_class.new(service: ' ', customer_name: '', scheduled_at: nil)).not_to be_valid
  end

  it 'takes up to 255 characters of service and customer name, up to 5,000 of notes, and up to 1,000 of cancel reason' do
    booking.assign_attributes(service: 'a' * 255, customer_name: 'b' * 255, notes: 'c' * 5_000, cancel_reason: 'd' * 1_000)
    expect(booking).to be_valid

    booking.assign_attributes(service: 'a' * 256, customer_name: 'b' * 256, notes: 'c' * 5_001, cancel_reason: 'd' * 1_001)
    expect(booking).not_to be_valid
    expect(booking.errors.attribute_names).to contain_exactly(:service, :customer_name, :notes, :cancel_reason)
  end

  it 'is checked only while no change came after the version a user checked, and never once cancelled' do
    expect(described_class.new(version: 2).review_condition).to eq('unchecked')
    expect(described_class.new(version: 2, reviewed_version: 1, status: :confirmed).review_condition).to eq('recheck_required')
    expect(described_class.new(version: 2, reviewed_version: 2, status: :confirmed).review_condition).to eq('checked')
    expect(described_class.new(version: 2, reviewed_version: 2, status: :cancelled).review_condition).to eq('not_applicable')
  end

  it 'lists the open bookings no one checked, and the open bookings whose latest version no one checked' do
    unchecked = create(:booking, account: booking.account, conversation: booking.conversation)
    recheck = create(:booking, account: booking.account, conversation: booking.conversation, status: :rescheduled, version: 2,
                               reviewed_version: 1)
    create(:booking, account: booking.account, conversation: booking.conversation, status: :confirmed, reviewed_version: 1)
    create(:booking, account: booking.account, conversation: booking.conversation, status: :cancelled)

    expect(described_class.unchecked).to contain_exactly(booking, unchecked)
    expect(described_class.needs_check).to contain_exactly(booking, unchecked, recheck)
  end

  describe 'a staff check' do
    let(:user) { create(:user, account: booking.account, name: 'Sari') }

    it 'books the booking at its version, records who checked it and when, and changes nothing the second time' do
      freeze_time do
        booking.review!(1, user)
        booking.review!(1, user)

        expect(booking.reload).to have_attributes(status: 'confirmed', version: 1, reviewed_version: 1, reviewed_by: user,
                                                  reviewed_at: Time.current, review_condition: 'checked')
      end
      expect(booking.conversation.messages.activity.pluck(:content)).to eq(["Sari checked booking ##{booking.id}, now Booked"])
      expect(booking.audits.count).to eq(2)
    end

    it 'checks a booked booking again at its latest version, keeping it booked' do
      booking.update!(status: :confirmed, version: 3, reviewed_version: 2)

      booking.review!(3, user)

      expect(booking.reload).to have_attributes(status: 'confirmed', version: 3, reviewed_version: 3, review_condition: 'checked')
      expect(booking.audits.last.audited_changes).to eq('reviewed_version' => [2, 3])
    end

    it 'refuses a version that is not the latest, and changes nothing' do
      booking.update!(version: 2)

      expect { booking.review!(1, user) }.to raise_error(CustomExceptions::Booking::VersionConflict)
      expect(booking.reload).to have_attributes(status: nil, reviewed_version: nil)
      expect(booking.conversation.messages).to be_empty
    end

    it 'keeps the booking unchecked when the activity message cannot be recorded' do
      allow(Message).to receive(:new).and_raise(ActiveRecord::RecordInvalid)

      expect { booking.review!(1, user) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(booking.reload).to have_attributes(status: nil, reviewed_version: nil)
    end
  end

  describe 'a staff cancellation' do
    let(:user) { create(:user, account: booking.account, name: 'Sari') }

    it 'cancels the booking with the reason, adds a version, and keeps a cancelled booking as it is, even at an older version' do
      booking.cancel!('Pelanggan sakit', 1, user)
      booking.cancel!('Lain', 1, user)

      expect(booking.reload).to have_attributes(status: 'cancelled', cancel_reason: 'Pelanggan sakit', version: 2,
                                                review_condition: 'not_applicable')
      expect(booking.conversation.messages.activity.pluck(:content)).to eq(["Sari cancelled booking ##{booking.id}. Reason: Pelanggan sakit"])
      expect(booking.audits.last).to have_attributes(audited_changes: { 'status' => [nil, 'cancelled'] }, comment: 'Pelanggan sakit')
    end

    it 'refuses a version that is not the latest, and changes nothing' do
      booking.update!(version: 2)

      expect { booking.cancel!('Pelanggan sakit', 1, user) }.to raise_error(CustomExceptions::Booking::VersionConflict)
      expect(booking.reload).to have_attributes(status: nil, cancel_reason: nil, version: 2)
    end
  end

  it 'cancels a booking the AI replaced, naming the booking that replaces it, without telling anyone' do
    replacement = create(:booking, account: booking.account, conversation: booking.conversation)

    booking.replace_with!(replacement)

    expect(booking.reload).to have_attributes(status: 'cancelled', cancel_reason: "Replaced by booking ##{replacement.id}", version: 2)
    expect(booking.audits.last.comment).to eq("Replaced by booking ##{replacement.id}")
    expect(booking.conversation.messages).to be_empty
  end

  describe 'a staff edit' do
    let(:user) { create(:user, account: booking.account, name: 'Sari') }

    it 'records each value before and after, adds a version, nothing for values it has, and keeps the old values when that fails' do
      booking.update!(customer_name: 'Budi', notes: nil)

      booking.edit!({ customer_name: 'Budi' }, 1, user)
      booking.edit!({ customer_name: 'Rina', notes: 'Bawa STNK' }, 1, user)

      expect(booking.reload).to have_attributes(status: nil, version: 2, review_condition: 'unchecked')
      expect(booking.conversation.messages.activity.pluck(:content))
        .to eq(["Sari changed booking ##{booking.id}: Customer name: Budi → Rina; Notes: - → Bawa STNK"])

      allow(Message).to receive(:new).and_raise(ActiveRecord::RecordInvalid)
      expect { booking.edit!({ customer_name: 'Andi' }, 2, user) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(booking.reload).to have_attributes(customer_name: 'Rina', version: 2)
    end

    it 'keeps a checked booking checked, by the user who changed it' do
      booking.update!(status: :confirmed, reviewed_version: 1)

      freeze_time do
        booking.edit!({ service: 'Poles body' }, 1, user)

        expect(booking.reload).to have_attributes(status: 'confirmed', version: 2, reviewed_version: 2, reviewed_by: user,
                                                  reviewed_at: Time.current, review_condition: 'checked')
      end
    end

    it 'keeps a booking to check again as it is' do
      booking.update!(status: :rescheduled, version: 2, reviewed_version: 1)

      booking.edit!({ service: 'Poles body' }, 2, user)

      expect(booking.reload).to have_attributes(status: 'rescheduled', version: 3, reviewed_version: 1, review_condition: 'recheck_required')
    end

    it 'refuses a version that is not the latest, and changes nothing' do
      booking.update!(version: 2)

      expect { booking.edit!({ service: 'Poles body' }, 1, user) }.to raise_error(CustomExceptions::Booking::VersionConflict)
      expect(booking.reload).to have_attributes(service: 'Cuci salon', version: 2)
    end
  end

  describe 'the message to the customer' do
    let(:account) { booking.account }
    let(:conversation) { booking.conversation }
    let(:user) { create(:user, account: account, name: 'Sari') }
    let(:ai_agent) do
      create(:ai_agent, account: account,
                        booking_confirmed_message: 'Halo {{booking.customer_name}}, booking {{booking.service}} pada {{booking.date}} ' \
                                                   'jam {{booking.time}} sudah dikonfirmasi.',
                        booking_cancelled_message: 'Booking {{booking.id}} atas nama {{contact.name}} di {{account.name}} dibatalkan.')
    end
    let(:customer_messages) { conversation.messages.outgoing }

    before { booking.update!(ai_agent: ai_agent, service: 'Servis berkala', scheduled_at: Time.utc(2026, 11, 22, 7)) }

    it 'sends the confirmed message when a check books the booking, with the date and time in the agent\'s time zone' do
      booking.review!(1, user)

      expect(customer_messages.pluck(:content)).to eq(['Halo Budi, booking Servis berkala pada 22/11/2026 jam 14:00 sudah dikonfirmasi.'])
      expect(customer_messages.first).to have_attributes(private: false, sender: ai_agent, inbox_id: conversation.inbox_id)
      expect(conversation.messages.activity.pluck(:content)).to eq(["Sari checked booking ##{booking.id}, now Booked"])
    end

    it 'sends the confirmed message when a check books a booking the AI moved, and none when the booking was booked already' do
      booking.update!(status: :rescheduled, version: 2, reviewed_version: 1)
      booking.review!(2, user)
      expect(customer_messages.count).to eq(1)

      booking.update!(version: 3)
      booking.review!(3, user)
      expect(customer_messages.count).to eq(1)
      expect(booking.reload).to be_confirmed
    end

    it 'sends the cancelled message, which can use the variables of any message' do
      conversation.contact.update!(name: 'budi santoso')
      account.update!(name: 'Bengkel Maju')

      booking.cancel!('Pelanggan sakit', 1, user)

      expect(customer_messages.pluck(:content)).to eq(["Booking #{booking.id} atas nama Budi Santoso di Bengkel Maju dibatalkan."])
    end

    it 'can use the notes and the agent\'s own fields, one of them or the filled ones in the agent\'s order' do
      fields = ['Plat nomor', 'Mobil', 'Kilometer'].map do |name|
        { 'name' => name, 'description' => '', 'type' => 'text', 'options' => [], 'required' => false }
      end
      ai_agent.update!(booking_fields: fields,
                       booking_confirmed_message: "Plat {{booking.details[\"Plat nomor\"]}}\n{{booking.extra_fields}}\nCatatan: {{booking.notes}}")
      booking.update!(notes: 'Bawa STNK', details: { 'Mobil' => 'Avanza', 'Kilometer' => '', 'Plat nomor' => 'B 1', 'Warna' => 'Hitam' })

      booking.reload.review!(1, user)

      expect(customer_messages.pluck(:content)).to eq(["Plat B 1\nPlat nomor: B 1\nMobil: Avanza\nWarna: Hitam\nCatatan: Bawa STNK"])
    end

    it 'keeps the booking unchecked when the message cannot be rendered, instead of sending the error to the customer' do
      ai_agent.update_column(:timezone, 'Mars/Olympus_Mons') # rubocop:disable Rails/SkipsModelValidations

      expect { booking.review!(1, user) }.to raise_error(ArgumentError, /Invalid Timezone/)
      expect(booking.reload).to have_attributes(status: nil, reviewed_version: nil)
      expect(customer_messages).to be_empty
    end

    it 'sends nothing for an edit, a second check or cancellation, or an empty message' do
      ai_agent.update!(booking_cancelled_message: '')

      booking.edit!({ notes: 'Bawa STNK' }, 1, user)
      2.times { booking.review!(2, user) }
      2.times { booking.cancel!('Pelanggan sakit', 2, user) }

      expect(customer_messages.count).to eq(1)
      expect(conversation.messages.activity.count).to eq(3)
    end

    it 'sends nothing for a booking without its AI agent' do
      ai_agent.destroy!

      booking.reload.review!(1, user)

      expect(customer_messages).to be_empty
      expect(booking).to be_confirmed
    end

    it 'keeps a conversation the AI handles with the AI, and does not count the message as an AI reply' do
      create(:ai_agent_inbox, ai_agent: ai_agent, inbox: conversation.inbox)
      conversation.update!(status: :pending, ai_assignee: ai_agent)

      booking.review!(1, user)

      expect(conversation.reload).to be_pending
      expect(conversation.ai_assignee).to eq(ai_agent)
      expect(AiAgents::ConversationSession.new(conversation: conversation, ai_agent: ai_agent).reply_count).to eq(0)
    end

    context 'with a WhatsApp conversation' do
      let(:channel) { create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false) }
      let(:booking) do
        inbox = create(:inbox, channel: channel, account: channel.account)
        create(:booking, account: channel.account, conversation: create(:conversation, inbox: inbox, account: channel.account))
      end

      it 'sends the message while the customer wrote in the last 24 hours' do
        create(:message, conversation: conversation, inbox: conversation.inbox, account: account, message_type: :incoming, created_at: 23.hours.ago)

        booking.review!(1, user)

        expect(customer_messages.count).to eq(1)
      end

      it 'tells the staff instead once the reply window has closed, and still changes the status' do
        create(:message, conversation: conversation, inbox: conversation.inbox, account: account, message_type: :incoming, created_at: 25.hours.ago)

        booking.review!(1, user)

        expect(customer_messages).to be_empty
        expect(booking.reload).to be_confirmed
        expect(conversation.messages.activity.order(:id).pluck(:content)).to eq(
          ["Sari checked booking ##{booking.id}, now Booked",
           "The Booked message for booking ##{booking.id} was not sent to the customer because the channel's reply window has closed"]
        )
      end
    end
  end

  it 'goes with its conversation, and stays without the AI agent that requested it' do
    ai_agent = create(:ai_agent, account: booking.account)
    booking.update!(ai_agent: ai_agent)

    ai_agent.destroy!
    expect(booking.reload.ai_agent).to be_nil

    booking.conversation.destroy!
    expect(described_class.exists?(booking.id)).to be(false)
  end

  describe 'the history (#225)' do
    let(:user) { create(:user, account: booking.account, name: 'Sari') }

    it 'starts with the first values of the booking' do
      recorded = create(:booking, notes: 'Bawa STNK', details: { 'Plat nomor' => 'B 1' })

      expect(recorded.audits.sole).to have_attributes(
        action: 'create', audited_changes: { 'status' => nil, 'service' => 'Cuci salon', 'customer_name' => 'Budi',
                                             'scheduled_at' => recorded.scheduled_at.as_json, 'notes' => 'Bawa STNK',
                                             'details' => { 'Plat nomor' => 'B 1' }, 'reviewed_version' => nil }
      )
    end

    it 'keeps each change of the fields, of the status, and of the checked version, statuses by name, and nothing for values the booking has' do
      booking.edit!({ customer_name: 'Budi' }, 1, user)
      booking.edit!({ service: 'Poles body', notes: 'Bawa STNK' }, 1, user)
      booking.review!(2, user)
      booking.review!(2, user)
      booking.edit!({ notes: 'Bawa SIM' }, 2, user)

      expect(booking.audits.drop(1).map { |audit| [audit.action, audit.audited_changes] }).to eq(
        [['update', { 'service' => ['Cuci salon', 'Poles body'], 'notes' => [nil, 'Bawa STNK'] }],
         ['update', { 'status' => [nil, 'confirmed'], 'reviewed_version' => [nil, 2] }],
         ['update', { 'notes' => ['Bawa STNK', 'Bawa SIM'], 'reviewed_version' => [2, 3] }]]
      )
    end

    it 'makes no change whose history cannot be written' do
      user
      allow(Audited::Audit).to receive(:new).and_raise(ActiveRecord::StatementInvalid, 'audits unavailable')

      expect { create(:booking, account: booking.account, conversation: booking.conversation) }.to raise_error(ActiveRecord::StatementInvalid)
      expect { booking.edit!({ service: 'Poles body' }, 1, user) }.to raise_error(ActiveRecord::StatementInvalid)
      expect { booking.reload.review!(1, user) }.to raise_error(ActiveRecord::StatementInvalid)
      expect { booking.reload.cancel!('Pelanggan sakit', 1, user) }.to raise_error(ActiveRecord::StatementInvalid)
      expect(booking.conversation.bookings).to eq([booking])
      expect(booking.reload).to have_attributes(service: 'Cuci salon', status: nil, version: 1, reviewed_version: nil)
      expect(booking.conversation.messages).to be_empty
    end

    it 'goes with its booking when the conversation is deleted' do
      create(:booking, account: booking.account, conversation: booking.conversation)
      booking.edit!({ service: 'Poles body' }, 1, user)

      expect { booking.conversation.destroy! }.to change(Audited::Audit, :count).from(3).to(0)
    end
  end

  describe 'the slot of a confirmed booking (#210)' do
    let!(:holder) { create(:booking, status: :confirmed, service: 'Ganti oli', scheduled_at: Time.utc(2026, 11, 25, 3, 0)) }

    it 'lets a booking without a status take any time, which the AI records and staff check when they book it' do
      booking = create(:booking, account: holder.account, service: 'Ganti oli', scheduled_at: holder.scheduled_at)

      expect(booking.status).to be_nil
      expect { booking.review!(1, create(:user, account: holder.account)) }.to raise_error(CustomExceptions::Booking::SlotTaken)
      expect(booking.reload).to have_attributes(status: nil, reviewed_version: nil)
    end

    it 'leaves the slots of another account alone' do
      expect(create(:booking, status: :confirmed, service: 'Ganti oli', scheduled_at: holder.scheduled_at)).to be_persisted
    end
  end

  describe 'two requests for one slot at once (#210)' do
    self.use_transactional_tests = false

    # The requests commit, so the rows go once the example ends. Truncating every table outruns the statement timeout.
    after do
      connection = ActiveRecord::Base.connection
      filled = (connection.tables - %w[schema_migrations ar_internal_metadata]).select do |table|
        connection.select_value("SELECT EXISTS (SELECT 1 FROM #{connection.quote_table_name(table)})")
      end
      connection.disable_referential_integrity { filled.each { |table| connection.delete("DELETE FROM #{connection.quote_table_name(table)}") } }
    end

    # The first request holds the slot without committing yet; the second must wait for it, and then sees its booking.
    it 'makes the later request wait for the earlier one and then refuses it' do
      first = create(:booking, service: 'Ganti oli', scheduled_at: Time.utc(2026, 11, 25, 3, 0))
      second = create(:booking, account: first.account, service: 'ganti OLI', scheduled_at: first.scheduled_at)
      taken = Queue.new
      release = Queue.new

      earlier = Thread.new do
        described_class.connection_pool.with_connection do
          described_class.transaction do
            first.confirmed!
            taken << true
            release.pop
          end
        end
      end
      taken.pop
      later = Thread.new do
        described_class.connection_pool.with_connection { second.confirmed! }
      rescue CustomExceptions::Booking::SlotTaken
        :slot_taken
      end

      waiting = "SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND NOT granted"
      Timeout.timeout(5) { sleep 0.05 until ActiveRecord::Base.connection.select_value(waiting).positive? }
      release << true
      earlier.join

      expect(later.value).to eq(:slot_taken)
      expect(first.reload).to be_confirmed
      expect(second.reload.status).to be_nil
    ensure
      release << true
      [earlier, later].compact.each { |thread| thread.join(5) }
    end
  end
end
