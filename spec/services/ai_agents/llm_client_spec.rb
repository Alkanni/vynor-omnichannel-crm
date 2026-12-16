require 'rails_helper'

RSpec.describe AiAgents::LlmClient do
  let(:usage) { { prompt_tokens: 1200, completion_tokens: 40, prompt_tokens_details: { cached_tokens: 1024 } } }
  let(:completion) do
    described_class.new.chat(model: 'gpt-4.1-mini', temperature: 0, instructions: 'Classify the turn.', messages: [{ role: :user, content: 'Halo' }],
                             schema: AiAgents::ScopeGuard::SCHEMA, step: :scope_check)
  end

  before do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
    stub_request(:post, 'https://api.openai.com/v1/chat/completions').to_return(
      status: 200, headers: { 'Content-Type' => 'application/json' },
      body: { id: 'chatcmpl-1', model: 'gpt-4.1-mini', usage: usage, choices: [{ message: { role: 'assistant', content: nil, tool_calls: [
        { id: 'call_1', type: 'function', function: { name: 'ai_agent_scope', arguments: { decision: 'GREETING' }.to_json } }
      ] } }] }.to_json
    )
  end

  it 'returns the arguments of the function call and the tokens, with the cached input apart from the input' do
    expect(completion).to have_attributes(content: { 'decision' => 'GREETING' }, input_tokens: 176, output_tokens: 40, cached_input_tokens: 1024)
  end

  context 'when the gateway does not report cached input' do
    let(:usage) { { prompt_tokens: 1200, completion_tokens: 40 } }

    it 'leaves the cached input tokens nil' do
      expect(completion).to have_attributes(input_tokens: 1200, output_tokens: 40, cached_input_tokens: nil)
    end
  end

  context 'when the model answers too slowly' do
    let(:connections) { [] }

    before do
      stub_request(:post, 'https://api.openai.com/v1/chat/completions').to_raise(Net::ReadTimeout)
      allow(Net::HTTP).to(receive(:new).and_wrap_original { |original, *args| original.call(*args).tap { |http| connections << http } })
    end

    it 'waits 30 s for each answer and asks once more before it fails' do
      expect { completion }.to raise_error(AiAgents::LlmError, /TimeoutError/)
      expect(connections.map(&:read_timeout)).to eq([30, 30])
      expect(a_request(:post, 'https://api.openai.com/v1/chat/completions')).to have_been_made.twice
    end
  end

  describe '#embed' do
    let(:embeddings_url) { 'https://api.openai.com/v1/embeddings' }

    before do
      create(:installation_config, name: 'AI_AGENT_EMBEDDING_MODEL', value: 'text-embedding-3-small')
      stub_request(:post, embeddings_url).to_return(
        { status: 503, headers: { 'Content-Type' => 'application/json' }, body: { error: { message: 'Overloaded' } }.to_json },
        { status: 200, headers: { 'Content-Type' => 'application/json' }, body: { data: [{ embedding: [0.1, 0.2] }] }.to_json }
      )
    end

    it 'sends an embedding with a timeout once, without retrying an error' do
      expect { described_class.new.embed(['Jam buka?'], input_type: :query, timeout: 5) }.to raise_error(AiAgents::LlmError)
      expect(a_request(:post, embeddings_url)).to have_been_made.once
    end

    it 'retries an embedding without a timeout, as for passages and the Retrieval Test' do
      expect(described_class.new.embed(['Jam buka'], input_type: :passage)).to eq([[0.1, 0.2]])
      expect(a_request(:post, embeddings_url)).to have_been_made.twice
    end
  end
end
