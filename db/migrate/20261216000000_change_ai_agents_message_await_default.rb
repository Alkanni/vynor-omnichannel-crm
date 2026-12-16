# The Message Await is the quiet time the AI waits for a customer's next message, and a reply now starts no later than
# AiAgents::ReplyJob::MAX_WAIT after the first message of a turn (#304). The 10-second default made up about half of the
# first response time, so agents still on it move to 3 seconds; agents with another value keep it. Rolling back also
# moves agents set to 3 by hand back to 10.
class ChangeAiAgentsMessageAwaitDefault < ActiveRecord::Migration[7.1]
  def up
    change_column_default :ai_agents, :message_await, from: 10, to: 3
    execute 'UPDATE ai_agents SET message_await = 3 WHERE message_await = 10'
  end

  def down
    change_column_default :ai_agents, :message_await, from: 3, to: 10
    execute 'UPDATE ai_agents SET message_await = 10 WHERE message_await = 3'
  end
end
