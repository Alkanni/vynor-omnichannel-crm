json.id product.id
json.ai_agent_id product.ai_agent_id
json.sku product.sku
json.product_type product.product_type
json.parent_id product.parent_id
json.name product.name
json.variant_name product.variant_name
json.description product.description
json.brand product.brand&.slice(:id, :kind, :name)
json.category product.category&.slice(:id, :kind, :name)
json.price product.price&.to_f
json.price_type product.price_type
json.price_unit product.price_unit&.slice(:id, :kind, :name)
json.stock product.stock
json.bonus product.bonus
json.image_url product.image_url
json.created_at product.created_at.to_i
json.updated_at product.updated_at.to_i
if product.variable?
  json.variants product.variants do |variant|
    json.partial! 'api/v1/models/ai_agent_product', formats: [:json], product: variant
  end
end
