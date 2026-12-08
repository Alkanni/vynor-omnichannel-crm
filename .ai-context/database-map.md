# Database map

Source baseline: `738194673ed506c86d77695760f0a851857b3502`. Navigation reviewed on 8 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

The baseline contains 111 schema tables and 12 explicit foreign-key declarations. Every table has a generated dictionary. ORM and polymorphic relations are separate from physical foreign keys; legacy tables are not proof of active features.

- [Current guide](../docs/architecture/data.md)
- [Atlas entry point](../docs/architecture/README.md)
- [All source and table coverage](../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
