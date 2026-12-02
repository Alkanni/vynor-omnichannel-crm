require 'rails_helper'

RSpec.describe AiAgentInbox do
  let(:account) { create(:account) }
  let(:ai_agent) { create(:ai_agent, account: account) }
  let(:inbox) { create(:inbox, account: account) }

  it 'connects an inbox to a single AI agent' do
    create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox)
    other = build(:ai_agent_inbox, ai_agent: create(:ai_agent, account: account), inbox: inbox)

    expect(other).not_to be_valid
    expect(other.errors.full_messages).to include("#{inbox.name} is already connected to the AI agent #{ai_agent.name}")
  end

  it 'connects an inbox with the AI agent on' do
    connection = create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox)

    expect(connection).to be_active
    expect(inbox.reload).to be_active_bot

    connection.inactive!

    expect(inbox.reload).not_to be_active_bot
  end

  it 'refreshes the cached inboxes of the account when a connection is made, changed, or removed' do
    connection = nil

    travel 2.seconds
    expect { connection = create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox) }.to(change { account.cache_keys[:inbox] })
    travel 2.seconds
    expect { connection.inactive! }.to(change { account.cache_keys[:inbox] })
    travel 2.seconds
    expect { connection.destroy! }.to(change { account.cache_keys[:inbox] })
  end

  it 'rejects inboxes of another account' do
    expect(build(:ai_agent_inbox, ai_agent: ai_agent, inbox: create(:inbox))).not_to be_valid
  end

  it 'rejects inboxes that use an active agent bot' do
    create(:agent_bot_inbox, inbox: inbox)

    expect(build(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox)).not_to be_valid
  end

  describe 'new conversations in a connected inbox' do
    before { create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox) }

    it 'start as pending and are assigned to the AI agent' do
      conversation = create(:conversation, account: account, inbox: inbox)

      expect(inbox.active_bot?).to be(true)
      expect(conversation).to be_pending
      expect(conversation.ai_assignee).to eq(ai_agent)
      expect(conversation.assignee_type).to eq('AiAgent')
    end

    it 'keep a human assignee instead of the AI agent' do
      conversation = create(:conversation, :with_assignee, account: account, inbox: inbox)

      expect(conversation.ai_assignee).to be_nil
    end
  end

  describe '#switch!' do
    let(:admin) { create(:user, account: account, role: :administrator) }
    let!(:connection) { create(:ai_agent_inbox, ai_agent: ai_agent, inbox: inbox, status: :inactive) }

    it 'starts a new generation and takes the chosen open conversations over when turned on' do
      connection.switch!('active', user: admin, takeover: 'unassigned')

      expect(connection.reload).to have_attributes(status: 'active', generation: 1)
      expect(AiAgents::TakeoverJob).to have_been_enqueued.with(connection, 1, 'unassigned', admin)
    end

    it 'takes nothing over when turned on without a takeover scope' do
      connection.switch!('active', user: admin)

      expect(connection.reload).to have_attributes(status: 'active', generation: 1)
      expect(AiAgents::TakeoverJob).not_to have_been_enqueued
    end

    it 'starts a new generation and returns what it took over when turned off' do
      connection.update!(status: :active, generation: 1)

      connection.switch!('inactive', user: admin)

      expect(connection.reload).to have_attributes(status: 'inactive', generation: 2)
      expect(AiAgents::RestoreJob).to have_been_enqueued.with(connection, 2, admin)
    end

    it 'changes nothing when switched to the status it has' do
      connection.switch!('inactive', user: admin)

      expect(connection.reload.generation).to eq(0)
      expect(AiAgents::RestoreJob).not_to have_been_enqueued
    end

    describe 'while a takeover or restore runs' do
      let!(:conversations) { create_list(:conversation, 4, account: account, inbox: inbox) }

      # Switches the agent at the given calls of the connection's row lock, which the jobs take for each conversation.
      before do
        connection.switch!('active', user: admin, takeover: 'unassigned')
        calls = 0
        allow(connection).to receive(:lock!).and_wrap_original do |original|
          calls += 1
          status, takeover = switches[calls]
          described_class.find(connection.id).switch!(status, user: admin, takeover: takeover) if status
          original.call
        end
      end

      context 'when turned off right after it was turned on' do
        let(:switches) { { 3 => %w[inactive none] } }

        it 'takes nothing over after the switch and returns everything it took' do
          AiAgents::TakeoverJob.perform_now(connection, 1, 'unassigned', admin)

          expect(AiAgent::Takeover.count).to eq(2)

          AiAgents::RestoreJob.perform_now(connection, 2, admin)

          expect(conversations.map { |conversation| conversation.reload.status }).to all(eq('open'))
          expect(AiAgent::Takeover.count).to eq(2)
          expect(AiAgent::Takeover.active).to be_empty
        end
      end

      context 'when turned off and on again' do
        let(:switches) { { 3 => %w[inactive none], 5 => %w[active unassigned] } }

        it 'returns the takeovers of every cycle at the next turn off' do
          first, second = conversations

          AiAgents::TakeoverJob.perform_now(connection, 1, 'unassigned', admin)
          AiAgents::RestoreJob.perform_now(connection, 2, admin)

          expect(first.reload).to be_open
          expect(second.reload).to be_pending

          AiAgents::TakeoverJob.perform_now(connection, 3, 'unassigned', admin)

          expect(second.ai_agent_takeovers.active.sole.generation).to eq(1)
          expect(AiAgent::Takeover.active.pluck(:generation)).to contain_exactly(1, 3, 3, 3)

          connection.switch!('inactive', user: admin)
          AiAgents::RestoreJob.perform_now(connection, 4, admin)

          expect(conversations.map { |conversation| conversation.reload.status }).to all(eq('open'))
          expect(AiAgent::Takeover.active).to be_empty
        end
      end
    end
  end

  it 'leaves conversations of inboxes without an AI agent untouched' do
    conversation = create(:conversation, account: account, inbox: inbox)

    expect(inbox.active_bot?).to be(false)
    expect(conversation).to be_open
  end
end
