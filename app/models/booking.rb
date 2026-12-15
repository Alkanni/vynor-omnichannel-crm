# == Schema Information
#
# Table name: bookings
#
#  id                  :bigint           not null, primary key
#  customer_name       :string           not null
#  details             :jsonb            not null
#  notes               :text
#  scheduled_at        :datetime         not null
#  service             :string           not null
#  cancel_reason       :text
#  reviewed_at         :datetime
#  reviewed_version    :integer
#  status              :integer
#  version             :integer          default(1), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  account_id          :bigint           not null
#  ai_agent_id         :bigint
#  contact_id          :bigint           not null
#  conversation_id     :bigint           not null
#  rescheduled_from_id :bigint
#  reviewed_by_id      :bigint
#
# Indexes
#
#  index_bookings_on_account_id_and_scheduled_at  (account_id,scheduled_at)
#  index_bookings_on_account_id_and_status        (account_id,status)
#  index_bookings_on_ai_agent_id                  (ai_agent_id)
#  index_bookings_on_contact_id                   (contact_id)
#  index_bookings_on_conversation_id              (conversation_id)
#  index_bookings_on_rescheduled_from_id          (rescheduled_from_id)
#
# A booking a customer asked for in a conversation. The AI agent records it, without a status, once the customer confirmed
# its summary (see AiAgents::ActionSchema and AiAgents::ConversationSession#apply!); staff check it (#review!), which
# makes it confirmed (Booked), or cancel it with a reason (#cancel!). details holds the agent's own booking fields
# (AiAgent#booking_fields) as name => value. The AI agent changes or cancels a booking the customer still has at their
# request (#change_for_customer!, #cancel_for_customer!). rescheduled_from links a booking the AI recorded before #227 to
# the one it replaced, which the AI no longer does.
#
# version counts the booking's changes: each change of its fields (see #edit!) and its cancellation add one, while a check
# does not. reviewed_version is the version a user last checked (reviewed_by, at reviewed_at), so a booking is checked
# only while no change came after (see #review_condition). Staff send the version they saw with each change, and a booking
# that changed since is refused (CustomExceptions::Booking::VersionConflict) instead of overwriting the other change.
class Booking < ApplicationRecord
  belongs_to :account
  belongs_to :conversation
  belongs_to :contact
  belongs_to :ai_agent, optional: true
  belongs_to :rescheduled_from, class_name: 'Booking', optional: true
  belongs_to :reviewed_by, class_name: 'User', optional: true

  # None for a new booking no one checked yet. rescheduled is a booking the AI moved, for staff to check again; its value,
  # like the others', is the one it had before #226, which also had requested (0), completed (3), and no_show (4) (see
  # RestructureBookingStatuses). The API and the agents' status messages (AiAgent::BOOKING_MESSAGES) use these names;
  # the dashboard calls them Booked, Reschedule, and Cancel.
  enum :status, { confirmed: 1, cancelled: 2, rescheduled: 5 }
  # The statuses of a booking staff still handle: any but cancelled, which is final.
  OPEN_STATUSES = [nil, 'confirmed', 'rescheduled'].freeze
  # The review filters of the bookings API, each a scope below.
  REVIEW_FILTERS = %w[unchecked needs_check].freeze
  # The orders of the bookings API (see .sorted), a leading - for descending.
  SORTS = %w[upcoming needs_check -updated_at scheduled_at -scheduled_at created_at -created_at customer_name -customer_name
             status -status].freeze
  # What the staff may change on a booking besides its status, in the order an edit's activity names them (see #edit!).
  EDITABLE_FIELDS = %w[service customer_name scheduled_at notes details].freeze
  # What the booking's history keeps, in the order the API lists a change's fields (see #audits); a change of
  # reviewed_version is a check, or an edit that kept the booking checked.
  HISTORY_FIELDS = ['status', *EDITABLE_FIELDS, 'reviewed_version'].freeze
  CANCEL_REASON_MAX_LENGTH = 1_000

  # Each create and change, with who made it: the signed-in user for the staff, whom the gem takes from the request
  # (Audited::Sweeper calls current_user, also set for an access token), and the AI agent for the AI (see
  # AiAgents::ConversationSession#request_booking!). It is written in the same transaction as the change, so a change
  # whose history cannot be written is not made either.
  audited only: HISTORY_FIELDS, on: %i[create update]
  # The gem's own association, which leaves the history of a deleted booking, with the customer's details, behind.
  has_many :audits, -> { order(version: :asc) }, as: :auditable, class_name: 'Audited::Audit', inverse_of: :auditable, dependent: :delete_all

  validates :service, :customer_name, presence: true, length: { maximum: 255 }
  validates :scheduled_at, presence: true
  validates :notes, length: { maximum: 5_000 }
  validates :cancel_reason, length: { maximum: CANCEL_REASON_MAX_LENGTH }

  # The open bookings no one checked yet, and the open bookings whose latest version no one checked, which include them.
  scope :unchecked, -> { where(status: OPEN_STATUSES, reviewed_version: nil) }
  scope :needs_check, -> { where(status: OPEN_STATUSES).where('bookings.reviewed_version IS DISTINCT FROM bookings.version') }

  # A confirmed booking holds its slot, so one recorded, confirmed, or moved to another time or service must find the slot
  # free (#210). Only staff save a booking that way: the AI records bookings without a status, which hold no slot.
  before_save :take_slot!, if: :taking_slot?

  # The name a booking the AI asks for has: the one the model gave, else the contact's, since the model often leaves it
  # blank when the customer never said it; nil when neither has one.
  def self.ai_customer_name(name, contact)
    name.presence || contact&.name.to_s.strip.presence
  end

  # The bookings in one of SORTS, by time without one: upcoming puts the next booking first and those that passed after,
  # the latest first; needs_check puts the open bookings no one checked at their latest version first, then upcoming;
  # -updated_at the last changed first, which for a cancelled booking is its cancellation, since nothing changes it after;
  # and status goes from none (new) to Booked, Reschedule, and Cancel. Of bookings that tie, the one recorded first leads.
  def self.sorted(sort)
    direction = sort&.start_with?('-') ? 'DESC' : 'ASC'
    order(*sort_order(sort&.delete_prefix('-'), direction), :created_at, :id)
  end

  def self.sort_order(column, direction)
    case column
    when nil then [:scheduled_at]
    when 'upcoming' then upcoming_order
    when 'needs_check'
      [Arel.sql("CASE WHEN bookings.status IS DISTINCT FROM #{statuses[:cancelled]} AND " \
                'bookings.reviewed_version IS DISTINCT FROM bookings.version THEN 0 ELSE 1 END'), *upcoming_order]
    when 'status'
      [Arel.sql("CASE WHEN bookings.status IS NULL THEN 0 WHEN bookings.status = #{statuses[:confirmed]} THEN 1 " \
                "WHEN bookings.status = #{statuses[:rescheduled]} THEN 2 ELSE 3 END #{direction}")]
    when 'customer_name' then [Arel.sql("LOWER(bookings.customer_name) #{direction}")]
    else [{ column => direction.downcase }]
    end
  end
  private_class_method :sort_order

  def self.upcoming_order
    now = Time.current
    [Arel.sql(sanitize_sql_array(['bookings.scheduled_at < ?', now])),
     Arel.sql(sanitize_sql_array(['CASE WHEN bookings.scheduled_at >= ? THEN bookings.scheduled_at END', now])),
     { scheduled_at: :desc }]
  end
  private_class_method :upcoming_order

  # The bookings whose notes, detail values (such as the plate number), or contact's phone number (their WhatsApp number)
  # hold text, whatever the case.
  def self.search(text)
    where(<<~SQL.squish, pattern: "%#{sanitize_sql_like(text)}%")
      bookings.notes ILIKE :pattern
      OR EXISTS (SELECT 1 FROM jsonb_each_text(bookings.details) AS detail WHERE detail.value ILIKE :pattern)
      OR EXISTS (SELECT 1 FROM contacts WHERE contacts.id = bookings.contact_id AND contacts.phone_number ILIKE :pattern)
    SQL
  end

  # Not applicable to a cancelled booking, else whether a user checked it never, at an earlier version, or at this one.
  def review_condition
    return 'not_applicable' if cancelled?
    return 'unchecked' if reviewed_version.nil?

    reviewed_version == version ? 'checked' : 'recheck_required'
  end

  # A booking the staff recorded themselves (see Api::V1::Accounts::BookingsController#create), announced in its
  # conversation with who recorded it.
  def record_creation!(user)
    create_activity!(I18n.t('bookings.activity.created', user: user.name, id: id, service: service, scheduled_at: local_time(scheduled_at)))
  end

  # A staff change of the booking's fields at expected_version, recorded in its conversation with who made it and each
  # value before and after. It adds a version, and a checked booking stays checked, by that user, since they made the
  # change; an unchecked one stays unchecked, so an edit never books it nor tells the customer. Values it already has
  # change nothing. The controller refuses a cancelled booking.
  def edit!(attributes, expected_version, user)
    with_lock do
      check_version!(expected_version)
      assign_attributes(attributes)
      changed = changes_to_save.slice(*EDITABLE_FIELDS)
      next if changed.empty?

      checked = review_condition == 'checked'
      self.version += 1
      assign_attributes(reviewed_version: version, reviewed_at: Time.current, reviewed_by: user) if checked
      save!
      create_activity!(I18n.t('bookings.activity.edited', user: user.name, id: id, changes: describe_changes(changed)))
    end
  end

  # A staff check of the booking at expected_version, its latest, which books it (confirmed), recorded in its
  # conversation with who made it. Booking it tells the customer with the confirmed message of its agent, when it has one.
  # A booking checked at that version already changes nothing, so a retry is safe. The controller refuses a cancelled
  # booking; one cancelled meanwhile has another version.
  def review!(expected_version, user)
    with_lock do
      check_version!(expected_version)
      next if review_condition == 'checked'

      newly_booked = !confirmed?
      update!(status: :confirmed, reviewed_version: version, reviewed_at: Time.current, reviewed_by: user)
      create_activity!(I18n.t('bookings.activity.reviewed', user: user.name, id: id, status: I18n.t('bookings.statuses.confirmed')))
      send_status_message! if newly_booked
    end
  end

  # A staff cancellation at expected_version, with the reason, which adds a version, recorded in the booking's
  # conversation with who made it and why, and told the customer with the cancelled message of its agent, when it has
  # one. A cancelled booking stays as it is, so a retry is safe.
  def cancel!(reason, expected_version, user)
    with_lock do
      next if cancelled?

      check_version!(expected_version)
      update!(status: :cancelled, cancel_reason: reason, version: version + 1, audit_comment: reason)
      create_activity!(I18n.t('bookings.activity.cancelled', user: user.name, id: id, reason: reason))
      send_status_message!
    end
  end

  # A change the AI agent made at the customer's request (see AiAgents::ConversationSession#apply!), recorded in the
  # conversation with each value before and after, as a staff edit is. Values left blank keep the booking's, as do the
  # agent fields left out, and values it already has change nothing. A new date or time makes it rescheduled, for the
  # staff to check; any change adds a version, so a checked booking needs checking again, while the status of another
  # change stays. The caller holds the row lock. Returns the activity message, nil when nothing changed.
  def change_for_customer!(attributes, ai_agent)
    assign_attributes(attributes.except(:details).compact_blank.merge(details: details.merge(attributes[:details].to_h.compact_blank)))
    changed = changes_to_save.slice(*EDITABLE_FIELDS)
    return if changed.empty?

    rescheduled = changed.key?('scheduled_at')
    update!(status: rescheduled ? :rescheduled : status, version: version + 1)
    key = rescheduled ? 'rescheduled' : 'changed'
    create_activity!(I18n.t("ai_agents.bookings.#{key}", agent: ai_agent.name, id: id, changes: describe_changes(changed)))
  end

  # The AI agent cancelled the booking at the customer's request (see AiAgents::ConversationSession#apply!), for the reason
  # they gave, else a default one, recorded in its conversation. The agent's reply told the customer, so no status message
  # goes out. The caller holds the row lock. Returns the activity message.
  def cancel_for_customer!(reason, ai_agent)
    reason ||= I18n.t('ai_agents.bookings.default_cancel_reason')
    update!(status: :cancelled, cancel_reason: reason, version: version + 1, audit_comment: reason)
    create_activity!(I18n.t('ai_agents.bookings.cancelled', agent: ai_agent.name, id: id, reason: reason))
  end

  # A booking template of its agent (see AiAgent::BOOKING_TEMPLATES) with the variables of any message (see Liquidable) and
  # the booking's (see BookingDrop). The summary a playground reply shows has no conversation, and so none of its variables.
  # render! raises instead of sending the customer a "Liquid error" text.
  def render_message(template)
    drops = { 'booking' => BookingDrop.new(self), 'agent' => UserDrop.new(ai_agent), 'account' => AccountDrop.new(account) }
    if conversation
      drops.merge!('contact' => ContactDrop.new(conversation.contact), 'conversation' => ConversationDrop.new(conversation),
                   'inbox' => InboxDrop.new(conversation.inbox))
    end
    Liquid::Template.parse(template).render!(drops)
  end

  # In the time zone of the booking's agent, which the AI used to read the customer's time.
  def local_time(time)
    time.in_time_zone(ai_agent&.timezone || 'UTC').strftime('%Y-%m-%d %H:%M %Z')
  end

  private

  def check_version!(expected_version)
    raise CustomExceptions::Booking::VersionConflict, self unless version == expected_version
  end

  def taking_slot?
    confirmed? && (new_record? || will_save_change_to_status? || will_save_change_to_scheduled_at? || will_save_change_to_service?)
  end

  # A slot is the exact time and the service whatever its case, as AiAgents::ConversationSession#holds_booking? compares
  # them, across the whole account. The lock holds the account's slots until the transaction ends, so of two requests for
  # one slot the later one waits and then sees the earlier one's booking.
  def take_slot!
    self.class.connection.execute(self.class.sanitize_sql_array(['SELECT pg_advisory_xact_lock(hashtext(?), ?)', 'bookings', account_id]))
    holder = account.bookings.confirmed.where(scheduled_at: scheduled_at).where.not(id: id).find { |other| other.service.casecmp?(service) }
    raise CustomExceptions::Booking::SlotTaken, holder if holder
  end

  # The agent sends it, so a conversation the AI still handles stays with the AI (see Message#human_response?), and, as for
  # the agent's replies, it leaves waiting_since alone once a human handles the conversation. A channel whose reply window
  # has closed (see Conversation#can_reply?) gets no message, and the staff are told instead.
  def send_status_message!
    attribute = AiAgent::BOOKING_MESSAGES[status]
    template = ai_agent&.public_send(attribute) if attribute
    return if template.blank?

    status_label = I18n.t("bookings.statuses.#{status}")
    return create_activity!(I18n.t('bookings.activity.message_not_sent', id: id, status: status_label)) unless conversation.can_reply?

    conversation.messages.create!(
      account_id: account_id, inbox_id: conversation.inbox_id, message_type: :outgoing, sender: ai_agent,
      content: render_message(template), preserve_waiting_since: conversation.open?
    )
  end

  def describe_changes(changed)
    changed.map { |field, (from, to)| "#{self.class.human_attribute_name(field)}: #{describe_value(from)} → #{describe_value(to)}" }.join('; ')
  end

  def describe_value(value)
    case value
    when Time then local_time(value)
    when Hash then value.map { |name, text| "#{name} #{text.presence || '-'}" }.join(', ').presence || '-'
    else value.presence || '-'
    end
  end

  def create_activity!(content)
    conversation.messages.create!(account_id: account_id, inbox_id: conversation.inbox_id, message_type: :activity, content: content)
  end
end
