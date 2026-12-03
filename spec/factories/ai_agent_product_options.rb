# frozen_string_literal: true

FactoryBot.define do
  factory :ai_agent_product_option, class: 'AiAgent::ProductOption' do
    ai_agent
    kind { 'brand' }
    sequence(:name) { |n| "Option #{n}" }
  end
end
