# Enterprise removal and retained hooks

Source baseline: `892b4e08081e78e8a20d743f998c13a0183fca96`. Navigation reviewed on 14 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

HISTORICAL CAPABILITY: the enterprise directory was removed in issue #16. Legacy frontend pages/tables and prepend_mod_with hooks can remain. They are not an implemented Enterprise/Captain feature in this baseline. Recheck if an extension tree is introduced in a later commit.

- [Current guide](../../docs/architecture/domains.md)
- [Atlas entry point](../../docs/architecture/README.md)
- [All source and table coverage](../../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
