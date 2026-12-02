require 'rails_helper'
require Rails.root.join('db/migrate/20261202000000_restructure_booking_statuses')

RSpec.describe RestructureBookingStatuses do
  let(:migration) { described_class.new.tap { |migration| migration.verbose = false } }
  let(:connection) { ActiveRecord::Base.connection }
  let!(:unchecked) { create(:booking) }
  let!(:moved) { create(:booking, status: :rescheduled, version: 2, reviewed_version: 1) }
  let!(:booked) { create(:booking, status: :confirmed, reviewed_version: 1) }

  after { Booking.reset_column_information }

  it 'maps no status and rescheduled back to requested going down, and each status before #226 going up' do
    migration.migrate(:down)
    Booking.reset_column_information

    expect(connection.select_rows('SELECT id, status FROM bookings ORDER BY id')).to eq([[unchecked.id, 0], [moved.id, 0], [booked.id, 1]])
    expect(connection.columns(:bookings).map(&:name)).not_to include('version', 'reviewed_version', 'reviewed_at', 'reviewed_by_id', 'cancel_reason')
    expect(connection.columns(:bookings).find { |column| column.name == 'status' }).to have_attributes(null: false, default: '0')

    # Before #226, rescheduled (5) meant a booking another one replaced: here unchecked replaces moved, and the last one
    # lost its replacement. The others are cancelled (2), completed (3), and no_show (4).
    connection.execute("UPDATE bookings SET status = 5 WHERE id = #{moved.id}")
    connection.execute("UPDATE bookings SET rescheduled_from_id = #{moved.id} WHERE id = #{unchecked.id}")
    cancelled, completed, no_show, orphan = [2, 3, 4, 5].map do |status|
      connection.select_value(<<~SQL.squish)
        INSERT INTO bookings (account_id, conversation_id, contact_id, status, scheduled_at, service, customer_name, details, created_at, updated_at)
        SELECT account_id, conversation_id, contact_id, #{status}, scheduled_at, service, customer_name, details, now(), now()
        FROM bookings WHERE id = #{booked.id} RETURNING id
      SQL
    end

    migration.migrate(:up)
    Booking.reset_column_information

    expect(connection.select_rows('SELECT id, status, version, reviewed_version, reviewed_by_id, cancel_reason FROM bookings ORDER BY id')).to eq(
      [[unchecked.id, nil, 1, nil, nil, nil], [moved.id, 2, 1, nil, nil, "Replaced by booking ##{unchecked.id}"], [booked.id, 1, 1, 1, nil, nil],
       [cancelled, 2, 1, nil, nil, nil], [completed, 1, 1, 1, nil, nil], [no_show, 1, 1, 1, nil, nil], [orphan, 2, 1, nil, nil, nil]]
    )
    expect(Booking.order(:id).map(&:review_condition)).to eq(%w[unchecked not_applicable checked not_applicable checked checked not_applicable])
  end
end
