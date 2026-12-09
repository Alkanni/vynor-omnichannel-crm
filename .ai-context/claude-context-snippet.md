# Agent orientation

Source baseline: `738194673ed506c86d77695760f0a851857b3502`. Navigation reviewed on 8 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

Start at .ai-context/README.md and docs/architecture/README.md. Read only relevant domains, verify source, preserve issue/Ready/worktree workflow, and update maps plus review receipts with source changes. Never auto-attest a review just to clear CI.

- [Current guide](../docs/architecture/maintenance.md)
- [Atlas entry point](../docs/architecture/README.md)
- [All source and table coverage](../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
