# The bookings staff see, check, cancel, record, and correct (#178, #196, #226). A user reaches the bookings of the
# conversations they can open (see BookingPolicy); a booking or conversation outside them is not found. index takes
# `status` (one or several of confirmed, rescheduled, and cancelled), `review` (one of Booking::REVIEW_FILTERS), `from`
# and `to` (ISO 8601 times within TIMES; `to` excluded), `contact_id`, `q` (text the notes, details, or contact's phone
# number hold, see Booking.search), `sort` (one of Booking::SORTS), and `page` (within PAGES). create and fields need
# `conversation_id`, the conversation's display id. create and update take the booking fields (`service`, `customer_name`,
# `scheduled_at` as an ISO 8601 time within TIMES, `notes`, and `details` as up to MAX_DETAILS names and text). Every text
# is refused when it holds a NUL byte. update with `status` cancelled cancels the booking with
# `cancel_reason` instead, and no other status is taken: review books it. update and review need `version`, the
# booking's version the user saw (see Booking#version). history lists the booking's changes (see Booking#audits).
class Api::V1::Accounts::BookingsController < Api::V1::Accounts::BaseController
  RESULTS_PER_PAGE = 25
  # The request limits (#412): a page from 1 to 10,000, times from 2000 to 2100, and up to 50 details whose names
  # and texts fit the booking's own text limits. Text with a NUL byte is refused, as PostgreSQL cannot store it.
  PAGES = 1..10_000
  TIMES = Time.utc(2000)...Time.utc(2101)
  MAX_DETAILS = 50
  MAX_DETAIL_NAME_LENGTH = 255
  MAX_DETAIL_TEXT_LENGTH = 5_000

  rescue_from CustomExceptions::Booking::SlotTaken, CustomExceptions::Booking::VersionConflict, with: :render_error_response

  before_action :check_authorization
  before_action :validate_filters, :validate_review, :validate_sort, :validate_query, :validate_page, only: :index
  before_action :fetch_booking, only: [:update, :review, :history]
  before_action :fetch_conversation, only: [:create, :fields]
  before_action :validate_version, only: [:update, :review]
  before_action :validate_fields, only: [:create, :update]

  def index
    bookings = policy_scope(Current.account.bookings).includes(:contact, :conversation, :ai_agent, :reviewed_by)
    bookings = bookings.where(status: @statuses) if @statuses.any?
    bookings = bookings.public_send(@review) if @review
    bookings = bookings.where(contact_id: params[:contact_id]) if params[:contact_id].present?
    bookings = bookings.where(scheduled_at: @from..) if @from
    bookings = bookings.where(scheduled_at: ...@to) if @to
    bookings = bookings.search(@query) if @query
    @bookings = bookings.sorted(@sort).page(params[:page]).per(RESULTS_PER_PAGE)
  end

  # A booking the staff recorded themselves is booked and checked by them already, so the customer gets no status message.
  def create
    @booking = Booking.transaction do
      @conversation.bookings.create!(account: Current.account, contact: @conversation.contact, ai_agent: @conversation.inbox.ai_agent,
                                     status: :confirmed, reviewed_version: 1, reviewed_at: Time.current, reviewed_by: Current.user,
                                     **@fields).tap { |booking| booking.record_creation!(Current.user) }
    end
    render :update, status: :created
  end

  # The fields the AI agent of the conversation's inbox asks for, which a booking recorded there also holds, and the
  # services it offers (see AiAgent::BookingFields). Staff may leave a required field empty, and fill in any value.
  def fields
    ai_agent = @conversation.inbox.ai_agent
    render json: { fields: Array(ai_agent&.booking_fields), services: Array(ai_agent&.booking_services) }
  end

  def update
    return edit_booking if params[:status].blank? && @fields.any?
    return render_could_not_create_error('Invalid status') unless params[:status] == 'cancelled'

    cancel_booking
  end

  def review
    return render_could_not_create_error('A cancelled booking cannot be checked') if @booking.cancelled?

    @booking.review!(@version, Current.user)
    render :update
  end

  # Oldest first.
  def history
    @audits = @booking.audits.includes(:user)
  end

  private

  def edit_booking
    return render_could_not_create_error('A cancelled booking cannot be changed') if @booking.cancelled?

    @booking.edit!(@fields, @version, Current.user)
  end

  def cancel_booking
    reason = params[:cancel_reason]
    return render_could_not_create_error('Invalid cancel reason') unless reason.is_a?(String) && reason.strip.present? && reason.exclude?("\u0000")

    @booking.cancel!(reason.strip, @version, Current.user)
  end

  def fetch_booking
    @booking = policy_scope(Current.account.bookings).find(params[:id])
  end

  # A request without a conversation is invalid (422); one the user cannot open, or that does not exist, is not found (404).
  def fetch_conversation
    return render_could_not_create_error('Missing conversation_id') if params[:conversation_id].blank?
    return render_could_not_create_error('Invalid conversation') unless [String, Integer].any? { |type| params[:conversation_id].is_a?(type) }

    @conversation = Conversations::PermissionFilterService.new(Current.account.conversations, Current.user, Current.account).perform
                                                          .find_by!(display_id: params[:conversation_id])
  end

  def validate_version
    @version = params[:version]
    render_could_not_create_error('Invalid version') unless @version.is_a?(Integer)
  end

  # The booking fields the request gives (see #valid_fields? and #normalized_fields).
  def validate_fields
    @fields = params.permit(:service, :customer_name, :scheduled_at, :notes).to_h.symbolize_keys
    @fields[:details] = params[:details].to_unsafe_h if params[:details].is_a?(ActionController::Parameters)
    return render_could_not_create_error('Invalid fields') unless valid_fields?

    @fields = normalized_fields
  rescue ArgumentError
    render_could_not_create_error('Invalid time')
  end

  # Every field is text without a NUL byte, and the details are up to MAX_DETAILS names with text, within their limits.
  def valid_fields?
    return false if params.key?(:details) && !@fields.key?(:details)

    texts = @fields.except(:details).values
    details = @fields.fetch(:details, {})
    texts.all?(String) && valid_details?(details) && (texts + details.to_a.flatten).none? { |text| text.include?("\u0000") }
  end

  def valid_details?(details)
    details.size <= MAX_DETAILS && details.all? do |name, text|
      name.present? && name.length <= MAX_DETAIL_NAME_LENGTH && text.is_a?(String) && text.length <= MAX_DETAIL_TEXT_LENGTH
    end
  end

  # Stripped, with blank notes as none and the time parsed.
  def normalized_fields
    fields = @fields.transform_values { |value| value.is_a?(Hash) ? value.transform_values(&:strip) : value.strip }
    fields[:notes] = fields[:notes].presence if fields.key?(:notes)
    fields[:scheduled_at] = parse_time(fields[:scheduled_at]) if fields[:scheduled_at].present?
    fields
  end

  # An ISO 8601 time within TIMES; ArgumentError otherwise.
  def parse_time(text)
    Time.iso8601(text).tap { |time| raise ArgumentError, "#{text} is outside the booking times" unless TIMES.cover?(time) }
  end

  def validate_review
    @review = params[:review].presence
    render_could_not_create_error('Invalid review') if @review && Booking::REVIEW_FILTERS.exclude?(@review)
  end

  def validate_sort
    @sort = params[:sort].presence
    render_could_not_create_error('Invalid sort') if @sort && Booking::SORTS.exclude?(@sort)
  end

  def validate_query
    @query = params[:q].presence
    render_could_not_create_error('Invalid search') if @query && (!@query.is_a?(String) || @query.include?("\u0000"))
  end

  # A page is a whole number within PAGES; none is the first.
  def validate_page
    page = params[:page]
    render_could_not_create_error('Invalid page') if page.present? && !(page.to_s.match?(/\A\d+\z/) && PAGES.cover?(page.to_i))
  end

  def validate_filters
    @statuses = Array(params[:status]).compact_blank
    return render_could_not_create_error('Invalid status') unless @statuses.all? { |status| Booking.statuses.key?(status) }

    @from, @to = params.values_at(:from, :to).map { |time| parse_time(time) if time.present? }
  rescue ArgumentError, TypeError
    render_could_not_create_error('Invalid time range')
  end
end
