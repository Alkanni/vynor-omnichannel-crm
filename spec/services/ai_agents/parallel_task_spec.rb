require 'rails_helper'

RSpec.describe AiAgents::ParallelTask do
  it 'runs the block in a thread of its own and returns what the block returned' do
    expect(described_class.new { Thread.current }.value).not_to eq(Thread.current)
  end

  it 'raises what the block raised from #value only' do
    task = described_class.new { raise ActiveRecord::QueryCanceled, 'canceling statement due to statement timeout' }

    expect(task.alongside { :checked }).to eq(:checked)
    expect { task.value }.to raise_error(ActiveRecord::QueryCanceled, 'canceling statement due to statement timeout')
  end

  it 'waits for the block after a block that runs alongside it, also when that one raised' do
    done = []
    task = described_class.new do
      sleep 0.1
      done << true
    end

    expect { task.alongside { raise AiAgents::LlmError, 'The AI model returned no valid scope decision' } }.to raise_error(AiAgents::LlmError)
    expect(done).to eq([true])
  end

  context 'without a test transaction, which shares its connection with every thread' do
    self.use_transactional_tests = false

    it 'returns the connection of the block to the pool, also one the block leased' do
      connection = described_class.new { ActiveRecord::Base.lease_connection.tap { |leased| leased.select_value('SELECT 1') } }.value

      expect(connection).not_to be_in_use
    end
  end
end
