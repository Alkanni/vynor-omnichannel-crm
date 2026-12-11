json.payload do
  json.array! @imports do |import|
    json.partial! 'api/v1/models/ai_agent_product_import', formats: [:json], import: import
  end
end
json.meta do
  json.count @imports.total_count
  json.current_page @imports.current_page
end
