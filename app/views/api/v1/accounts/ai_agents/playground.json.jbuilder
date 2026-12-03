json.messages @reply.messages
json.handoff @reply.handoff
json.labels @reply.labels
json.sheet_row @reply.sheet_row
# What a live reply would request as a booking, or why one it asked for cannot be a booking, with the required fields
# it left empty (see AiAgents::ActionSchema#parse); the playground records none.
json.booking @reply.booking
json.booking_rejection @reply.booking_rejection
json.booking_missing_fields @reply.booking_missing_fields
# What a live reply would change or cancel among the bookings the request gave (see AiAgents::HeldBookings); the
# playground changes none.
json.booking_change @reply.booking_change
json.booking_cancellation @reply.booking_cancellation
# The summary bubble the reply ends with (the last of messages), or why the booking it asked to show cannot be one (see
# AiAgents::ReplyGenerator#booking_summary).
json.booking_summary @reply.booking_summary
json.booking_summary_rejection @reply.booking_summary_rejection
json.model @ai_agent.model
json.scope @reply.trace.scope&.to_h&.slice(:decision, :web_query, :web_search_status, :latency_ms, :input_tokens, :output_tokens)
# retry_skipped: the reply model was not asked again for a reply without a valid decision, for lack of time.
json.validation @reply.trace.validation&.to_h&.merge(retry_skipped: @reply.trace.retry_skipped?)
# Only for a turn that was searched; the scope block says why another turn was not. Ranks are those of the prompt.
if @reply.trace.web_search
  json.web do
    json.query @reply.trace.scope.web_query
    json.partial! 'api/v1/models/ai_agent_web_search', formats: [:json], web_search: @reply.trace.web_search
  end
else
  json.web nil
end
# The one promotion of the prompt and whether it was offered or in the knowledge (see AiAgents::PromotionPrompt). The
# playground has no conversation session, so no promotion counts as mentioned before.
promotion = @reply.trace.retrieval&.promotion_hit
if promotion
  json.promotion do
    json.id promotion.chunk.chunkable_id
    json.title promotion.chunk.chunkable.title
    json.rank promotion.rank
    json.placement promotion.rank == @reply.trace.retrieval.offer_rank ? 'offer' : 'knowledge'
  end
else
  json.promotion nil
end
if @reply.trace.retrieval
  json.retrieval do
    json.partial! 'api/v1/models/ai_agent_retrieval', formats: [:json], retrieval: @reply.trace.retrieval
  end
else
  json.retrieval nil
end
json.tokens do
  json.input @reply.trace.input_tokens
  json.output @reply.trace.output_tokens
  json.cached_input @reply.trace.cached_input_tokens
end
json.latency_ms @reply.trace.latency_ms
