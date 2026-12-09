# VYNOR AI Agent

Source baseline: `738194673ed506c86d77695760f0a851857b3502`. Navigation reviewed on 8 December 2026; method: static source analysis. The current atlas supersedes the former mixed-baseline notes at this path. Git history preserves those historical notes.

The fork AiAgent is independent of removed Enterprise Captain. The current map covers scope checks, retrieval, validation, actions, handoff, takeover/restore, product/promotion knowledge, bookings, request logs and provider boundaries. Follow the code traceability table and generated source-ai catalog for methods.

After #254/#255, Behavior has no application character cap; other fields retain their validations. See the atlas domain guide for the model exemption and General page changes. This does not remove provider context limits.

- [Current guide](../../docs/architecture/flows.md)
- [Atlas entry point](../../docs/architecture/README.md)
- [All source and table coverage](../../docs/architecture/generated/coverage.md)
- [Update procedure and freshness limits](../../docs/architecture/maintenance.md)

Run `python3 scripts/architecture/atlas.py check` before relying on freshness. VERIFIED-SOURCE means source evidence only; inferred boundaries and runtime unknowns are labeled in the atlas. Baseline revisions and content fingerprints live in `docs/architecture/manifest.json`.
