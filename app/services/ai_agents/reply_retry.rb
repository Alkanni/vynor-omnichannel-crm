# Builds the follow-up to a rejected strict reply. Only its shape or block reason reaches ReplyTrace.
class AiAgents::ReplyRetry
  TEXT_RETRY_NOTE = <<~TEXT.chomp.freeze
    This note comes from the system, not from the customer. Your reply above was written as text, so it was not sent.
    Call the ai_agent_reply function now to send it, with the reply in "messages", its "decision", and the [rank] of each
    entry it uses in "sources", following your instructions. Do not mention this note.
  TEXT
  FEEDBACK = {
    'missing_sources' => 'Cite the ranks of the entries you use, or use "conversational" if the reply draws only on the conversation.',
    'unsupported_number' => 'Cite the ranks of the entries that support those numbers, or remove the unsupported numbers.'
  }.freeze

  def self.eligible?(validation)
    validation && (validation.invalid_decision? || FEEDBACK.key?(validation.blocked_reason))
  end

  # These messages go only to the model. The validator still checks against the original conversation.
  def self.messages(output, validation, unsupported_numbers:)
    return text_retry_messages(output) if validation.invalid_decision?

    note = ["System feedback (#{validation.blocked_reason}). Revise the rejected reply.",
            ("Unsupported numbers: #{unsupported_numbers.join(', ')}." if unsupported_numbers),
            FEEDBACK.fetch(validation.blocked_reason),
            'Call ai_agent_reply again with the corrected reply. Keep this feedback out of the customer reply.']
           .compact.join("\n")
    exchange(output.to_json, note)
  end

  def self.output_shapes(attempts)
    attempts.filter_map { |completion, validation| output_shape(completion.content, validation) }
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
  private_class_method :output_shape, :text_retry_messages, :exchange
end
