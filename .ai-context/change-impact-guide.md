# Change impact guide

Source baseline: `738194673ed506c86d77695760f0a851857b3502`. Navigation reviewed on 8 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

Trace Message/Conversation callbacks, API views/event serializers, frontend consumers and dependent jobs. Catalog changes also affect indexing/retrieval; booking changes affect ActionSchema, staff commands, history and message templates. Run the atlas drift check on every source change.

- [Current guide](../docs/architecture/code-map.md)
- [Atlas entry point](../docs/architecture/README.md)
- [All source and table coverage](../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
