# == Schema Information
#
# Table name: ai_agent_inboxes
#
#  id          :bigint           not null, primary key
#  status      :integer          default("active"), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  ai_agent_id :bigint           not null
#  inbox_id    :bigint           not null
#
# Indexes
#
#  index_ai_agent_inboxes_on_ai_agent_id  (ai_agent_id)
#  index_ai_agent_inboxes_on_inbox_id     (inbox_id) UNIQUE
#
# An inactive connection keeps the agent's settings but stops it taking new work: new and reopened conversations start
# open for humans (see InboxBotStatus#active_bot?) and automations hand no conversation to it (see
# AutomationRules::ActionService). Conversations already pending, or handed over by a person, stay with the agent (#219).
class AiAgentInbox < ApplicationRecord
  belongs_to :ai_agent
  belongs_to :inbox

  enum :status, { active: 0, inactive: 1 }

  # The inbox payload carries the connected agent and this status, so the dashboard's cached inboxes are refreshed.
  after_commit -> { ai_agent.account&.update_cache_key(Inbox.name.underscore) }

  validate :inbox_belongs_to_agent_account
  validate :inbox_not_connected_elsewhere
  validate :inbox_without_active_agent_bot

  private

  def inbox_belongs_to_agent_account
    errors.add(:inbox, :invalid) unless inbox.account_id == ai_agent.account_id
  end

  def inbox_not_connected_elsewhere
    other = AiAgentInbox.where(inbox_id: inbox_id).where.not(id: id).first
    return if other.blank?

    errors.add(:base, I18n.t('ai_agents.inboxes.errors.already_connected', inbox: inbox.name, agent: other.ai_agent.name))
  end

  # An active Agent Bot takes precedence on the inbox, so the AI Agent would never reply there.
  def inbox_without_active_agent_bot
    errors.add(:base, I18n.t('ai_agents.inboxes.errors.agent_bot_connected', inbox: inbox.name)) if inbox.agent_bot_inbox&.active?
  end
end
