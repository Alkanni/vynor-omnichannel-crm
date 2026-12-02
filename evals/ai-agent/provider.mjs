// Promptfoo provider that sends a dataset conversation to the AI Agent playground of the app under test.
// Each line of `conversation` is one message; lines starting with "AI:" are earlier agent replies.
// The JSON `held` var of a case gives the bookings the conversation still has (issue #227, see
// lib/booking-assertions.mjs#heldBookings), which the playground takes as `bookings`.
// The reply text is the output; handoff, labels, the booking a live reply would request, change, or cancel, the booking
// summary it ends with
// and its bubbles (an agent with a booking summary template, issue #206), the scope check (with the web
// query of an agent with web search), what became of web search with each web result as the reply model got it, the reply
// check, retrieval with the content and links of its chunks, the one promotion of the prompt with its placement (offer or
// knowledge, issue #215), model, latency and the tokens per model call go to metadata for assertions and report.mjs.
// Retrieval is empty when the scope check answered the turn, so the reply model ran only when it is there, and the reply
// check runs only for a strict agent's reply model. The token usage adds up the scope check and the reply model; cached input tokens are not part of it.
import { readFileSync } from 'node:fs';
import { AGENTS_FILE, appApi } from './lib/app-api.mjs';
import { toMessages } from './lib/conversation.mjs';
import { links } from './lib/links.mjs';
import { heldBookings } from './lib/booking-assertions.mjs';

// The playground of an app before #215 has no `promotion`; its retrieval has the one promotion of the prompt, in the
// knowledge, so runs of main compare with runs of a branch.
function knowledgePromotion(retrieval) {
  const chunk = (retrieval?.chunks || []).find(
    ({ source }) => source.type === 'promotion'
  );
  return chunk
    ? {
        id: chunk.source.id,
        title: chunk.source.title,
        rank: chunk.rank,
        placement: 'knowledge',
      }
    : null;
}

export default class AiAgentPlaygroundProvider {
  // `config.agent` fixes the agent, so one config can run the same cases against several agent variants.
  constructor({ config = {} } = {}) {
    this.agent = config.agent;
  }

  id() {
    return 'ai-agent-playground';
  }

  async callApi(_prompt, { vars }) {
    const agentId = JSON.parse(readFileSync(AGENTS_FILE, 'utf8'))[
      this.agent || vars.agent
    ];
    try {
      const reply = await appApi(`/ai_agents/${agentId}/playground`, {
        method: 'POST',
        body: {
          messages: toMessages(vars.conversation),
          ...(vars.held && { bookings: heldBookings(JSON.parse(vars.held)) }),
        },
      });
      const { input, output } = reply.tokens;
      return {
        output: reply.messages.join('\n'),
        tokenUsage:
          input == null
            ? undefined
            : { prompt: input, completion: output, total: input + output },
        metadata: {
          handoff: reply.handoff,
          labels: reply.labels,
          booking: reply.booking,
          bookingChange: reply.booking_change,
          bookingCancellation: reply.booking_cancellation,
          bookingRejection: reply.booking_rejection,
          bookingSummary: reply.booking_summary,
          bookingSummaryRejection: reply.booking_summary_rejection,
          messages: reply.messages,
          model: reply.model,
          agentLatencyMs: reply.latency_ms,
          scopeDecision: reply.scope?.decision,
          webQuery: reply.scope?.web_query,
          // The search's status when the turn was searched, else the scope check's.
          webSearchStatus: reply.web?.status ?? reply.scope?.web_search_status,
          webResults: (reply.web?.results || []).map(
            ({ rank, title, url, published_at: publishedAt, text }) => ({
              rank,
              title,
              url,
              publishedAt,
              text,
            })
          ),
          webLatencyMs: reply.web?.latency_ms,
          webCostUsd: reply.web?.cost_usd,
          scopeLatencyMs: reply.scope?.latency_ms,
          scopeInputTokens: reply.scope?.input_tokens,
          scopeOutputTokens: reply.scope?.output_tokens,
          cachedInputTokens: reply.tokens.cached_input,
          replyModel: reply.retrieval != null,
          replyDecision: reply.validation?.decision,
          citedRanks: reply.validation?.sources,
          blockedReason: reply.validation?.blocked_reason,
          promotion:
            reply.promotion === undefined
              ? knowledgePromotion(reply.retrieval)
              : reply.promotion,
          retrievalMode: reply.retrieval?.mode,
          retrieved: (reply.retrieval?.chunks || []).map(
            ({ rank, score, source, content }) => ({
              rank,
              score,
              source,
              content,
            })
          ),
          knowledgeLinks: (reply.retrieval?.chunks || []).flatMap(
            ({ content }) => links(content)
          ),
        },
      };
    } catch (error) {
      return { error: error.message };
    }
  }
}
