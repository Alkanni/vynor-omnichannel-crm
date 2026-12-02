# == Schema Information
#
# Table name: ai_agent_takeovers
#
#  id                   :bigint           not null, primary key
#  generation           :integer          not null
#  restored_at          :datetime
#  skip_reason          :string
#  taken_at             :datetime         not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#  conversation_id      :bigint           not null
#  inbox_id             :bigint           not null
#  previous_assignee_id :bigint
#  user_id              :bigint           not null
#
# Indexes
#
#  index_ai_agent_takeovers_active_on_conversation  (conversation_id) UNIQUE WHERE (restored_at IS NULL)
#  index_ai_agent_takeovers_active_on_inbox         (inbox_id) WHERE (restored_at IS NULL)
#
# An open conversation the AI agent took over when an administrator turned it on for the inbox (see
# AiAgents::TakeoverJob). It stays active until turning the agent off returns the conversation to people (see
# AiAgents::RestoreJob): restored_at is when that happened, and skip_reason the status of a conversation the restore left
# as it was because it was no longer pending (resolved, snoozed, or open again because a person took it back) (#220).
class AiAgent::Takeover < ApplicationRecord
  belongs_to :account
  belongs_to :inbox
  belongs_to :conversation
  # The administrator who turned the agent on, and the agent who had the conversation; either may be deleted since.
  belongs_to :user, optional: true
  belongs_to :previous_assignee, class_name: 'User', optional: true

  scope :active, -> { where(restored_at: nil) }
end
