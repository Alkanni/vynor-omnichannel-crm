require 'rails_helper'

RSpec.describe AiAgents::ProductImportJob do
  let(:ai_agent) { create(:ai_agent) }
  let(:import) do
    ai_agent.product_imports.create!(
      filename: 'p.csv', file_format: 'csv', status: 'queued', expires_at: 1.day.from_now, summary: { 'rows' => 1 },
      rows: [{ 'row' => 2, 'values' => { 'product_type' => 'simple', 'sku' => 'FLT-1' }, 'errors' => [], 'status' => 'create', 'group' => 0 }],
      groups: [{ 'key' => 'FLT-1', 'rows' => [0], 'status' => 'valid', 'fingerprint' => nil, 'new_skus' => ['FLT-1'], 'new_options' => [] }]
    )
  end

  it 'ends the import as failed once its attempts are used up' do
    allow(AiAgents::Catalog::ImportGroup).to receive(:products).and_raise(Redis::CannotConnectError)

    perform_enqueued_jobs { described_class.perform_later(import) }

    expect(import.reload).to have_attributes(status: 'failed', completed_at: be_present)
    expect(import.rows.first['result']).to eq('failed')
    expect(import.summary).to eq('rows' => 1, 'result' => { 'failed' => 1 })
  end
end
