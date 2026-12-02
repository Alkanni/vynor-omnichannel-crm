require 'rails_helper'

RSpec.describe AiAgents::RestoreJob do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator, name: 'Admin Satu') }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:ai_agent) { create(:ai_agent, account: account, name: 'Sales AI') }
  let(:inbox) { create(:inbox, account: account, name: 'WhatsApp') }
  let!(:connection) { create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox, status: :inactive) }
  let!(:taken) { create(:conversation, account: account, inbox: inbox, assignee: agent) }
  let!(:takeover) { create(:ai_agent_takeover, conversation: taken, previous_assignee: agent, user: admin, generation: 1) }

  # The agent was turned on with a takeover (generation 1), which moved the conversation to pending, and has just been
  # turned off (generation 2).
  before do
    create(:inbox_member, inbox: inbox, user: agent)
    connection.update!(status: :active, generation: 1)
    taken.update!(status: :pending)
    connection.update!(status: :inactive, generation: 2)
  end

  it 'opens a conversation still pending again with the agent who had it' do
    described_class.perform_now(connection, 2, admin)

    expect(taken.reload).to be_open
    expect(taken.assignee).to eq(agent)
    expect(taken.ai_assignee).to be_nil
    expect(takeover.reload).to have_attributes(restored_at: be_present, skip_reason: nil)
    expect(Conversations::ActivityMessageJob).to have_been_enqueued
      .with(taken, hash_including(content: 'Conversation was reopened by Admin Satu'))
  end

  it 'opens it without an assignee when that agent left the inbox, so auto-assignment picks one' do
    inbox.inbox_members.find_by(user: agent).destroy!
    online = create(:user, account: account, role: :agent, auto_offline: false)
    create(:inbox_member, inbox: inbox, user: online)
    allow(Redis::Alfred).to receive(:rpoplpush).and_return(online.id)

    described_class.perform_now(connection, 2, admin)

    expect(taken.reload).to be_open
    expect(taken.assignee).to eq(online)
  end

  it 'leaves it unassigned when that agent left the inbox and auto-assignment is off' do
    inbox.inbox_members.find_by(user: agent).destroy!
    inbox.update!(enable_auto_assignment: false)

    described_class.perform_now(connection, 2, admin)

    expect(taken.reload).to be_open
    expect(taken.assignee).to be_nil
    expect(taken.ai_assignee).to be_nil
  end

  it 'leaves conversations that are no longer pending as they are and records why' do
    resolved = create(:ai_agent_takeover, conversation: create(:conversation, account: account, inbox: inbox).tap(&:resolved!))
    snoozed = create(:ai_agent_takeover, conversation: create(:conversation, account: account, inbox: inbox).tap(&:snoozed!))
    taken.update!(status: :open, ai_assignee: nil, assignee: agent)

    described_class.perform_now(connection, 2, admin)

    expect(takeover.reload).to have_attributes(restored_at: be_present, skip_reason: 'open')
    expect(resolved.reload).to have_attributes(restored_at: be_present, skip_reason: 'resolved')
    expect(snoozed.reload).to have_attributes(restored_at: be_present, skip_reason: 'snoozed')
    expect(resolved.conversation.reload).to be_resolved
    expect(snoozed.conversation.reload).to be_snoozed
    expect(ActionCableBroadcastJob).to have_been_enqueued.with(
      [admin.pubsub_token], 'ai_agent.inbox_switch_completed',
      { account_id: account.id, inbox_id: inbox.id,
        message: 'Return to agents in WhatsApp finished: 0 returned from Sales AI, skipped 3 that were no longer pending.' }
    )
  end

  it 'leaves pending conversations the agent did not take over with the agent' do
    held = create(:conversation, account: account, inbox: inbox).tap { |conversation| conversation.update!(status: :pending) }

    described_class.perform_now(connection, 2, admin)

    expect(held.reload).to be_pending
    expect(held.ai_assignee).to eq(ai_agent)
    expect(AiAgents::ConversationSession.new(conversation: held, ai_agent: ai_agent).ai_active?).to be(true)
  end

  it 'returns takeovers of earlier generations too' do
    earlier = create(:conversation, account: account, inbox: inbox).tap { |conversation| conversation.update!(status: :pending) }
    create(:ai_agent_takeover, conversation: earlier, generation: 0)

    described_class.perform_now(connection, 2, admin)

    expect([taken.reload, earlier.reload]).to all(be_open)
    expect(AiAgent::Takeover.active).to be_empty
  end

  it 'works through every batch' do
    stub_const("#{described_class}::BATCH_SIZE", 1)
    others = create_list(:conversation, 2, account: account, inbox: inbox).each do |conversation|
      conversation.update!(status: :pending)
      create(:ai_agent_takeover, conversation: conversation)
    end

    described_class.perform_now(connection, 2, admin)

    expect([taken, *others].map { |conversation| conversation.reload.status }).to all(eq('open'))
  end

  it 'stops as soon as the AI agent is turned on again' do
    later = create(:conversation, account: account, inbox: inbox).tap { |conversation| conversation.update!(status: :pending) }
    create(:ai_agent_takeover, conversation: later)
    calls = 0
    allow(connection).to receive(:lock!).and_wrap_original do |original|
      calls += 1
      AiAgentInbox.find(connection.id).switch!('active', user: admin) if calls == 2
      original.call
    end

    described_class.perform_now(connection, 2, admin)

    expect(taken.reload).to be_open
    expect(later.reload).to be_pending
    expect(later.ai_agent_takeovers.active).to exist
    expect(ActionCableBroadcastJob).to have_been_enqueued.with(
      [admin.pubsub_token], 'ai_agent.inbox_switch_completed',
      { account_id: account.id, inbox_id: inbox.id,
        message: 'Return to agents in WhatsApp stopped when the AI agent was switched again: 1 returned from Sales AI, ' \
                 'skipped 0 that were no longer pending.' }
    )
  end

  it 'does nothing without an active takeover' do
    takeover.update!(restored_at: Time.current)

    described_class.perform_now(connection, 2, admin)

    expect(taken.reload).to be_pending
    expect(ActionCableBroadcastJob).not_to have_been_enqueued.with(anything, 'ai_agent.inbox_switch_completed', anything)
  end

  it 'is not a bot handoff in reports' do
    perform_enqueued_jobs { described_class.perform_now(connection, 2, admin) }

    expect(ReportingEvent.where(conversation: taken, name: 'conversation_opened')).to exist
    expect(ReportingEvent.where(conversation: taken, name: 'conversation_bot_handoff')).not_to exist
  end
end
