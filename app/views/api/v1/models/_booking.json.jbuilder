json.id booking.id
# None for a new booking no one checked yet.
json.status booking.status
# What staff send back with a change (see Booking#version).
json.version booking.version
json.review_condition booking.review_condition
# When and by whom it was last checked; none for a booking never checked, or checked before #226 recorded who did.
json.reviewed_at booking.reviewed_at&.iso8601
if booking.reviewed_by
  json.reviewed_by do
    json.id booking.reviewed_by.id
    json.name booking.reviewed_by.name
  end
else
  json.reviewed_by nil
end
# None for a booking cancelled before #226 required a reason.
json.cancel_reason booking.cancel_reason
# The booking this one replaces after the customer rescheduled it.
json.rescheduled_from_id booking.rescheduled_from_id
json.scheduled_at booking.scheduled_at.iso8601
json.service booking.service
json.customer_name booking.customer_name
json.notes booking.notes
json.details booking.details
json.contact do
  json.id booking.contact.id
  json.name booking.contact.name
  json.phone_number booking.contact.phone_number
end
json.conversation do
  json.id booking.conversation.id
  json.display_id booking.conversation.display_id
  json.inbox_id booking.conversation.inbox_id
end
if booking.ai_agent
  json.ai_agent do
    json.id booking.ai_agent.id
    json.name booking.ai_agent.name
  end
else
  json.ai_agent nil
end
json.created_at booking.created_at.iso8601
