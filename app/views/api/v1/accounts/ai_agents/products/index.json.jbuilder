json.currency AiAgent::Product.currency
json.payload do
  json.array! @products do |product|
    json.partial! 'api/v1/models/ai_agent_product', formats: [:json], product: product
  end
end
if @products.respond_to?(:total_count)
  json.meta do
    json.count @products.total_count
    json.current_page @products.current_page
  end
end
