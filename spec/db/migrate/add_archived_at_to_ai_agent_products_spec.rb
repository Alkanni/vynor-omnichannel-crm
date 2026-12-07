require 'rails_helper'
require Rails.root.join('db/migrate/20261204120000_add_archived_at_to_ai_agent_products')

RSpec.describe AddArchivedAtToAiAgentProducts do
  let(:migration) { described_class.new.tap { |migration| migration.verbose = false } }
  let(:connection) { ActiveRecord::Base.connection }
  let(:parent) { create(:ai_agent_variable_product, variant_names: %w[1L 4L]) }

  after { AiAgent::Product.reset_column_information }

  def run_sql(sql)
    connection.transaction(requires_new: true) { connection.execute(sql) }
  end

  it 'keeps a variant name unique among the active variants of its product only' do
    archived = parent.variants.second
    AiAgents::Catalog::Lifecycle.new(archived).archive!
    parent.reload.add_variant!(variant_name: '4l', price: 1)

    expect { run_sql("UPDATE ai_agent_products SET archived_at = NULL WHERE id = #{archived.id}") }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'cannot go down while an archived variant shares its name, and going down makes archived products active again' do
    archived = parent.variants.second
    AiAgents::Catalog::Lifecycle.new(archived).archive!
    added = parent.reload.add_variant!(variant_name: '4l', price: 1)
    expect { connection.transaction(requires_new: true) { migration.migrate(:down) } }.to raise_error(ActiveRecord::RecordNotUnique)

    run_sql("DELETE FROM ai_agent_products WHERE id = #{added.id}")
    migration.migrate(:down)
    expect(connection.columns(:ai_agent_products).map(&:name)).not_to include('archived_at')

    migration.migrate(:up)
    AiAgent::Product.reset_column_information
    expect(AiAgent::Product.where(id: [parent.id, *parent.variants.ids]).pluck(:archived_at)).to all(be_nil)
  end
end
