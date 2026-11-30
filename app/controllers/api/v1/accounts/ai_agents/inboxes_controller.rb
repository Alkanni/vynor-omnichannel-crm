# Turns the AI agent on or off for one of its inboxes (see AiAgentInbox), and answers with the inbox payload so the
# dashboard's inbox store stays the one place that knows the status (#219).
class Api::V1::Accounts::AiAgents::InboxesController < Api::V1::Accounts::AiAgents::BaseController
  def update
    status = params[:status]
    return render_could_not_create_error(I18n.t('ai_agents.inboxes.errors.invalid_status')) unless AiAgentInbox.statuses.key?(status)

    connection = @ai_agent.ai_agent_inboxes.find_by!(inbox_id: params[:id])
    connection.update!(status: status)
    @inbox = connection.inbox
  end
end
