# AI Agent product catalog: deploy and rollback

The product catalog of the AI Agent (epic #235: SKU, variants, archive, import, export) changes the database in five
migrations. This runbook says how to deploy them, check the result, and roll back. It was rehearsed on a copy of the
vynor-ce database for issue #242; the results are in the release gate comment of that issue.

## Migrations

| Version | Issue | Change | Going down |
|---|---|---|---|
| `20261203000000` | #236 | SKU, product type, brand/category/price unit options, price type, and bonus. Existing products get the SKU `PRD-` and their id padded to 6 digits, and those without a price become Contact for Price. Enqueues `Migration::ReindexAiAgentProductsJob` | Drops what it adds: SKUs, options, price types, and bonuses are lost |
| `20261204000000` | #237 | Variable products and variants (`parent_id`, `variant_name`) | Refused once a variable product exists |
| `20261204120000` | #238 | `archived_at` and the variant name index of active variants | Makes archived products active again; refused while an archived variant shares its name with another variant of its product |
| `20261210000000` | #240 | `ai_agent_product_imports` (previews and import history) | Drops the import history |
| `20261212000000` | #242 | Drops `ai_agent_products.weight`, unused since #236 | Brings the column back empty: its values come back only from a backup |

Every version before `20261212000000` ignores the `weight` column, so dropping it does not break an older image that
is still running, and an older image works on the schema without it.

## Before the deploy

1. Find the schema version and the image the server runs:
   ```bash
   docker compose exec -T postgres psql -U postgres -d chatwoot_production -At -c 'SELECT max(version) FROM schema_migrations'
   grep -E '^(CHATWOOT_IMAGE|PREVIOUS_IMAGE)=' .env
   ```
   A server at `20261202000000` or earlier gets all five migrations; one at `20261210000000` gets only the drop.
2. Before the drop (`20261212000000`), keep the weights apart from the regular backups, because `backup.sh` deletes
   dumps older than `BACKUP_KEEP_DAYS`:
   ```bash
   docker compose exec -T postgres psql -U postgres -d chatwoot_production -At \
     -c "SELECT count(1) FILTER (WHERE weight IS NOT NULL), count(1) FROM ai_agent_products"
   docker compose exec -T postgres psql -U postgres -d chatwoot_production \
     -c "\copy (SELECT id, ai_agent_id, name, weight FROM ai_agent_products WHERE weight IS NOT NULL ORDER BY id) TO STDOUT WITH CSV HEADER" \
     > weight-before-drop.csv
   scripts/backup.sh
   ```
   Copy the CSV and that dump out of the backup directory, for example to the owner's storage.
3. Record what the check after the deploy compares against: the number of products, product images
   (`active_storage_attachments` with `record_type = 'AiAgent::Product'`), and promotion links
   (`ai_agent_promotion_products`).

## Deploy

```bash
scripts/upgrade.sh <image>
```

`upgrade.sh` backs up, runs the migrations, and restarts. In the rehearsal the five migrations took under a second
on 32 products (21 s with the container start).

`20261203000000` enqueues `Migration::ReindexAiAgentProductsJob`, which marks the product chunks as made from an
older version and schedules the training of each agent with products (10 seconds later). The agents keep answering
from the old chunks until then, and the retriever sends each product hit as the product is now, so prices and stock
are current throughout. In the rehearsal all 32 product chunks were rewritten 15 seconds after the job ran, in keyword
mode; with an embedding model each chunk also waits for its embedding. The drop alone re-indexes nothing.

## Check after the deploy

```bash
docker compose exec -T postgres psql -U postgres -d chatwoot_production -At <<'SQL'
SELECT max(version) FROM schema_migrations;
SELECT count(1) FROM ai_agent_products;
SELECT count(1) FROM active_storage_attachments WHERE record_type = 'AiAgent::Product';
SELECT count(1) FROM ai_agent_promotion_products;
SELECT count(1) FROM (SELECT ai_agent_id, sku FROM ai_agent_products GROUP BY 1, 2 HAVING count(1) > 1) duplicates;
SELECT count(1) FROM ai_agent_knowledge_chunks WHERE chunkable_type = 'AiAgent::Product' AND chunkable_updated_at = to_timestamp(0);
SELECT id, trained_at, training_error FROM ai_agents ORDER BY id;
SQL
```

The counts match the ones recorded before, the duplicate SKU count is 0, and once training ran no product chunk is
left with the epoch date and no agent has a `training_error`. Then ask the live agent in its playground for the price
of a product, the stock of a sold-out product, and an archived product, which it must not offer.

## Rollback

- **Only the drop** (`20261212000000`): switch back to the previous image, which ignores the column:
  ```bash
  docker compose exec rails bundle exec rails db:migrate:down VERSION=20261212000000   # optional: the column comes back empty
  scripts/upgrade.sh "$(grep ^PREVIOUS_IMAGE= .env | cut -d= -f2)"
  ```
  To bring the weights back, restore the dump from before the drop, or load the CSV into the empty column:
  ```bash
  docker compose exec -T postgres psql -U postgres -d chatwoot_production \
    -c 'CREATE TEMP TABLE weights (id bigint, ai_agent_id bigint, name text, weight integer)' \
    -c '\copy weights FROM STDIN WITH CSV HEADER' \
    -c 'UPDATE ai_agent_products p SET weight = w.weight FROM weights w WHERE p.id = w.id' < weight-before-drop.csv
  ```
- **The whole catalog** (back to an image from before `20261203000000`): with the new image still in place, go down
  in this order, then switch images and rewrite the product chunks in the old format:
  ```bash
  for version in 20261212000000 20261210000000 20261204120000 20261204000000 20261203000000; do
    docker compose exec rails bundle exec rails db:migrate:down VERSION=$version
  done
  scripts/upgrade.sh <image before the catalog>
  docker compose exec rails bundle exec rails runner 'Migration::ReindexAiAgentProductsJob.perform_now'
  ```
  This loses everything the catalog added (SKUs, options, price types, bonuses, archive state, import history) and the
  weights, and it is refused once a variable product exists. Otherwise restore the backup `upgrade.sh` made before the
  catalog migrations (RUNBOOK "Rollback"), which also loses what changed since.
