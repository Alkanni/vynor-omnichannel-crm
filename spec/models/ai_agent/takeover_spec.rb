require 'rails_helper'

RSpec.describe AiAgent::Takeover do
  it 'keeps a single active takeover per conversation' do
    takeover = create(:ai_agent_takeover)

    expect { create(:ai_agent_takeover, conversation: takeover.conversation) }.to raise_error(ActiveRecord::RecordNotUnique)

    takeover.update!(restored_at: Time.current)
    again = create(:ai_agent_takeover, conversation: takeover.conversation)

    expect(described_class.active).to eq([again])
  end

  it 'goes with its conversation' do
    takeover = create(:ai_agent_takeover)

    takeover.conversation.destroy!

    expect(described_class.exists?(takeover.id)).to be(false)
  end
end
