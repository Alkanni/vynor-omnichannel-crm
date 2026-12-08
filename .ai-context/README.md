# VYNOR codebase navigation

Source baseline: `003a53115edd040db4a5c70e780ea9e559d4bef1`. Navigation reviewed on 8 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

The fork contains substantial VYNOR changes. The tracked Enterprise implementation has been removed; remaining hooks, frontend assets and schema tables must not be described as an active Enterprise overlay. The authoritative source-based map now lives in docs/architecture/.

- [Current guide](../docs/architecture/README.md)
- [Atlas entry point](../docs/architecture/README.md)
- [All source and table coverage](../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
