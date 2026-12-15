require 'rails_helper'

RSpec.describe AutoAssignment::AssignmentJob, type: :job do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account, enable_auto_assignment: true) }
  let(:agent) { create(:user, account: account, role: :agent, availability: :online) }

  before do
    create(:inbox_member, inbox: inbox, user: agent)
  end

  describe '#perform' do
    context 'when inbox exists' do
      context 'when auto assignment is enabled' do
        it 'calls the assignment service' do
          service = instance_double(AutoAssignment::AssignmentService)
          allow(AutoAssignment::AssignmentService).to receive(:new).with(inbox: inbox).and_return(service)
          expect(service).to receive(:perform_bulk_assignment).with(limit: 100).and_return(5)

          described_class.new.perform(inbox_id: inbox.id)
        end

        it 'logs the assignment count' do
          service = instance_double(AutoAssignment::AssignmentService)
          allow(AutoAssignment::AssignmentService).to receive(:new).and_return(service)
          allow(service).to receive(:perform_bulk_assignment).and_return(3)
          allow(Rails.logger).to receive(:info)

          described_class.new.perform(inbox_id: inbox.id)

          expect(Rails.logger).to have_received(:info).with("Assigned 3 conversations for inbox #{inbox.id}")
        end

        it 'uses custom bulk limit from environment' do
          allow(ENV).to receive(:fetch).with('AUTO_ASSIGNMENT_BULK_LIMIT', 100).and_return('50')

          service = instance_double(AutoAssignment::AssignmentService)
          allow(AutoAssignment::AssignmentService).to receive(:new).with(inbox: inbox).and_return(service)
          expect(service).to receive(:perform_bulk_assignment).with(limit: 50).and_return(2)

          described_class.new.perform(inbox_id: inbox.id)
        end
      end

      context 'when auto assignment is disabled' do
        before { inbox.update!(enable_auto_assignment: false) }

        it 'calls the service which handles the disabled state' do
          service = instance_double(AutoAssignment::AssignmentService)
          allow(AutoAssignment::AssignmentService).to receive(:new).with(inbox: inbox).and_return(service)
          expect(service).to receive(:perform_bulk_assignment).with(limit: 100).and_return(0)

          described_class.new.perform(inbox_id: inbox.id)
        end
      end
    end

    context 'when inbox does not exist' do
      it 'returns early without processing' do
        expect(AutoAssignment::AssignmentService).not_to receive(:new)

        described_class.new.perform(inbox_id: 999_999)
      end
    end

    context 'when an error occurs' do
      it 'logs the error and re-raises in test environment' do
        service = instance_double(AutoAssignment::AssignmentService)
        allow(AutoAssignment::AssignmentService).to receive(:new).and_return(service)
        allow(service).to receive(:perform_bulk_assignment).and_raise(StandardError, 'Something went wrong')
        allow(Rails.logger).to receive(:error)

        expect do
          described_class.new.perform(inbox_id: inbox.id)
        end.to raise_error(StandardError, 'Something went wrong')

        expect(Rails.logger).to have_received(:error).with("Bulk assignment failed for inbox #{inbox.id}: Something went wrong")
      end
    end
  end

  describe '.enqueue_for_inbox' do
    let(:in_flight_key) { format(Redis::Alfred::AUTO_ASSIGNMENT_IN_FLIGHT_KEY, inbox_id: inbox.id) }
    let(:rerun_key) { format(Redis::Alfred::AUTO_ASSIGNMENT_RERUN_KEY, inbox_id: inbox.id) }
    let(:service) { instance_double(AutoAssignment::AssignmentService, perform_bulk_assignment: 0) }

    before { allow(AutoAssignment::AssignmentService).to receive(:new).and_return(service) }

    after do
      Redis::Alfred.delete(in_flight_key)
      Redis::Alfred.delete(rerun_key)
    end

    it 'runs once more after the in-flight job when a trigger was coalesced into it' do
      tokens = []
      allow(described_class).to receive(:perform_later) { |args| tokens << args[:token] }

      described_class.enqueue_for_inbox(inbox.id)
      expect(described_class.enqueue_for_inbox(inbox.id)).to be(false)
      expect(described_class).to have_received(:perform_later).once

      described_class.new.perform(inbox_id: inbox.id, token: tokens.first)

      expect(described_class).to have_received(:perform_later).twice
      expect(Redis::Alfred.get(in_flight_key)).to eq(tokens.last)
      expect(Redis::Alfred.exists?(rerun_key)).to be(false)
    end

    it 'does not run again when no trigger arrived during the job' do
      tokens = []
      allow(described_class).to receive(:perform_later) { |args| tokens << args[:token] }

      described_class.enqueue_for_inbox(inbox.id)
      described_class.new.perform(inbox_id: inbox.id, token: tokens.first)

      expect(described_class).to have_received(:perform_later).once
      expect(Redis::Alfred.exists?(in_flight_key)).to be(false)
    end

    it 'claims the inbox itself when the in-flight job released before seeing the rerun marker' do
      allow(described_class).to receive(:perform_later).and_return(true)
      allow(Redis::Alfred).to receive(:set).and_call_original
      allow(Redis::Alfred).to receive(:set).with(in_flight_key, anything, nx: true, ex: described_class::IN_FLIGHT_TTL)
                                           .and_return(false, true)

      expect(described_class.enqueue_for_inbox(inbox.id)).to be(true)
      expect(described_class).to have_received(:perform_later).once
    end

    it 'enqueues one run per inbox and coalesces concurrent triggers' do
      allow(described_class).to receive(:perform_later).and_return(true)

      expect(described_class.enqueue_for_inbox(inbox.id)).to be(true)
      expect(described_class.enqueue_for_inbox(inbox.id)).to be(false)
      expect(described_class).to have_received(:perform_later).once
    end

    it 'does not release a newer run marker when its own token is stale' do
      key = format(Redis::Alfred::AUTO_ASSIGNMENT_IN_FLIGHT_KEY, inbox_id: inbox.id)
      Redis::Alfred.set(key, 'newer-token', ex: 300)
      allow(AutoAssignment::AssignmentService).to receive(:new)
        .and_return(instance_double(AutoAssignment::AssignmentService, perform_bulk_assignment: 0))

      described_class.new.perform(inbox_id: inbox.id, token: 'stale-token')

      expect(Redis::Alfred.get(key)).to eq('newer-token')
    end
  end

  describe 'job configuration' do
    it 'is queued in the default queue' do
      expect(described_class.queue_name).to eq('default')
    end
  end
end
