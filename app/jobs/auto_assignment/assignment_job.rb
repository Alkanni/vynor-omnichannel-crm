class AutoAssignment::AssignmentJob < ApplicationJob
  queue_as :default

  IN_FLIGHT_TTL = 5.minutes

  # Coalesce per inbox: at most one AssignmentJob per inbox is in-flight
  # (queued or running) at any time. The marker carries a token so a job only
  # releases its own claim (a newer job may have taken it after a TTL lapse).
  def self.enqueue_for_inbox(inbox_id)
    return true if claim_and_enqueue(inbox_id)

    # The in-flight job may have scanned before this trigger's change: ask it to run once more
    # when it finishes, then retry the claim in case it released before it could see the marker.
    ::Redis::Alfred.set(format(::Redis::Alfred::AUTO_ASSIGNMENT_RERUN_KEY, inbox_id: inbox_id), 1, ex: IN_FLIGHT_TTL)
    claim_and_enqueue(inbox_id)
  end

  def self.claim_and_enqueue(inbox_id)
    key = format(::Redis::Alfred::AUTO_ASSIGNMENT_IN_FLIGHT_KEY, inbox_id: inbox_id)
    token = SecureRandom.uuid
    return false unless ::Redis::Alfred.set(key, token, nx: true, ex: IN_FLIGHT_TTL)

    return true if perform_later(inbox_id: inbox_id, token: token)

    # Enqueue was halted; release our own claim so the inbox isn't gated until the TTL.
    ::Redis::Alfred.delete_if_equals(key, token)
    false
  rescue StandardError
    # Enqueue raised after we claimed the gate; release our own claim, then re-raise.
    ::Redis::Alfred.delete_if_equals(key, token)
    raise
  end
  private_class_method :claim_and_enqueue

  def perform(inbox_id:, token: nil)
    inbox = Inbox.find_by(id: inbox_id)
    return unless inbox

    service = AutoAssignment::AssignmentService.new(inbox: inbox)
    assigned_count = service.perform_bulk_assignment(limit: bulk_assignment_limit)
    Rails.logger.info "Assigned #{assigned_count} conversations for inbox #{inbox.id}"
  rescue StandardError => e
    Rails.logger.error "Bulk assignment failed for inbox #{inbox_id}: #{e.message}"
    raise e if Rails.env.test?
  ensure
    release_in_flight(inbox_id, token)
    rerun_key = format(::Redis::Alfred::AUTO_ASSIGNMENT_RERUN_KEY, inbox_id: inbox_id)
    self.class.enqueue_for_inbox(inbox_id) if ::Redis::Alfred.delete(rerun_key).positive?
  end

  private

  # Release the in-flight marker only if we still own it. The atomic
  # compare-and-delete ensures a job whose TTL lapsed can't delete a newer
  # job's claim. Tokenless (pre-deploy) jobs never claimed a key, so skip.
  def release_in_flight(inbox_id, token)
    return if token.nil?

    key = format(::Redis::Alfred::AUTO_ASSIGNMENT_IN_FLIGHT_KEY, inbox_id: inbox_id)
    ::Redis::Alfred.delete_if_equals(key, token)
  end

  def bulk_assignment_limit
    ENV.fetch('AUTO_ASSIGNMENT_BULK_LIMIT', 100).to_i
  end
end
