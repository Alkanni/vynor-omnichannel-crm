require 'rails_helper'

RSpec.describe Seeders::AccountSeeder do
  describe '.allowed?' do
    context 'when running in production' do
      before { allow(Rails.env).to receive(:production?).and_return(true) }

      it 'is false when ENABLE_ACCOUNT_SEEDING is not set' do
        with_modified_env ENABLE_ACCOUNT_SEEDING: nil do
          expect(described_class.allowed?).to be(false)
        end
      end

      it 'is falsey when ENABLE_ACCOUNT_SEEDING is blank' do
        with_modified_env ENABLE_ACCOUNT_SEEDING: '' do
          expect(described_class).not_to be_allowed
        end
      end

      %w[false 0].each do |value|
        it "is false when ENABLE_ACCOUNT_SEEDING is #{value.inspect}" do
          with_modified_env ENABLE_ACCOUNT_SEEDING: value do
            expect(described_class.allowed?).to be(false)
          end
        end
      end

      it 'is true when ENABLE_ACCOUNT_SEEDING is "true"' do
        with_modified_env ENABLE_ACCOUNT_SEEDING: 'true' do
          expect(described_class.allowed?).to be(true)
        end
      end

      it 'refuses to build a seeder when seeding is not allowed' do
        with_modified_env ENABLE_ACCOUNT_SEEDING: 'false' do
          expect { described_class.new(account: build(:account)) }.to raise_error(RuntimeError, 'Account Seeding is not allowed.')
        end
      end
    end

    it 'is true outside production when ENABLE_ACCOUNT_SEEDING is not set' do
      with_modified_env ENABLE_ACCOUNT_SEEDING: nil do
        expect(described_class.allowed?).to be(true)
      end
    end
  end
end
