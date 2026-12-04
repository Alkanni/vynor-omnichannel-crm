# Who created or changed the product or one of its variants (target), when, and each field's value before (none on
# create) and after, in AiAgent::Product::HISTORY_FIELDS order, a brand, category, or price unit by its name. The comment
# names an archive or a restore (see AiAgents::Catalog::Lifecycle). Where a change came from (remote_address, request_uuid)
# stays out.
option_fields = %w[brand_id category_id price_unit_id]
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
    json.from option_fields.include?(field) ? @option_names[from] : from
    json.to option_fields.include?(field) ? @option_names[to] : to
  end
  json.comment audit.comment
  json.created_at audit.created_at.iso8601
end
