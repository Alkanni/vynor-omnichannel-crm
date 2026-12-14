# Who created or changed the product or one of its variants (target), when, and each field's value before (none on
# create) and after, in AiAgent::Product::HISTORY_FIELDS order, a brand, category, or price unit, and the variable product
# of a variant, by its name. The comment names an archive, a restore, a convert, or a move (see
# AiAgents::Catalog::Lifecycle). Where a change came from (remote_address, request_uuid) stays out.
names = { 'brand_id' => @option_names, 'category_id' => @option_names, 'price_unit_id' => @option_names, 'parent_id' => @parent_names }
json.payload @audits do |audit|
  json.id audit.id
  json.action audit.action
  json.target do
    json.id audit.auditable_id
    json.sku audit.auditable.sku
    json.variant_name audit.auditable.variant_name
  end
  if audit.user_type
    json.actor do
      json.type audit.user_type
      json.id audit.user_id
      # None once the user is deleted.
      json.name audit.user&.name
    end
  else
    json.actor nil
  end
  json.changes(AiAgent::Product::HISTORY_FIELDS & audit.audited_changes.keys) do |field|
    from = audit.action == 'update' ? audit.old_attributes[field] : nil
    to = audit.new_attributes[field]
    json.field field
    json.from names.key?(field) ? names[field][from] : from
    json.to names.key?(field) ? names[field][to] : to
  end
  json.comment audit.comment
  json.created_at audit.created_at.iso8601
end
