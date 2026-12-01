# Turns the AI agent on or off for one of its inboxes (see AiAgentInbox), and answers with the inbox payload so the
# dashboard's inbox store stays the one place that knows the status (#219). Turning it on may take the inbox's open
# conversations over, which the dialog asks about with their counts (#220).
class Api::V1::Accounts::AiAgents::InboxesController < Api::V1::Accounts::AiAgents::BaseController
  before_action :fetch_connection

  def update
    status = params[:status]
    return render_could_not_create_error(I18n.t('ai_agents.inboxes.errors.invalid_status')) unless AiAgentInbox.statuses.key?(status)

    takeover = params.fetch(:takeover, 'none')
    return render_could_not_create_error(I18n.t('ai_agents.inboxes.errors.invalid_takeover')) unless AiAgentInbox::TAKEOVER_SCOPES.include?(takeover)

    @connection.switch!(status, user: Current.user, takeover: takeover)
    @inbox = @connection.inbox
  end

  # The inbox's open conversations without an assignee and those people handle.
  def open_conversations
    conversations = @connection.inbox.conversations.open
    render json: { unassigned: conversations.where(assignee_id: nil).count, assigned: conversations.where.not(assignee_id: nil).count }
  end

  private

  def fetch_connection
    @connection = @ai_agent.ai_agent_inboxes.find_by!(inbox_id: params[:id])
  end
end
