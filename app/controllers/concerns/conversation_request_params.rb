# The request parameters Api::V1::Accounts::ConversationsController refuses before acting (#413): a `page` outside
# PageParam::PAGES for its lists, and for a status change a status that is not one of Conversation.statuses or a
# snoozed_until that is not Unix seconds before SNOOZE_LIMIT, so the database can store it.
module ConversationRequestParams
  extend ActiveSupport::Concern
  include PageParam

  PAGINATED_ACTIONS = %w[index search filter attachments].freeze
  SNOOZE_LIMIT = Time.utc(2101)

  included do
    before_action :validate_request_params
  end

  private

  def validate_request_params
    return validate_page if PAGINATED_ACTIONS.include?(action_name)

    validate_status if action_name == 'toggle_status'
  end

  def validate_status
    status = params[:status]
    return render_could_not_create_error(I18n.t('errors.conversations.status.invalid')) if status.present? && !Conversation.statuses.key?(status)

    snoozed_until = params[:snoozed_until]
    return if snoozed_until.nil? || (snoozed_until.to_s.match?(/\A\d+\z/) && snoozed_until.to_i < SNOOZE_LIMIT.to_i)

    render_could_not_create_error(I18n.t('errors.conversations.snoozed_until.invalid'))
  end
end
