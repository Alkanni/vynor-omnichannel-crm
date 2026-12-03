json.payload @options do |option|
  json.partial! 'api/v1/models/ai_agent_product_option', formats: [:json], option: option
end
