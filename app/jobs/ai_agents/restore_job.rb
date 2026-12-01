# Returns the conversations the AI agent took over (see AiAgents::TakeoverJob) to people after an administrator turned it
# off (see AiAgentInbox#switch!). Every active takeover of the inbox is returned, whatever generation took it, so one a
# stopped restore left behind goes back at the next turn off. Each runs in its own short transaction under the
# connection's row lock, so a later switch stops the job between two conversations. A conversation still pending opens
# again with the agent who had it, while that agent is still a member of the inbox, or with nobody so the inbox's
# auto-assignment picks one; any other conversation is left as it is, with its status as the skip reason. Opening it is
# not a bot handoff, so reports count none. The administrator is told the outcome (#220).
class AiAgents::RestoreJob < ApplicationJob
  BATCH_SIZE = 100

  queue_as :default

  def perform(connection, generation, user)
    counts = Hash.new(0)
    takeovers = AiAgent::Takeover.active.where(inbox_id: connection.inbox_id).order(:id)

    Current.user = user
    # Each restored or skipped takeover stops being active, so every batch starts from the first one left.
    stopped = catch(:stopped) do
      while (ids = takeovers.limit(BATCH_SIZE).ids).any?
        ids.each { |id| counts[restore(connection, id, generation)] += 1 }
      end
      false
    end
    notify(connection, user, counts, stopped)
  ensure
    Current.reset
  end

  private

  def restore(connection, id, generation)
    result = AiAgentInbox.transaction do
      connection.lock!
      # Each switch bumps the generation, so a different one means the agent was turned on again since.
      next :stopped unless connection.generation == generation

      takeover = AiAgent::Takeover.find(id)
      conversation = Conversation.lock.find(takeover.conversation_id)
      unless conversation.pending?
        takeover.update!(restored_at: Time.current, skip_reason: conversation.status)
        next :skipped
      end

      assignee = connection.inbox.members.find_by(id: takeover.previous_assignee_id)
      conversation.update!(status: :open, assignee: assignee, ai_assignee: nil)
      takeover.update!(restored_at: Time.current)
      :restored
    end
    throw :stopped, true if result == :stopped

    result
  end

  def notify(connection, user, counts, stopped)
    return if counts.empty?

    message = I18n.t("ai_agents.inboxes.restore.#{stopped ? 'stopped' : 'finished'}",
                     agent: connection.ai_agent.name, inbox: connection.inbox.name, restored: counts[:restored], skipped: counts[:skipped])
    ActionCableBroadcastJob.perform_later([user.pubsub_token], 'ai_agent.inbox_switch_completed',
                                          { account_id: connection.inbox.account_id, inbox_id: connection.inbox_id, message: message })
  end
end
