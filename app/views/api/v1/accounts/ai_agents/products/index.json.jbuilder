json.currency AiAgent::Product.currency
json.payload do
  json.array! @products do |product|
    # The active list has the active variants; the archived list all those of an archived product, else those archived on
    # their own (see ProductsController#index).
    variants = if @status == 'active'
                 product.variants.reject(&:archived_at?)
               elsif product.archived_at?
                 product.variants
               else
                 product.variants.select(&:archived_at?)
               end
    json.partial! 'api/v1/models/ai_agent_product', formats: [:json], product: product, variants: variants
  end
end
if @products.respond_to?(:total_count)
  json.meta do
    json.count @products.total_count
    json.current_page @products.current_page
    # The products the list has in each category, by its id, and without one (none), whatever category_id keeps (#321).
    json.category_counts(@category_counts.transform_keys { |id| id || Api::V1::Accounts::AiAgents::ProductsController::UNCATEGORIZED })
  end
end
