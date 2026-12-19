# Runs the follow-up to a rejected strict reply and records the outcome without its content in ReplyTrace.
class AiAgents::ReplyRetry
  TEXT_RETRY_NOTE = <<~TEXT.chomp.freeze
    This note comes from the system, not from the customer. Your reply above was written as text, so it was not sent.
    Call the ai_agent_reply function now to send it, with the reply in "messages", its "decision", and the [rank] of each
    entry it uses in "sources", following your instructions. Do not mention this note.
  TEXT
  FEEDBACK = {
    'missing_sources' => 'Cite the ranks of the entries you use, or use "conversational" if the reply draws only on the conversation ' \
                         'or <business_scope>.',
    'unsupported_number' => 'Cite the ranks of the entries that support those numbers, or remove the unsupported numbers.'
  }.freeze

  def self.eligible?(validation)
    validation && (validation.invalid_decision? || FEEDBACK.key?(validation.blocked_reason))
  end

  # A failed repair can still use the original blocked reply's fallback.
  def self.perform(output, validation, unsupported_numbers)
    yield messages(output, validation, unsupported_numbers)
  rescue AiAgents::LlmError
    raise if validation.invalid_decision?

    nil
  end

  # The provider sees this exchange after the conversation. The validator still checks the original conversation.
  def self.messages(output, validation, unsupported_numbers)
    return text_retry_messages(output) if validation.invalid_decision?

    note = ["System feedback (#{validation.blocked_reason}). Revise the rejected reply.",
            ("Unsupported numbers: #{unsupported_numbers.join(', ')}." if unsupported_numbers),
            FEEDBACK.fetch(validation.blocked_reason),
            'Call ai_agent_reply again with the corrected reply. Keep this feedback out of the customer reply.']
           .compact.join("\n")
    exchange(output, note)
  end

  def self.output_shapes(attempts)
    attempts.filter_map do |completion, validation|
      completion ? output_shape(completion.content, validation) : 'retry_request_failed'
    end
  end

  def self.output_shape(output, validation)
    return unless eligible?(validation)
    return validation.blocked_reason unless validation.invalid_decision?
    return 'text' unless output.is_a?(Hash)

    output['decision'].nil? ? 'missing_decision' : 'unknown_decision'
  end

  # A function call without a valid decision already used the right format, so it gets the same request as before.
  def self.text_retry_messages(output)
    return [] unless output.is_a?(String) && output.present?

    exchange(output, TEXT_RETRY_NOTE)
  end

  def self.exchange(output, note)
    [{ role: :assistant, content: output }, { role: :user, content: note }]
  end
  private_class_method :messages, :output_shape, :text_retry_messages, :exchange
end
