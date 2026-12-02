# The bookings a customer still has in a conversation (see AiAgents::ConversationSession#bookings), as the actions of an AI
# agent see them (see AiAgents::ActionSchema): each listed in the prompt with a number and its values. A confirmed change
# names that number in "replaces_booking" to change the booking itself, and a clear cancellation names it in
# "cancel_booking", with the customer's reason in "cancel_reason" (#227). A conversation without any gets neither these
# instructions nor these fields, so its prompt and schema stay as they were before #195.
class AiAgents::HeldBookings
  INSTRUCTIONS = <<~TEXT.freeze
    The bookings listed below have a number such as #12, which you never mention to the customer. When a new booking
    replaces one of them, put that number without # in "replaces_booking" of "booking", so the staff need not match them,
    and leave it empty otherwise. When the customer confirms they want to cancel one of them, put its number in
    "cancel_booking" and tell them the booking is cancelled; leave "cancel_booking" empty otherwise. A plain request to
    cancel it is such a confirmation, with or without a reason. A booking with "replaces_booking" changes that booking
    instead of adding one: once the customer confirmed the change, set "create_booking" to true and fill "booking" with
    all of its values after the change, keeping the listed values that do not change. A correction of its name, notes, or
    other details is such a change too, which keeps its date and time and needs no new summary once the customer gave the
    new value. Tell the customer that the change is noted and that the team will check it, without saying the new time is
    free. Put the reason the customer gave for a cancellation in "cancel_reason" in their words, or leave it empty when
    they gave none: the request to cancel is no reason, and never make one up. When the customer only asks whether a
    change or a cancellation is possible, or does not clearly say they want one, such as "kayaknya tidak jadi datang", ask
    them first and leave these fields empty. A cancelled booking is no longer listed and cannot come back: offer a new
    booking or the staff instead. A reply that only tells the customer about the change or the cancellation states no fact
    from the knowledge, so where a "decision" is asked for it is "conversational". Never write a booking number in
    "messages".
  TEXT
  PROPERTIES = {
    cancel_booking: { type: 'string' },
    cancel_reason: { type: 'string', description: 'Why the customer cancels, in their words; empty when they only ask to cancel.' }
  }.freeze

  # bookings: nil, as in the playground without any, is none.
  pattr_initialize [:ai_agent!, :bookings]

  def any? = bookings.to_a.any?

  # Each booking as the prompt lists it, which the reply check also reads (see AiAgents::ActionSchema#known_text): its
  # number, service, local time, and status, then the values the model keeps when it changes the booking. A booking no one
  # checked yet has no status since #226 and is named requested, as before.
  def lines
    bookings.to_a.map do |booking|
      values = { 'customer_name' => booking.customer_name, **booking.details, 'notes' => booking.notes }.compact_blank
      time = booking.scheduled_at.in_time_zone(ai_agent.timezone).strftime('%Y-%m-%d %H:%M')
      ["##{booking.id} #{booking.service}, #{time}, #{booking.status || 'requested'}", *values.map { |name, value| "#{name}: #{value}" }]
        .join('; ')
    end
  end

  # The number the model wrote in a field, as "12" or "#12", else nil, also for a value that is no number.
  def number(value) = value.to_s.strip.delete_prefix('#')[/\A\d+\z/]

  # The booking with that number, nil when the customer has none.
  def find(number) = bookings.to_a.find { |booking| booking.id.to_s == number }

  # The cancellation the model asked for: the id of the booking, with the reason the customer gave, nil for none; or, for a
  # number of none of the bookings, the rejection unknown_booking.
  def cancellation(content)
    number = number(content['cancel_booking'])
    return { booking_cancellation: nil } unless number

    booking = find(number)
    return { booking_cancellation: nil, booking_rejection: :unknown_booking } unless booking

    { booking_cancellation: { id: booking.id, reason: content['cancel_reason'].to_s.strip.presence } }
  end
end
