require 'rails_helper'

RSpec.describe AiAgents::TakeoverJob do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator, name: 'Admin Satu') }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:ai_agent) { create(:ai_agent, account: account, name: 'Sales AI') }
  let(:inbox) { create(:inbox, account: account, name: 'WhatsApp') }
  let!(:connection) { create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox, status: :inactive) }
  let!(:assigned) { create(:conversation, account: account, inbox: inbox, assignee: agent) }
  let!(:unassigned) { create(:conversation, account: account, inbox: inbox) }
  let!(:other_unassigned) { create(:conversation, account: account, inbox: inbox) }

  # The conversations started open while the agent was off, and an administrator has just turned it on.
  before do
    create(:inbox_member, inbox: inbox, user: agent)
    connection.update!(status: :active, generation: 1)
  end

  it 'takes over only the open conversations without an assignee for the unassigned scope' do
    described_class.perform_now(connection, 1, 'unassigned', admin)

    [unassigned, other_unassigned].each do |conversation|
      expect(conversation.reload).to be_pending
      expect(conversation.ai_assignee).to eq(ai_agent)
      expect(conversation.ai_agent_takeovers.sole).to have_attributes(inbox_id: inbox.id, generation: 1, previous_assignee_id: nil,
                                                                      user_id: admin.id, restored_at: nil)
    end
    expect(assigned.reload).to be_open
    expect(assigned.assignee).to eq(agent)
    expect(assigned.ai_agent_takeovers).to be_empty
    expect(Conversations::ActivityMessageJob).to have_been_enqueued
      .with(unassigned, hash_including(content: 'Conversation was marked as pending by Admin Satu'))
  end

  it 'also takes over the conversations people handle for the all scope and remembers their assignee' do
    described_class.perform_now(connection, 1, 'all', admin)

    expect(assigned.reload).to be_pending
    expect(assigned.assignee).to be_nil
    expect(assigned.ai_assignee).to eq(ai_agent)
    expect(assigned.ai_agent_takeovers.sole.previous_assignee).to eq(agent)
    expect(AiAgent::Takeover.active.where(inbox: inbox).count).to eq(3)
  end

  it 'checks each conversation again when it comes to it' do
    allow(connection).to receive(:lock!).and_wrap_original do |original|
      unassigned.update!(assignee: agent) if unassigned.reload.assignee.nil?
      other_unassigned.resolved! if other_unassigned.reload.open?
      original.call
    end

    described_class.perform_now(connection, 1, 'unassigned', admin)

    expect(unassigned.reload).to be_open
    expect(other_unassigned.reload).to be_resolved
    expect(AiAgent::Takeover.count).to eq(0)
  end

  it 'leaves pending, resolved, and snoozed conversations and those of other inboxes alone' do
    pending_conversation = create(:conversation, account: account, inbox: inbox)
    resolved = create(:conversation, account: account, inbox: inbox).tap(&:resolved!)
    snoozed = create(:conversation, account: account, inbox: inbox).tap(&:snoozed!)
    elsewhere = create(:conversation, account: account)

    described_class.perform_now(connection, 1, 'all', admin)

    expect(pending_conversation.reload).to be_pending
    expect(resolved.reload).to be_resolved
    expect(snoozed.reload).to be_snoozed
    expect(elsewhere.reload).to be_open
    expect(AiAgent::Takeover.pluck(:conversation_id)).to contain_exactly(assigned.id, unassigned.id, other_unassigned.id)
  end

  it 'takes over nothing twice' do
    described_class.perform_now(connection, 1, 'all', admin)
    described_class.perform_now(connection, 1, 'all', admin)

    expect(AiAgent::Takeover.count).to eq(3)
  end

  it 'works through every batch' do
    stub_const("#{described_class}::BATCH_SIZE", 1)

    described_class.perform_now(connection, 1, 'all', admin)

    expect(inbox.conversations.open).to be_empty
    expect(AiAgent::Takeover.count).to eq(3)
  end

  it 'takes the conversations over in id order, whatever order the database stores them in' do
    # Inserted from the highest id down while the agent was off, so they stay open and sit in the table in the opposite
    # order of their ids.
    connection.update!(status: :inactive)
    top = Conversation.maximum(:id) + 10
    [top + 2, top + 1, top].each { |id| create(:conversation, id: id, account: account, inbox: inbox) }
    connection.update!(status: :active)
    open_ids = inbox.conversations.open.order(:id).ids

    described_class.perform_now(connection, 1, 'all', admin)

    expect(open_ids.size).to eq(6)
    expect(AiAgent::Takeover.order(:id).pluck(:conversation_id)).to eq(open_ids)
  end

  it 'stops as soon as the AI agent is switched again' do
    calls = 0
    allow(connection).to receive(:lock!).and_wrap_original do |original|
      calls += 1
      AiAgentInbox.find(connection.id).switch!('inactive', user: admin) if calls == 2
      original.call
    end

    described_class.perform_now(connection, 1, 'all', admin)

    expect(AiAgent::Takeover.count).to eq(1)
    expect(inbox.conversations.open.count).to eq(2)
    expect(ActionCableBroadcastJob).to have_been_enqueued.with(
      [admin.pubsub_token], 'ai_agent.inbox_switch_completed',
      { account_id: account.id, inbox_id: inbox.id,
        message: 'AI takeover in WhatsApp stopped when the AI agent was switched again: Sales AI took over 1, skipped 0 that changed meanwhile.' }
    )
  end

  it 'takes over nothing for a generation that has passed' do
    described_class.perform_now(connection, 0, 'all', admin)

    expect(AiAgent::Takeover.count).to eq(0)
    expect(ActionCableBroadcastJob).not_to have_been_enqueued.with(anything, 'ai_agent.inbox_switch_completed', anything)
  end

  it 'tells the administrator what it took over' do
    unassigned.resolved!

    described_class.perform_now(connection, 1, 'all', admin)

    expect(ActionCableBroadcastJob).to have_been_enqueued.with(
      [admin.pubsub_token], 'ai_agent.inbox_switch_completed',
      { account_id: account.id, inbox_id: inbox.id,
        message: 'AI takeover in WhatsApp finished: Sales AI took over 2, skipped 0 that changed meanwhile.' }
    )
  end

  it 'closes a takeover a person ended before a restore reached it and records a new one' do
    old = create(:ai_agent_takeover, conversation: unassigned, generation: 0)

    described_class.perform_now(connection, 1, 'unassigned', admin)

    expect(old.reload).to have_attributes(skip_reason: 'open', restored_at: be_present)
    expect(unassigned.ai_agent_takeovers.active.sole.generation).to eq(1)
  end

  describe 'a customer message waiting for a reply' do
    let(:message_attributes) { { account: account, inbox: inbox } }

    it 'is answered when it is younger than two hours' do
      waiting = create(:message, **message_attributes, conversation: unassigned, message_type: :incoming, created_at: 30.minutes.ago)
      create(:message, **message_attributes, conversation: unassigned, message_type: :outgoing, private: true, sender: agent)
      create(:message, **message_attributes, conversation: unassigned, message_type: :activity, content: 'Assigned')
      create(:message, **message_attributes, conversation: other_unassigned, message_type: :incoming, created_at: 3.hours.ago)
      create(:message, **message_attributes, conversation: assigned, message_type: :incoming, created_at: 40.minutes.ago)
      create(:message, **message_attributes, conversation: assigned, message_type: :outgoing, sender: agent, created_at: 20.minutes.ago)

      described_class.perform_now(connection, 1, 'all', admin)

      expect(AiAgents::ReplyJob).to have_been_enqueued.exactly(:once)
      expect(AiAgents::ReplyJob).to have_been_enqueued.with(waiting)
    end
  end
end
