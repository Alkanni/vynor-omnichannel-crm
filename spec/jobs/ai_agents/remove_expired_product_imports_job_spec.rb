require 'rails_helper'

RSpec.describe AiAgents::RemoveExpiredProductImportsJob do
  let(:ai_agent) { create(:ai_agent) }

  it 'deletes the expired previews only' do
    imports = [['previewed', 1.minute.ago], ['previewed', 1.day.from_now], ['completed', 2.days.ago]].map do |status, expires_at|
      ai_agent.product_imports.create!(filename: 'p.csv', file_format: 'csv', status: status, expires_at: expires_at)
    end

    described_class.perform_now

    expect(AiAgent::ProductImport.ids).to contain_exactly(imports.second.id, imports.third.id)
  end
end
