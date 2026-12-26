class Api::V1::Widget::MessagesController < Api::V1::Widget::BaseController
  # The widget sends the id of its temporary message as echo_id, so a retry repeats the echo_id of its first attempt.
  ECHO_ID_FORMAT = /\A[A-Za-z0-9_-]{1,64}\z/

  before_action :validate_echo_id, :validate_content, only: [:create]
  before_action :prevent_reply_to_resolved_conversation, only: [:create]
  before_action :set_conversation, only: [:create]
  before_action :set_message, only: [:update]

  def index
    @messages = conversation.nil? ? [] : message_finder.perform
  end

  def create
    return save_message(message_params) if echo_id.nil?

    # A retry can arrive after its first attempt was saved but the response was lost. The row lock makes a concurrent
    # attempt wait for that save, so each echo_id is stored once per conversation and its side effects run once.
    # It is taken by id because with_lock refuses a conversation created by this request (display_id is still dirty).
    source_id = "widget:#{echo_id}"
    Conversation.transaction do
      Conversation.lock.find(conversation.id)
      @message = conversation.messages.find_by(source_id: source_id)
      save_message(message_params.merge(source_id: source_id)) if @message.nil?
    end
  end

  def update
    if @message.content_type == 'input_email'
      @message.update!(submitted_email: contact_email)
      ContactIdentifyAction.new(
        contact: @contact,
        params: { email: contact_email, name: contact_name },
        retain_original_contact_name: true
      ).perform
    else
      @message.update!(message_update_params[:message])
    end
  end

  private

  def echo_id
    permitted_params.dig(:message, :echo_id)
  end

  def validate_echo_id
    return if echo_id.nil? || (echo_id.is_a?(String) && ECHO_ID_FORMAT.match?(echo_id))

    render_could_not_create_error(I18n.t('errors.messages.echo_id.invalid'))
  end

  # The content, when given, is text without a NUL byte, and a message without an attachment needs it (#413). It runs
  # before set_conversation, so a refused message opens no conversation.
  def validate_content
    content = params.dig(:message, :content)
    text = content.nil? || (content.is_a?(String) && content.exclude?("\u0000"))
    return render_could_not_create_error(I18n.t('errors.messages.content.invalid')) unless text
    return if content.to_s.strip.present? || params.dig(:message, :attachments).present?

    render_could_not_create_error(I18n.t('errors.messages.content.blank'))
  end

  def save_message(attributes)
    @message = conversation.messages.new(attributes)
    build_attachment
    @message.save!
  end

  def build_attachment
    return if params[:message][:attachments].blank?

    params[:message][:attachments].each do |uploaded_attachment|
      attachment = @message.attachments.new(
        account_id: @message.account_id,
        file: uploaded_attachment
      )

      attachment.file_type = helpers.file_type(uploaded_attachment&.content_type) if uploaded_attachment.is_a?(ActionDispatch::Http::UploadedFile)
    end
  end

  # Hiding the reply box does not stop requests reaching this endpoint, so the setting is
  # enforced here.
  def prevent_reply_to_resolved_conversation
    return unless conversation&.resolved?
    return if inbox.allow_messages_after_resolved

    render json: { error: I18n.t('errors.conversations.resolved') }, status: :forbidden
  end

  def set_conversation
    return if conversation.present?

    @conversation = create_conversation
    apply_labels if permitted_params[:labels].present?
  end

  def apply_labels
    valid_labels = inbox.account.labels.where(title: permitted_params[:labels]).pluck(:title)
    @conversation.update_labels(valid_labels) if valid_labels.present?
  end

  def message_finder_params
    {
      filter_internal_messages: true,
      before: permitted_params[:before],
      after: permitted_params[:after]
    }
  end

  def message_finder
    @message_finder ||= MessageFinder.new(conversation, message_finder_params)
  end

  def message_update_params
    params.permit(message: [{ submitted_values: [:name, :title, :value, { csat_survey_response: [:feedback_message, :rating] }] }])
  end

  def permitted_params
    # timestamp parameter is used in create conversation method
    # custom_attributes and labels are applied when a new conversation is created alongside the first message
    params.permit(
      :id, :before, :after, :website_token,
      contact: [:name, :email],
      message: [:content, :referer_url, :timestamp, :echo_id, :reply_to],
      custom_attributes: {},
      labels: []
    )
  end

  def set_message
    # `conversation.messages.find` would be simpler, but `conversation` is `conversations.last`,
    # which means a visitor with more than one open thread could not edit a message in any
    # but their most recent one. Scoping across all of the visitor's conversations keeps the
    # happy path correct for that future multi-conversation widget flow.
    @message = Message.where(conversation_id: conversations.select(:id)).find(permitted_params[:id])
  end
end
