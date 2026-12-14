# Products have not used weight since #236, so its column goes (#242). Going down brings the column back empty: its values
# come back only by restoring the backup taken before the drop.
class RemoveWeightFromAiAgentProducts < ActiveRecord::Migration[7.1]
  def change
    remove_column :ai_agent_products, :weight, :integer
  end
end
