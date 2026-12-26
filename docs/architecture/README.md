# VYNOR system atlas

An evidence-based, as-is map of the VYNOR omnichannel customer-service application. Start here for business orientation; follow the source catalogs for implementation navigation.

- Source baseline: `892b4e08081e78e8a20d743f998c13a0183fca96` (fork `main`, 14 December 2026).
- Method: static reading of source, schema, configuration and git/GitHub history. No application boot, production inspection, load test or end-to-end execution is asserted by this atlas.
- **VERIFIED-SOURCE** means a claim was checked in source; **INFERRED** means an analyst's interpretation; **UNKNOWN** means evidence is missing. Generated inventories establish presence, not correctness or reachability.
- The [review manifest](manifest.json) records exact source fingerprints and review provenance per area. A baseline date alone is not a freshness guarantee: run `python3 scripts/architecture/atlas.py check` from the repository root. Receipts are recorded per batch, so the groups it lists as pending may lag source until the next batch review ([maintenance](maintenance.md)).
- Relative source links intentionally follow the checkout being reviewed. To reproduce this baseline, inspect the full SHA above; future reviews record their own SHA and content fingerprint in the manifest.

## Read by audience

| Audience / question | Start with |
|---|---|
| Owner: what does the product do? | [Domains and glossary](domains.md), [actors and permissions](access.md) |
| Analyst: how does work move through the system? | [Processes and sequences](flows.md), [review walkthrough](verification.md) |
| Architect: what runs, and where are boundaries? | [Runtime / C4](runtime.md), [data](data.md), [decisions](decisions/README.md) |
| Developer: where does this behavior live? | [Code traceability](code-map.md), [generated coverage](generated/coverage.md), [routes](generated/routes.md) |
| Contributor: how do I keep this accurate? | [Maintenance contract](maintenance.md), [risks and unknowns](risks.md) |

## System in one paragraph

VYNOR receives customer messages through channel-specific inboxes, associates contacts and conversations with an account, and lets staff respond in a Vue dashboard. Rails controllers, builders, services and ActiveRecord models implement the behavior. Model events fan out through synchronous and asynchronous listeners; Sidekiq handles delivery and background work. The fork adds its own AI Agent, knowledge retrieval, product/variant catalog, promotions, bookings and request diagnostics. This is a **monolith with domain groupings**, not independently deployed domain services (classification: INFERRED from the process and dependency structure).

![C4 system context](diagrams/c4-context.svg)

[Editable context source](diagrams/c4-context.mmd). A person is an external actor; the large system box is VYNOR; providers are external systems. Arrows name the interaction.

## Baseline corrections and boundaries

The package still identifies its Chatwoot lineage as 4.18.0. The current Gemfile pins Ruby 3.4.4 / Rails 8.1.4.1. The fork has substantial changes. There are **no tracked files under `enterprise/`** at this baseline: retained extension hooks, frontend pages and legacy tables do not mean Enterprise Captain, billing, SAML, SLA or premium features are operational. The independently implemented `AiAgent` is not `Captain::Assistant`.

The schema contains 112 table declarations. That includes framework and legacy tables. The dictionary covers them all without treating each as a current capability. Deployment settings, tenant feature flags, provider credentials, enabled channels and production data are **UNKNOWN** unless explicitly verified elsewhere.

## Coverage contract

Business and architecture diagrams focus on representative end-to-end flows; the generated catalogs enumerate the broader code/schema surface. They do not purport to be a full static call graph. [Coverage](generated/coverage.md) lists every inventoried source and table; [code map](code-map.md) gives manually traced entry points, outcomes and side effects. External dependencies and vendor source are excluded. Tests/storybook files are not production behavior and are excluded from source fingerprints, while application configuration, build files and workflows are included.
