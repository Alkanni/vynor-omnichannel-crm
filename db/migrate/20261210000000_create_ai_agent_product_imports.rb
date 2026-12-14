# The product imports of an AI agent (#240): each uploaded spreadsheet is kept as a preview of its rows and product groups,
# then confirmed or cancelled. A confirmed import stays as the import history with the result of each row and group; the
# file itself is never kept. Going down drops the history.
class CreateAiAgentProductImports < ActiveRecord::Migration[7.1]
  def change
    create_table :ai_agent_product_imports do |t|
      t.bigint :account_id, null: false
      t.bigint :ai_agent_id, null: false
      t.bigint :user_id
      t.string :filename, null: false
      t.string :file_format, null: false
      t.string :status, null: false
      t.jsonb :summary, null: false, default: {}
      t.jsonb :rows, null: false, default: []
      t.jsonb :groups, null: false, default: []
      t.datetime :expires_at, null: false
      t.datetime :confirmed_at
      t.datetime :completed_at
      t.timestamps

      t.index :account_id
      t.index [:ai_agent_id, :status]
      t.check_constraint "file_format IN ('xlsx', 'csv')", name: 'ai_agent_product_imports_file_format'
      t.check_constraint "status IN ('previewed', 'queued', 'processing', 'completed', 'failed')", name: 'ai_agent_product_imports_status'
    end
  end
end
