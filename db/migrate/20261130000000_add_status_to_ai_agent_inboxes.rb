class AddStatusToAiAgentInboxes < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_agent_inboxes, :status, :integer, default: 0, null: false
  end
end
