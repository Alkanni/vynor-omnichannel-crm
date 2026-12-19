# Answers the latest customer message of a conversation the AI agent is handling (see ConversationSession#ai_active?).
# One job is scheduled per incoming message (see .schedule), and only the job for the newest message replies, so a
# burst of messages gets a single answer. Each answered message gets an AiAgent::ReplyTrace, and each reply the
# request log of its run (see AiAgents::RequestRecorder).
class AiAgents::ReplyJob < ApplicationJob
  # Seconds after the first message of a turn when the reply starts, even if the customer is still writing.
  MAX_WAIT = 15
  # How long generating a reply may take before a reply without a valid decision is no longer asked for again (see
  # AiAgents::ReplyGenerator), so a slow gateway does not keep the customer waiting for a second call.
  REPLY_DEADLINE_MS = 45_000

  queue_as :high

  # Runs the job once the agent's Message Await passes without a newer message, but no later than MAX_WAIT (or the
  # Message Await, when longer) after the first message of the turn. A turn starts with the first message after the
  # previous turn was taken up for a reply (see #reply).
  def self.schedule(message, ai_agent)
    max_wait = [MAX_WAIT, ai_agent.message_await].max
    key = turn_key(message.conversation_id)
    started_at = Redis::Alfred.get(key)&.to_f
    unless started_at
      started_at = Time.current.to_f
      Redis::Alfred.set(key, started_at, ex: max_wait)
    end
    set(wait_until: [ai_agent.message_await.seconds.from_now, Time.zone.at(started_at + max_wait)].min).perform_later(message)
  end

  def self.turn_key(conversation_id)
    format(Redis::RedisKeys::AI_AGENT_REPLY_TURN, conversation_id: conversation_id)
  end

  def perform(message)
    conversation = message.conversation
    ai_agent = conversation.inbox.ai_agent
    return unless ai_agent

    session = AiAgents::ConversationSession.new(conversation: conversation, ai_agent: ai_agent)
    reply(session, ai_agent, message) if answerable?(session, message)
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: conversation.account).capture_exception
    if session
      session.handoff!(:error)
      record_trace(ai_agent, message, :error, error_class: e.class.name)
    end
  end

  private

  def reply(session, ai_agent, message)
    # The customer's next message starts a new turn.
    Redis::Alfred.delete(self.class.turn_key(message.conversation_id))
    if session.reply_count >= ai_agent.message_limit
      session.handoff!(:message_limit)
      return record_trace(ai_agent, message, :message_limit)
    end

    history = session.history
    AiAgents::RequestRecorder.record(ai_agent: ai_agent, source: :reply, input: { messages: history }, conversation_id: message.conversation_id,
                                     message_id: message.id) do |log|
      # The reply is sent before a knowledge search it does not use ends, and the run ends after that search does.
      AiAgents::ReplyGenerator.new(ai_agent: ai_agent, messages: history, conversation: message.conversation,
                                   written_rows: session.sheet_rows, bookings: session.bookings,
                                   promotion_ids: session.promotion_ids, deadline_ms: REPLY_DEADLINE_MS).perform do |reply|
        # The customer may have written again while the reply was generated; that message's job answers both.
        deliver(session, ai_agent, message, reply, log) if answerable?(session, message)
      end
    end
  end

  def deliver(session, ai_agent, message, reply, log)
    sent = reply.handoff && ai_agent.silent_handoff ? [] : reply.messages
    sent.each { |content| session.reply!(content, to: message, promotion_id: reply.promotion_id) }
    session.apply!(**reply.actions, reason: reply.handoff_reason)
    trace = record_trace(ai_agent, message, reply.handoff ? :handoff : :replied, labels: reply.labels, **reply.trace.attributes)
    log.output = { messages: sent, **reply.actions, booking_summary_rejection: reply.booking_summary_rejection }
    log.reply_trace_id = trace.id
    AiAgents::WatchJob.perform_later(message.conversation, trace) if watch?(ai_agent, reply)
  end

  def record_trace(ai_agent, message, status, details = {})
    ai_agent.reply_traces.create!(account_id: ai_agent.account_id, conversation_id: message.conversation_id, message: message,
                                  model: ai_agent.model, scope_policy_version: ai_agent.scope_policy_version, status: status, **details)
  end

  # The Watcher only has something to check when the agent has transfer conditions, allowed labels, a sheet, or bookings. A scope reply is
  # left alone, so a refused message reaches the actions no more than it reaches the reply model.
  def watch?(ai_agent, reply)
    ai_agent.watcher_enabled && !reply.handoff && !reply.scope_reply? && AiAgents::ActionSchema.new(ai_agent: ai_agent).any?
  end

  # A message gets one reply, also when Sidekiq runs its job again: a job still running when Sidekiq stops is put back in
  # the queue (see :timeout: in config/sidekiq.yml).
  def answerable?(session, message)
    message.conversation.reload
    session.ai_active? && message.conversation.messages.incoming.maximum(:id) == message.id && !session.replied_to?(message)
  end
end
