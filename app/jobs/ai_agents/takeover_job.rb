# Takes the open conversations of an inbox over for its AI agent after an administrator turned it on with a takeover
# scope (see AiAgentInbox#switch!): unassigned takes those without an assignee, all also those people handle. They are
# taken in id order (#246), each moving to pending in its own short transaction under the connection's row lock, which a
# later switch waits for, so a switch stops the job between two conversations; the conversation is checked again there,
# since a person may have changed it after it was picked. The AI then answers a customer message still waiting for a
# reply, unless it is older than UNANSWERED_MESSAGE_MAX_AGE. The administrator is told the outcome (#220).
class AiAgents::TakeoverJob < ApplicationJob
  BATCH_SIZE = 100
  UNANSWERED_MESSAGE_MAX_AGE = 2.hours

  queue_as :default

  def perform(connection, generation, scope, user)
    counts = Hash.new(0)
    candidates = connection.inbox.conversations.open
    candidates = candidates.where(assignee_id: nil) if scope == 'unassigned'

    Current.user = user
    stopped = catch(:stopped) do
      # in_batches yields each batch without an order, so its ids would come in the order the table stores them.
      candidates.in_batches(of: BATCH_SIZE) do |batch|
        batch.order(:id).ids.each { |id| counts[take_over(connection, id, generation, scope, user)] += 1 }
      end
      false
    end
    notify(connection, user, counts, stopped)
  ensure
    Current.reset
  end

  private

  def take_over(connection, id, generation, scope, user)
    conversation = nil
    result = AiAgentInbox.transaction do
      connection.lock!
      # Each switch bumps the generation, so a different one means the agent was turned off (or off and on) since.
      next :stopped unless connection.generation == generation

      conversation = Conversation.lock.find(id)
      next :skipped unless conversation.open? && (scope == 'all' || conversation.assignee_id.nil?)

      record_takeover(connection, conversation, generation, user)
      conversation.update!(status: :pending)
      :moved
    end
    throw :stopped, true if result == :stopped

    answer_waiting_customer(conversation) if result == :moved
    result
  end

  # A takeover still active here was ended by a person taking the conversation back before a restore reached it.
  def record_takeover(connection, conversation, generation, user)
    now = Time.current
    conversation.ai_agent_takeovers.active.update_all(restored_at: now, skip_reason: conversation.status, updated_at: now) # rubocop:disable Rails/SkipsModelValidations
    conversation.ai_agent_takeovers.create!(account_id: conversation.account_id, inbox: connection.inbox, generation: generation,
                                            previous_assignee_id: conversation.assignee_id, user: user, taken_at: now)
  end

  def answer_waiting_customer(conversation)
    message = conversation.messages.where(private: false).where.not(message_type: :activity).reorder(:id).last
    return unless message&.incoming? && message.created_at > UNANSWERED_MESSAGE_MAX_AGE.ago

    AiAgents::ReplyJob.perform_later(message)
  end

  def notify(connection, user, counts, stopped)
    return if counts.empty?

    message = I18n.t("ai_agents.inboxes.takeover.#{stopped ? 'stopped' : 'finished'}",
                     agent: connection.ai_agent.name, inbox: connection.inbox.name, moved: counts[:moved], skipped: counts[:skipped])
    ActionCableBroadcastJob.perform_later([user.pubsub_token], 'ai_agent.inbox_switch_completed',
                                          { account_id: connection.inbox.account_id, inbox_id: connection.inbox_id, message: message })
  end
end
