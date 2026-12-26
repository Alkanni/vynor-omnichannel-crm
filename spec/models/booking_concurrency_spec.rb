require 'rails_helper'

# Adversarial QA of staff booking changes (#409): two staff members act on the same booking version at the same time.
RSpec.describe Booking do
  self.use_transactional_tests = false

  # The changes commit, so the rows go once the example ends. Truncating every table outruns the statement timeout.
  after do
    connection = ActiveRecord::Base.connection
    filled = (connection.tables - %w[schema_migrations ar_internal_metadata]).select do |table|
      connection.select_value("SELECT EXISTS (SELECT 1 FROM #{connection.quote_table_name(table)})")
    end
    connection.disable_referential_integrity { filled.each { |table| connection.delete("DELETE FROM #{connection.quote_table_name(table)}") } }
  end

  # The edit holds the row lock without committing yet; the cancellation must wait for it and then sees a newer version.
  it 'refuses a cancellation made at the same time as an edit of the same version' do
    booking = create(:booking, status: :confirmed, reviewed_version: 1)
    user = create(:user, account: booking.account)
    edited = Queue.new
    release = Queue.new

    editor = Thread.new do
      described_class.connection_pool.with_connection do
        described_class.transaction do
          described_class.find(booking.id).edit!({ service: 'Ganti oli' }, 1, user)
          edited << true
          release.pop
        end
      end
    end
    edited.pop
    canceller = Thread.new do
      described_class.connection_pool.with_connection { described_class.find(booking.id).cancel!('Pelanggan berhalangan', 1, user) }
      :cancelled
    rescue CustomExceptions::Booking::VersionConflict
      :version_conflict
    end

    waiting = "SELECT count(*) FROM pg_locks WHERE locktype = 'transactionid' AND NOT granted"
    Timeout.timeout(5) { sleep 0.05 until ActiveRecord::Base.connection.select_value(waiting).positive? }
    release << true
    editor.join

    expect(canceller.value).to eq(:version_conflict)
    expect(booking.reload).to have_attributes(service: 'Ganti oli', status: 'confirmed', version: 2, cancel_reason: nil)
  ensure
    release << true
    [editor, canceller].compact.each { |thread| thread.join(5) }
  end
end
