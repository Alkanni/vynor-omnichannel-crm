class CreateAiAgentTakeovers < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_agent_inboxes, :generation, :integer, default: 0, null: false

    create_table :ai_agent_takeovers do |t|
      t.bigint :account_id, null: false
      t.bigint :inbox_id, null: false
      t.bigint :conversation_id, null: false
      t.integer :generation, null: false
      t.bigint :previous_assignee_id
      t.bigint :user_id, null: false
      t.datetime :taken_at, null: false
      t.datetime :restored_at
      t.string :skip_reason
      t.timestamps
    end
    add_index :ai_agent_takeovers, :conversation_id, unique: true, where: 'restored_at IS NULL',
                                                     name: 'index_ai_agent_takeovers_active_on_conversation'
    add_index :ai_agent_takeovers, :inbox_id, where: 'restored_at IS NULL', name: 'index_ai_agent_takeovers_active_on_inbox'
  end
end
