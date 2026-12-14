# Architecture decisions

A source map states what exists. An ADR records a decision and its context, alternatives and consequences. They are different evidence types.

| Record | Evidence and current interpretation | Status handling |
|---|---|---|
| [AI web search decisions](../../ai-agent-web-search-decisions.md) | Existing record includes explicit owner choices and later provider extensions | Its original proposed header and later updates must be interpreted with linked issue/merge history; this atlas does not silently relabel it accepted |
| [Rails upgrade assessment](../../rails_upgrade_assessment.md) and [8.1 upgrade notes](../../rails_upgrades/8_1.md) | Existing assessment/verification documents; Gemfile now pins 8.1.4.1 | Upgrade evidence, not a retroactively invented ADR |
| Enterprise removal (#16) | No tracked enterprise implementation at baseline; GitHub issue/merge history records removal | Historical change; retained hooks/tables are not evidence that it is active |
| [Catalog rollout and evaluation](../../ai-agent-product-catalog-rollout.md) | Catalog migration order, rollback limits and release evaluation (#242) | Implemented migration and release verification guidance |
| [VYNOR image distribution](../../../deploy/vynor/README.md) | Compose kit pulls a VYNOR image from GHCR (#252) | Implemented distribution path. Live VPS state remains UNKNOWN |
| Monolith, shared database, event callbacks | Observed application structure | Descriptive architecture fact; original selection rationale UNKNOWN |
| Source-linked atlas and review receipts (#253) | Owner explicitly requested mapping to stay current | This PR proposes the implementation; acceptance follows owner review/merge |

Use [the ADR template](template.md) for the next decision. Do not turn inferred rationale into an accepted historical decision. When a decision is superseded, link both records and update the affected diagrams, source mappings and review receipt. Never overwrite the historical context to make it look like the new decision was always in force.
