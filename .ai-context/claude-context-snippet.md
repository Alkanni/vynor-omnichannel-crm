# Agent orientation

Source baseline: `892b4e08081e78e8a20d743f998c13a0183fca96`. Navigation reviewed on 14 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

Start at .ai-context/README.md and docs/architecture/README.md. Read only relevant domains, verify source, preserve issue/Ready/worktree workflow, and update maps with source changes that alter behavior; review receipts are recorded in batch review PRs. Never auto-attest a review just to clear CI.

- [Current guide](../docs/architecture/maintenance.md)
- [Atlas entry point](../docs/architecture/README.md)
- [All source and table coverage](../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness; receipts are recorded per batch, so the groups it lists as pending may lag source. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
