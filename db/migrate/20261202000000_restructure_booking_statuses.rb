# Booking statuses become none (a new booking), confirmed (Booked), rescheduled (moved by the AI, to check again), and
# cancelled, with the staff check kept apart as the version a user checked (#226). The old values map as follows:
# requested (0) becomes none and unchecked; completed (3) and no_show (4) become confirmed, which loses what they said;
# confirmed and those two count as checked at version 1, with no reviewer, since none was recorded; rescheduled (5),
# which meant "replaced by another booking", becomes cancelled with the booking that replaced it as the reason.
# down maps none and rescheduled back to requested; completed, no_show, and the replaced bookings do not come back.
class RestructureBookingStatuses < ActiveRecord::Migration[7.1]
  def up
    change_column_null :bookings, :status, true
    change_column_default :bookings, :status, from: 0, to: nil
    add_column :bookings, :version, :integer, null: false, default: 1
    add_column :bookings, :reviewed_version, :integer
    add_column :bookings, :reviewed_at, :datetime
    add_column :bookings, :reviewed_by_id, :bigint
    add_column :bookings, :cancel_reason, :text

    execute <<~SQL.squish
      UPDATE bookings SET status = 2, cancel_reason = (
        SELECT 'Replaced by booking #' || MIN(replacements.id) FROM bookings replacements WHERE replacements.rescheduled_from_id = bookings.id
      ) WHERE status = 5
    SQL
    execute 'UPDATE bookings SET status = 1 WHERE status IN (3, 4)'
    execute 'UPDATE bookings SET reviewed_version = 1 WHERE status = 1'
    execute 'UPDATE bookings SET status = NULL WHERE status = 0'
  end

  def down
    execute 'UPDATE bookings SET status = 0 WHERE status IS NULL OR status = 5'
    remove_column :bookings, :cancel_reason
    remove_column :bookings, :reviewed_by_id
    remove_column :bookings, :reviewed_at
    remove_column :bookings, :reviewed_version
    remove_column :bookings, :version
    change_column_default :bookings, :status, from: nil, to: 0
    change_column_null :bookings, :status, false
  end
end
