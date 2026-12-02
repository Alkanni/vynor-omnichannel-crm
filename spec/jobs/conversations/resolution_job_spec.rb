require 'rails_helper'

RSpec.describe Conversations::ResolutionJob do
  subject(:job) { described_class.perform_later(account: account) }

  let!(:account) { create(:account) }
  let(:label) { create(:label, title: 'auto-resolved', account: account) }
  let!(:conversation) { create(:conversation, account: account) }

  it 'enqueues the job' do
    expect { job }.to have_enqueued_job(described_class)
      .with(account: account)
      .on_queue('low')
  end

  it 'does nothing when there is no auto resolve duration' do
    described_class.perform_now(account: account)
    expect(conversation.reload.status).to eq('open')
  end

  context 'when auto_resolve_ignore_waiting is true' do
    it 'resolves non-waiting conversations if time of inactivity is more than auto resolve duration' do
      account.update(auto_resolve_after: 14_400, auto_resolve_ignore_waiting: true) # 10 days in minutes
      conversation.update(last_activity_at: 13.days.ago, waiting_since: nil)
      described_class.perform_now(account: account)
      expect(conversation.reload.status).to eq('resolved')
    end

    it 'does not resolve waiting conversations even if time of inactivity is more than auto resolve duration' do
      account.update(auto_resolve_after: 14_400, auto_resolve_ignore_waiting: true) # 10 days in minutes
      conversation.update(last_activity_at: 13.days.ago, waiting_since: 13.days.ago)
      described_class.perform_now(account: account)
      expect(conversation.reload.status).to eq('open')
    end
  end

  context 'when auto_resolve_ignore_waiting is false' do
    it 'resolves all conversations if time of inactivity is more than auto resolve duration' do
      account.update(auto_resolve_after: 14_400, auto_resolve_ignore_waiting: false) # 10 days in minutes
      # Create one waiting conversation and one non-waiting conversation
      waiting_conversation = create(:conversation, account: account, last_activity_at: 13.days.ago, waiting_since: 13.days.ago)
      non_waiting_conversation = create(:conversation, account: account, last_activity_at: 13.days.ago, waiting_since: nil)

      described_class.perform_now(account: account)

      expect(waiting_conversation.reload.status).to eq('resolved')
      expect(non_waiting_conversation.reload.status).to eq('resolved')
    end
  end

  # When a contact is deleted, there's a brief window (~50-150ms) where contact_id becomes nil
  # but conversations still exist. If ResolutionJob runs during this window, muted? can crash
  # trying to call blocked? on nil. Fixes # (issue).
  it 'skips orphan conversations without a contact' do
    account.update(auto_resolve_after: 14_400, auto_resolve_ignore_waiting: false) # 10 days in minutes
    orphan_conversation = create(:conversation, account: account, last_activity_at: 13.days.ago, waiting_since: nil)
    orphan_conversation.update_columns(contact_id: nil, contact_inbox_id: nil) # rubocop:disable Rails/SkipsModelValidations
    resolvable_conversation = create(:conversation, account: account, last_activity_at: 13.days.ago, waiting_since: nil)

    described_class.perform_now(account: account)

    expect(orphan_conversation.reload.status).to eq('open')
    expect(resolvable_conversation.reload.status).to eq('resolved')
  end

  it 'adds a label after resolution' do
    account.update(auto_resolve_label: 'auto-resolved', auto_resolve_after: 14_400)
    conversation = create(:conversation, account: account, last_activity_at: 13.days.ago, waiting_since: 13.days.ago)

    described_class.perform_now(account: account)

    expect(conversation.reload.status).to eq('resolved')
    expect(conversation.reload.label_list).to include('auto-resolved')
  end

  it 'resolves only a limited number of conversations in a single execution' do
    stub_const('Limits::BULK_ACTIONS_LIMIT', 2)
    account.update(auto_resolve_after: 14_400, auto_resolve_ignore_waiting: false) # 10 days in minutes
    create_list(:conversation, 3, account: account, last_activity_at: 13.days.ago)
    described_class.perform_now(account: account)
    expect(account.conversations.resolved.count).to eq(Limits::BULK_ACTIONS_LIMIT)
  end

  it 'keeps the inactivity behavior after switching back from the daily mode' do
    account.update!(auto_resolve_after: 14_400, auto_resolve_mode: 'inactivity', auto_resolve_time: '18:00',
                    auto_resolve_timezone: 'Asia/Jakarta')
    conversation.update!(last_activity_at: 13.days.ago)
    recent = create(:conversation, account: account, last_activity_at: 9.days.ago)

    described_class.perform_now(account: account)

    expect(conversation.reload).to be_resolved
    expect(recent.reload).to be_open
  end

  context 'when auto_resolve_mode is daily' do
    let(:zone) { ActiveSupport::TimeZone['Asia/Jakarta'] }
    let(:old_activity) { zone.parse('2026-12-01 17:29') }
    let!(:eligible) { create(:conversation, account: account, last_activity_at: old_activity) }

    before do
      account.update!(auto_resolve_after: 30, auto_resolve_mode: 'daily', auto_resolve_time: '18:00',
                      auto_resolve_timezone: 'Asia/Jakarta', auto_resolve_message: 'Closed for today',
                      auto_resolve_label: label.title)
      conversation.update!(last_activity_at: zone.parse('2026-12-01 17:30'))
    end

    def run_at(local_time)
      travel_to(zone.parse(local_time)) { described_class.perform_now(account: account) }
    end

    def template_count(conversation)
      conversation.messages.where(message_type: :template).count
    end

    it 'does nothing before the scheduled time' do
      run_at('2026-12-01 17:59')

      expect(eligible.reload).to be_open
      expect(account.reload.auto_resolve_last_completed_on).to be_nil
    end

    it 'resolves conversations inactive since before the cutoff and marks the date complete' do
      run_at('2026-12-01 18:02')

      expect(eligible.reload).to be_resolved
      expect(conversation.reload).to be_open
      expect(account.reload.auto_resolve_last_completed_on).to eq('2026-12-01')
    end

    it 'sends the auto-resolve message and applies the label' do
      run_at('2026-12-01 18:02')

      expect(template_count(eligible)).to eq(1)
      expect(eligible.reload.label_list).to include(label.title)
    end

    it 'resolves nothing more on the same date once the run is complete' do
      run_at('2026-12-01 18:02')
      reopened = create(:conversation, account: account, last_activity_at: old_activity)

      run_at('2026-12-01 18:05')

      expect(reopened.reload).to be_open
    end

    it 'keeps the cutoff fixed when the scheduler runs late' do
      late_activity = create(:conversation, account: account, last_activity_at: zone.parse('2026-12-01 17:45'))

      run_at('2026-12-01 19:05')

      expect(eligible.reload).to be_resolved
      expect(late_activity.reload).to be_open
    end

    it 'skips the run of a date that has passed' do
      run_at('2026-12-02 00:05')

      expect(eligible.reload).to be_open
      expect(account.reload.auto_resolve_last_completed_on).to be_nil
    end

    it 'resolves every eligible conversation regardless of the bulk limit' do
      stub_const('Limits::BULK_ACTIONS_LIMIT', 1)
      others = create_list(:conversation, 2, account: account, last_activity_at: old_activity)

      run_at('2026-12-01 18:02')

      expect([eligible, *others].map { |c| c.reload.status }).to all(eq('resolved'))
    end

    it 'leaves pending, snoozed, and resolved conversations untouched' do
      pending = create(:conversation, account: account, status: :pending, last_activity_at: old_activity)
      snoozed = create(:conversation, account: account, status: :snoozed, snoozed_until: 1.day.from_now, last_activity_at: old_activity)
      resolved = create(:conversation, account: account, status: :resolved, last_activity_at: old_activity)

      run_at('2026-12-01 18:02')

      expect([pending, snoozed, resolved].map { |c| c.reload.status }).to eq(%w[pending snoozed resolved])
      expect(template_count(resolved)).to eq(0)
    end

    it 'skips conversations waiting for an agent reply when auto_resolve_ignore_waiting is on' do
      account.update!(auto_resolve_ignore_waiting: true)
      eligible.update!(waiting_since: nil)
      waiting = create(:conversation, account: account, last_activity_at: old_activity, waiting_since: old_activity)

      run_at('2026-12-01 18:02')

      expect(eligible.reload).to be_resolved
      expect(waiting.reload).to be_open
    end

    it 'finishes an interrupted run on the next tick of the same date' do
      others = create_list(:conversation, 2, account: account, last_activity_at: old_activity)
      calls = 0
      allow(MessageTemplates::Template::AutoResolve).to receive(:new).and_wrap_original do |original, **args|
        calls += 1
        raise 'worker stopped' if calls == 2

        original.call(**args)
      end

      expect { run_at('2026-12-01 18:02') }.to raise_error('worker stopped')
      expect(account.reload.auto_resolve_last_completed_on).to be_nil
      expect(account.conversations.resolved.count).to eq(1)

      run_at('2026-12-01 18:05')

      expect([eligible, *others].map { |c| c.reload.status }).to all(eq('resolved'))
      expect([eligible, *others].map { |c| template_count(c) }).to all(eq(1))
      expect(account.reload.auto_resolve_last_completed_on).to eq('2026-12-01')
    end

    it 'does not resolve a conversation that gets a new message after the sweep read it' do
      later = create(:conversation, account: account, last_activity_at: old_activity)
      # rubocop:disable RSpec/AnyInstance
      allow_any_instance_of(Conversation).to receive(:with_lock).and_wrap_original do |original, *args, &block|
        create(:message, account: account, inbox: later.inbox, conversation: later) if later.messages.empty?
        original.call(*args, &block)
      end
      # rubocop:enable RSpec/AnyInstance

      run_at('2026-12-01 18:02')

      expect(eligible.reload).to be_resolved
      expect(later.reload).to be_open
      expect(template_count(later)).to eq(0)
    end

    it 'resolves each conversation once when two runs overlap' do
      other = create(:conversation, account: account, last_activity_at: old_activity)
      overlapped = false
      # rubocop:disable RSpec/AnyInstance
      allow_any_instance_of(Conversation).to receive(:with_lock).and_wrap_original do |original, *args, &block|
        unless overlapped
          overlapped = true
          described_class.perform_now(account: account)
        end
        original.call(*args, &block)
      end
      # rubocop:enable RSpec/AnyInstance

      run_at('2026-12-01 18:02')

      expect([eligible, other].map { |c| c.reload.status }).to all(eq('resolved'))
      expect([eligible, other].map { |c| template_count(c) }).to all(eq(1))
    end
  end
end
