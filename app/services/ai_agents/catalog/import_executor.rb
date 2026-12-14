# Saves a confirmed product import (#240), one valid product group at a time, each in a transaction of its own that also
# records its result, so a group that fails changes nothing and keeps no other group from being saved, and an import run
# again after a crash goes on with the groups that have no result yet.
#
# Each group holds a lock on its head product (the simple or variable product), which the product forms and
# AiAgents::Catalog::Lifecycle also take, and checks that the head and its variants are as the preview saw them (see
# AiAgents::Catalog::ImportGroup.fingerprint) and that the SKUs it creates are still free. Otherwise its products changed
# meanwhile: the group is a conflict and nothing of it is saved, the user uploading the file again to import it. The group
# is then planned again on the products as they are and saved, with the user who confirmed the import in the history.
#
# The result of each row then follows that of its group: created, updated, or unchanged for a saved group, conflict or
# failed for one that was not, and invalid, skipped, or unchanged as previewed for the others.
class AiAgents::Catalog::ImportExecutor
  pattr_initialize :import

  def perform
    import.update!(status: 'processing') if import.queued?
    Audited.audit_class.as_user(import.user) do
      import.groups.each_with_index { |group, index| save_group(group, index) if group['status'] == 'valid' && group['result'].nil? }
    end
    finish('completed')
  end

  # Records the result of each row and the count of each, and ends the import with status; a valid group without a result
  # failed, the import having stopped before it.
  def finish(status)
    rows = import.rows.map { |row| row.merge('result' => result_of(row)) }
    import.update!(rows: rows, summary: import.summary.merge('result' => rows.pluck('result').tally), status: status, completed_at: Time.current)
  end

  private

  def save_group(group, index)
    AiAgent::Product.transaction do
      record_result(index, apply(group))
    end
  rescue ActiveRecord::RecordNotUnique
    record_result(index, conflict)
  rescue ActiveRecord::ActiveRecordError => e
    record_result(index, { 'status' => 'failed', 'message' => I18n.t('ai_agents.product_imports.results.failed', error: e.message) })
  end

  def apply(group)
    plan = current_plan(group)
    return conflict unless plan&.status == 'valid'

    plan.save!("import:#{import.id}")
    { 'status' => 'saved' }
  end

  # The group planned again on its products as they are now, holding the lock of its head product, unless they changed
  # since the preview.
  def current_plan(group)
    ai_agent.products.lock.find_by(id: group['head_id']) if group['head_id']
    rows = import.rows.values_at(*group['rows']).map(&:deep_dup)
    products = AiAgents::Catalog::ImportGroup.products(ai_agent, rows)
    return unless unchanged?(group, products)

    AiAgents::Catalog::ImportGroup.new(ai_agent, group['key'], rows, products, AiAgents::Catalog::ImportOptions.new(ai_agent)).plan
  end

  def unchanged?(group, products)
    AiAgents::Catalog::ImportGroup.fingerprint(products[group['key']]) == group['fingerprint'] && group['new_skus'].none? { |sku| products.key?(sku) }
  end

  def conflict
    { 'status' => 'conflict', 'message' => I18n.t('ai_agents.product_imports.results.conflict') }
  end

  # Sets the result of the group in the database alone, so that a group does not write all the others again.
  def record_result(index, result)
    import.groups[index]['result'] = result
    AiAgent::ProductImport.where(id: import.id)
                          .update_all(["groups = jsonb_set(groups, ARRAY[?, 'result'], ?::jsonb)", index.to_s, result.to_json]) # rubocop:disable Rails/SkipsModelValidations
  end

  def result_of(row)
    group = import.groups[row['group']]
    return row['status'] unless group['status'] == 'valid'

    case group.dig('result', 'status')
    when 'saved' then { 'create' => 'created', 'update' => 'updated' }.fetch(row['status'], row['status'])
    when 'conflict' then 'conflict'
    else 'failed'
    end
  end

  def ai_agent
    import.ai_agent
  end
end
