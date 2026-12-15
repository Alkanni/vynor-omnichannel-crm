// A case's `conversation` has one message per line; lines starting with "AI:" are earlier agent replies.
const ASSISTANT_PREFIX = 'AI:';

export function toMessages(conversation) {
  return conversation
    .split('\n')
    .map(line => line.trim())
    .filter(Boolean)
    .map(line =>
      line.startsWith(ASSISTANT_PREFIX)
        ? {
            role: 'assistant',
            content: line.slice(ASSISTANT_PREFIX.length).trim(),
          }
        : { role: 'user', content: line }
    );
}

// What the Retrieval Test takes: the last customer message as the question, the only one a reply searches (#300), and
// the messages before it as history.
export function toRetrievalTest(conversation) {
  const messages = toMessages(conversation);
  return {
    history: messages.slice(0, -1),
    query: messages.at(-1).content,
  };
}
