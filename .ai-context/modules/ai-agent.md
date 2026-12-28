# VYNOR AI Agent

Source baseline: `892b4e08081e78e8a20d743f998c13a0183fca96`. Navigation reviewed on 14 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

The fork AiAgent is independent of removed Enterprise Captain. The current map covers scope checks, retrieval, validation, actions, handoff, takeover/restore, product/promotion knowledge, bookings, request logs and provider boundaries. Follow the code traceability table and generated source-ai catalog for methods.

Strict reply validation shares one deadline-bound retry across invalid decisions, missing sources, and unsupported numbers (#325). The request log can mask the structured retry arguments and records unsupported numbers from both numeric checks. A failed request to repair missing sources or unsupported numbers keeps the first validation block and the configured knowledge-gap fallback. Facts from the business scope count like the conversation, and every knowledge-gap fallback hands off with the reason `knowledge_gap` (#334). [AI reply flow](../../docs/architecture/flows.md#4-ai-reply-refusal-and-handoff).

After #254/#255, Behavior has no application character cap; other fields retain their validations. See the atlas domain guide for the model exemption and General page changes. This does not remove provider context limits.

The [catalog lifecycle and spreadsheet map](../../docs/architecture/flows.md#catalog-spreadsheet-exchange) covers conversion, variant moves, import preview/history and Smart Export. The [catalog rollout guide](../../docs/ai-agent-product-catalog-rollout.md) records the schema changes and release evaluation.

When the latest customer message names a product category, retrieval adds the list of that category's active products, rendered at reply time, in one Context Limit place (#322). Naming one part of a name split at `&`, `/`, a comma, `+`, "dan", or "and" names the category, so "oli" names "Oli & Pelumas" (#448). See [knowledge retrieval](../../docs/architecture/flows.md#5-knowledge-processing-and-retrieval).

The AI can use a promotion with no product links or at least one effectively active linked product. Archiving every linked product excludes the promotion from retrieval and proactive offers before the index is refreshed. Restoring a linked product makes the promotion eligible again. See [promotion knowledge](../../docs/architecture/flows.md#product-lifecycle-and-promotion-knowledge).

- [Current guide](../../docs/architecture/flows.md)
- [Atlas entry point](../../docs/architecture/README.md)
- [All source and table coverage](../../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
