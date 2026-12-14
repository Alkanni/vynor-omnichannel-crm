# Verification and owner walkthrough

Baseline: `892b4e08081e78e8a20d743f998c13a0183fca96`. This page records documentation verification; application runtime/UAT was not executed for this documentation-only task. PR CI results are linked in the PR/issue, because workflow runs occur after the documentation commit.

## Acceptance evidence map

| Criterion | Artifact / evidence |
|---|---|
| AC1 baseline and confidence | README, manifest full SHAs/content fingerprints, risks |
| AC2 all areas/tables | Domains capability matrix and generated coverage/source inventories |
| AC3 editable and rendered views | 40 Mermaid sources with SVG renders: C4, UML-semantics use case, class/sequence, ERD and flowchart |
| AC4 traceability | Code map and eight main flow sections with source links and failure outcomes |
| AC5 persistence | All 112 tables in per-domain dictionaries; 12 physical FKs separate from ORM catalog |
| AC6 VYNOR changes and legacy | AI/bookings/catalog/promotion/campaign flows, domain availability, historical Enterprise navigation |
| AC7 methodology | Candidate DDD context map, glossary, ADR index/template, iterative maintenance contract |
| AC8 consistency | Atlas check, deterministic generation, diagram render/inspection, local link/provenance validation, diff check |
| AC9 walkthrough | Two source-grounded scenarios below; actual owner walkthrough and runtime UAT remain pending owner review |
| AC10 ongoing freshness | Workflow, source fingerprints, explicit review receipts, generator, contributor instructions and PR checklist |

## Documentation checks

During PR preparation, main advanced through #255. Before refreshing receipts, the checker rejected AI/frontend source drift and the stale AI inventory. The four-file upstream delta was reviewed: Behavior validation/UI limits and their existing specs changed; relationships, reply sequencing and schema did not. The atlas baseline/navigation and Behavior traceability were updated, then the inventory and affected review receipts were refreshed. No new runtime change was authored in this documentation PR.

The 14 December refresh incorporates the catalog lifecycle, import/export, schema, deployment/preset and CI changes through #285. The checker rejected six changed source groups before refresh. The updated atlas traces the spreadsheet and deployment flows and includes the product import table in the physical and ORM views. The checkout evidence still leaves live deployment and business acceptance open.

Results of actual local checks are recorded in the PR Verification section and issue evidence comment. The following are reproducible commands, not an assertion that a future checkout passes:

```sh
python3 scripts/architecture/atlas.py generate
python3 scripts/architecture/atlas.py check
node --check scripts/architecture/render.mjs
git diff --check
```

The implementation verification additionally exercises source addition/change/deletion, generated-output drift, stale diagram sources and broken links with temporary mutations that are restored immediately. Rendering parses every Mermaid file and generated SVGs are visually inspected. Python/YAML/JSON syntax is checked. The generator uses only Python's standard library; renderer dependencies are isolated from the app.

RSpec, Vitest, Rails boot, provider calls, deployment, database migrations and performance tests are not local documentation checks and were not run locally here. Existing repository CI remains in effect and is reported separately; failures must be attributed from actual logs, never presumed pre-existing.

## Walkthrough A: customer message → AI or human → booking

1. Select an account/inbox and a customer. Explain Contact versus ContactInbox, and why account scoping comes before business access.
2. Follow the inbound sequence into persisted Message and the event bus. Identify when a job begins and when a transaction has committed.
3. For connected active AI, trace latest-message eligibility, strict scope, knowledge retrieval, reply validation, delivery and diagnostics. For a refused turn or handoff, point to the different outcomes.
4. Follow a structured booking request into ConversationSession and Booking. Explain why a new AI request can have nil status, and why confirmed status and reviewed_version describe different things.
5. Follow staff review/edit/cancel with expected version, authorization and slot rules. Explain error paths and notification conditions.
6. Owner questions: do these terms and outcomes match actual business operations? Which configured templates/feature flags need a separate runtime walkthrough? Record any mismatch as issue feedback; do not mark a live scenario passed without execution.

## Walkthrough B: catalog/promotion change → context → answer

1. Create a hypothetical simple or variable product in the explanation only; identify which record owns variant price/stock and which master options it references.
2. Trace an admin mutation or archive/restore through policy, parent lock, sibling validation and audit history.
3. Explain training scheduling and chunk generation. An archived parent can make a variant effectively inactive without rewriting that variant's own archived_at.
4. Trace an eligible promotion's dates/session limits and active product links into retrieval context.
5. Explain current-facts refresh of a matched product and its limit: new product discoverability still depends on indexing/search.
6. Follow source ranks into strict reply validation and diagnostics. Ask owner to confirm the expected product/offer behavior during review; no live AI answer is claimed by this walkthrough.

## Review completion

Agent self-review is not owner approval. Owner reviews the PR and the walkthroughs, squash-merges, then post-merge source/CI verification is recorded on issue #253. The issue remains open until the owner's close instruction or owner action.
