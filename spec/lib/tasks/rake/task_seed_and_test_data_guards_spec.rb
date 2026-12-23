require 'rake'
require 'rails_helper'

RSpec.describe Rake::Task do
  let!(:account) { create(:account) }

  describe 'db:seed:reports_data' do
    subject(:task) { described_class['db:seed:reports_data'] }

    before { task.reenable }

    it 'stops before touching the account in production when seeding is not enabled' do
      allow(Rails.env).to receive(:production?).and_return(true)
      create(:team, account: account)

      with_modified_env ACCOUNT_ID: account.id.to_s, ENABLE_ACCOUNT_SEEDING: nil do
        expect { task.invoke }.to raise_error(RuntimeError, 'Account Seeding is not allowed.').and output.to_stdout
      end
      expect(account.teams.count).to eq(1)
    end
  end

  describe 'data:cleanup_test_data' do
    subject(:task) { described_class['data:cleanup_test_data'] }

    before { task.reenable }

    it 'exits without deleting accounts in production' do
      allow(Rails.env).to receive(:production?).and_return(true)
      allow(TestData).to receive(:cleanup)

      expect { task.invoke }.to raise_error(SystemExit).and output(/disabled in production/).to_stdout
      expect(TestData).not_to have_received(:cleanup)
    end

    it 'cleans up outside production' do
      allow(TestData).to receive(:cleanup)

      task.invoke

      expect(TestData).to have_received(:cleanup)
    end
  end

  describe 'search:setup_test_data' do
    subject(:task) { described_class['search:setup_test_data'] }

    before { task.reenable }

    it 'exits without writing data in production' do
      allow(Rails.env).to receive(:production?).and_return(true)
      create(:user, account: account)

      expect { task.invoke }.to raise_error(SystemExit).and output(/disabled in production/).to_stdout
      expect(account.inboxes.count).to eq(0)
    end
  end
end
