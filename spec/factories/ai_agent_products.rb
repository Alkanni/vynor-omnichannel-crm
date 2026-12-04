# frozen_string_literal: true

FactoryBot.define do
  factory :ai_agent_product, class: 'AiAgent::Product' do
    ai_agent
    sequence(:name) { |n| "Product #{n}" }
    description { 'Tune up throttle body' }
    price { 285_000 }
    stock { 100 }
  end

  # A variable product, created with a variant of each name in variant_names.
  factory :ai_agent_variable_product, class: 'AiAgent::Product' do
    ai_agent
    product_type { 'variable' }
    sequence(:name) { |n| "Variable product #{n}" }
    description { 'Oli mesin full synthetic' }

    transient do
      variant_names { ['1L'] }
    end

    after(:build) do |product, evaluator|
      evaluator.variant_names.each { |variant_name| product.build_variant(variant_name: variant_name, price: 150_000, stock: 10) }
    end
  end
end
