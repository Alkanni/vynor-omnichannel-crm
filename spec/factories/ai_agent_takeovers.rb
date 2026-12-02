# frozen_string_literal: true

FactoryBot.define do
  factory :ai_agent_takeover, class: 'AiAgent::Takeover' do
    conversation
    account { conversation.account }
    inbox { conversation.inbox }
    user { association :user, account: conversation.account, role: :administrator }
    generation { 1 }
    taken_at { Time.current }
  end
end
