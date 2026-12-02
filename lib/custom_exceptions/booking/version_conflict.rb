# frozen_string_literal: true

# A staff change sent with a version of the booking that is no longer its latest (see Booking#version), since someone, or
# the AI agent, changed it after the user loaded it. error_code tells the dashboard to load the booking again.
class CustomExceptions::Booking::VersionConflict < CustomExceptions::Base
  def message
    I18n.t('bookings.errors.version_conflict', id: @data.id)
  end

  def to_hash
    { message: message, error_code: 'booking_version_conflict' }
  end

  def http_status
    422
  end
end
