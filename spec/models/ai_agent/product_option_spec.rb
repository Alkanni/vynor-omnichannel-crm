require 'rails_helper'

RSpec.describe AiAgent::ProductOption do
  let(:ai_agent) { create(:ai_agent) }

  it 'takes the account of its AI agent and stores the name trimmed' do
    option = create(:ai_agent_product_option, ai_agent: ai_agent, name: '  Shell ')

    expect(option).to have_attributes(account_id: ai_agent.account_id, name: 'Shell')
  end

  it 'names an option once per kind and AI agent regardless of case' do
    create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell')

    duplicate = build(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: ' shell ')
    expect(duplicate).not_to be_valid
    expect(duplicate.errors.attribute_names).to eq([:name])
    expect(build(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Shell')).to be_valid
    expect(build(:ai_agent_product_option, ai_agent: create(:ai_agent), kind: 'brand', name: 'Shell')).to be_valid
  end

  it 'validates the kind and the name' do
    option = build(:ai_agent_product_option, ai_agent: ai_agent, kind: 'color', name: 'a' * 101)

    expect(option).not_to be_valid
    expect(option.errors.attribute_names).to contain_exactly(:kind, :name)
  end

  describe 'products that use it' do
    let(:brand) { create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell') }
    let!(:product) { create(:ai_agent_product, ai_agent: ai_agent, brand: brand) }
    let!(:other_product) { create(:ai_agent_product, ai_agent: ai_agent) }

    before { allow(Redis::Alfred).to receive(:set).and_return(true) }

    it 'changes them and indexes the AI agent again when it is renamed, recording who renamed it' do
      user = create(:user)

      expect { Audited.audit_class.as_user(user) { brand.update!(name: 'Shell Indonesia') } }
        .to(change { product.reload.updated_at }.and(not_change { other_product.reload.updated_at })
        .and(have_enqueued_job(AiAgents::IndexKnowledgeJob).with(ai_agent)))
      expect(brand.audits.last).to have_attributes(action: 'update', user: user, audited_changes: { 'name' => ['Shell', 'Shell Indonesia'] })
    end

    it 'cannot be deleted while a product uses it' do
      expect(brand.destroy).to be(false)
      expect(brand.errors.full_messages).to eq(['Shell is used by products, so it cannot be deleted. Pick another option for those products first.'])

      product.update!(brand: nil)
      expect(brand.destroy).to be_truthy
    end
  end

  it 'copies itself to another AI agent' do
    option = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
    target = create(:ai_agent)

    expect(option.copy_to!(target)).to have_attributes(ai_agent: target, account_id: target.account_id, kind: 'price_unit', name: 'Liter')
  end
end
