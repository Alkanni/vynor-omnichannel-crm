# Keeping the atlas current

The owner requested that system mapping follow every new update. This is implemented as a **change-triggered review contract**, not a scheduled task and not automatic authorship of architectural claims.

## What is automatic

`python3 scripts/architecture/atlas.py generate` regenerates schema dictionaries, physical ERD sources, source/declaration inventories, associations and static route DSL. It is deterministic for the same source. Unknown tables and unsupported schema declarations fail loudly so coverage cannot silently shrink. It does not modify review receipts.

`python3 scripts/architecture/atlas.py check` compares source fingerprints with the last reviewed snapshots and compares generated outputs with current source. It validates local documentation paths, full-SHA review provenance, diagram source/render hashes and the `.ai-context` index. Changes, additions, deletions and renames in monitored source invalidate affected groups. The GitHub **Architecture documentation** workflow runs this check for PRs and pushes to main, then parses/renders every Mermaid source on an ephemeral runner. It does not publish/deploy or mutate the branch.

Covered inputs: application code/assets (including locale files), lib, config, db/migrations/schema, docker/deployment/deploy, extension trees if introduced, workflows, Gemfile/lock, package/lock, Ruby/Node version files, environment examples, Procfiles, Vite/Tailwind/PostCSS/service-worker configuration and root build/deployment descriptors. Production values, external provider changes and source outside these declared roots are not detected. Tests/specs/storybook are excluded from behavior fingerprints. This deliberately conservative grouping can require a frontend review even for a locale-only edit; the note can explain why diagrams remain unchanged.

## Contributor procedure for every relevant PR

1. Start with the issue's approved scope and the current atlas. Run `python3 scripts/architecture/atlas.py check` after making source changes to see affected review groups.
2. Trace the changed source, callers, UI/API contracts, data and job/event effects. Update relevant prose, diagram `.mmd`, glossary and ADR if behavior/architecture changed. If there is no semantic map change, state the concrete reason in the review note.
3. Run `python3 scripts/architecture/atlas.py generate`. Inspect the generated diff; classify any new tables in `TABLE_GROUPS`/`table_group` in the generator. Do not edit generated outputs by hand.
4. Render all diagrams and visually inspect changed diagrams. Install the renderer outside application dependencies:

   ```sh
   npm install --prefix /tmp/vynor-atlas-render --no-audit --no-fund @mermaid-js/mermaid-cli@11.12.0
   MERMAID_CLI=/tmp/vynor-atlas-render/node_modules/.bin/mmdc node scripts/architecture/render.mjs
   ```

   Puppeteer supplies a browser; an existing compatible Chromium can instead be configured with `PUPPETEER_CONFIG=/absolute/path/config.json`. On sandboxed Linux/CI that file may need `{"args":["--no-sandbox"]}`. Do not add renderer packages to the application's package.json. An optional first argument to `render.mjs` selects an output directory for validation-only renders.

5. **After the source review**, record only the reviewed groups:

   ```sh
   python3 scripts/architecture/atlas.py review --group bookings --note 'Reviewed Booking#review! and controller version handling; updated sequence-booking and flows state table.'
   python3 scripts/architecture/atlas.py check
   git diff --check
   ```

   Available groups: identity, messaging, ai, bookings, catalog, frontend, data, runtime. `--group all` is for a genuinely repository-wide review. The receipt records the current full git SHA as review provenance and a content fingerprint of the exact working snapshot; the fingerprint, not branch name/SHA equality, is checked. This works across normal commits and squash merges. Note explicitly if reviewed source includes uncommitted changes.
6. Commit source, authored documentation, generated files, rendered assets and review receipt in the same PR. Update `.ai-context/index.yaml` provenance when editing its navigation documents. Complete the PR documentation checklist and ask the owner to review the meaning, not merely the green check.

   The application's source baseline and the navigation's `last_analyzed_commit` serve different purposes. Since navigation entries reference the atlas itself, record a commit that already contains the reviewed atlas and manifest. Commit those changes first, then record that SHA in the reviewed index entries in a subsequent commit in the same PR. Using the earlier application baseline would immediately mark newly created atlas references stale. After a squash merge, the source fingerprints remain the freshness authority; the review SHA remains historical provenance and may need fetching separately if it is not in local history.
7. After merge, run the same check on main, re-check changed acceptance criteria, record CI/evidence in the issue and follow the project's close workflow (AGENTS.md §6).

## Guarantees and limits

The gate fails when monitored source changes without a review receipt or when generated assets are stale. It **cannot prove prose is correct**, discover a provider API change without source changes, or prevent someone deliberately replacing fingerprints without reviewing. Review notes are auditable attestations, not evidence of human approval. CI never runs `review` to “fix” drift. `generate` never certifies narrative freshness.

For missing production evidence, keep UNKNOWN rather than manufacturing an answer. For a bug found while mapping, create/triage a separate issue; do not silently change runtime code under a documentation task. Diagram links and source paths are checked; Markdown heading anchors and external URL availability are not exhaustively validated by the checker.

The workflow is a PR check, but **making it a required merge check is a repository ruleset/branch-protection setting**. This PR does not change those settings. The owner can require the `architecture` job if enforcing the gate at merge time is desired; bypasses/direct pushes can still cause drift, which the main push check reports rather than repairs automatically.

## Iterative analysis and review (Agile-compatible)

| Iteration | Deliverable | Exit evidence |
|---|---|---|
| 1 — Inventory and baseline | Coverage, glossary, actors, context/container views | Source SHA, schema counts and scope agreed |
| 2 — Domain and data | Component/class views, table dictionary, ORM/physical boundaries | Named sources and every table classified |
| 3 — Behavior | Sequences and actor flowcharts for priority journeys | Inputs, success/failure paths and side effects traced |
| 4 — Validation and handover | Render inspection, drift gate, walkthrough, ADR index | Actual check results and unresolved runtime/business questions |
| Each subsequent change | Delta to affected maps and review receipts | Fresh gate plus substantive owner review |

This proposes a documentation review cadence within the existing Kanban workflow. It does not assert that the team has adopted Scrum roles, sprint durations or ceremonies. Owner feedback changes scope through the issue workflow, and architecture decisions use the ADR template.
