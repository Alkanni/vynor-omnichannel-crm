#!/usr/bin/env bash
# Upgrades to a new image ON THE VPS: backup -> switch image -> migrate -> restart -> health check.
# Usage: scripts/upgrade.sh vynor/chatwoot:main-<sha>   (ship it first with scripts/ship-image.sh)
# Rollback: scripts/upgrade.sh <previous image> works when the new version added no migrations.
# If it did, restore the pre-upgrade backup instead (RUNBOOK "Rollback").
set -euo pipefail
cd "$(dirname "$0")/.."
NEW="${1:?new image required, e.g. vynor/chatwoot:main-1a2b3c4}"
docker image inspect "$NEW" >/dev/null || { echo "Image $NEW is not on this server." >&2; exit 1; }
OLD=$(grep '^CHATWOOT_IMAGE=' .env | cut -d= -f2)
[ "$OLD" = "$NEW" ] && { echo "Already on $NEW."; exit 0; }

scripts/backup.sh
sed -i "s#^CHATWOOT_IMAGE=.*#CHATWOOT_IMAGE=$NEW#" .env
grep -q '^PREVIOUS_IMAGE=' .env && sed -i "s#^PREVIOUS_IMAGE=.*#PREVIOUS_IMAGE=$OLD#" .env || echo "PREVIOUS_IMAGE=$OLD" >> .env

docker compose run --rm rails bundle exec rails db:chatwoot_prepare
docker compose up -d rails sidekiq
for _ in $(seq 1 40); do
  [ "$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q rails)")" = healthy ] && break
  sleep 5
done
mkdir -p logs
if scripts/healthcheck.sh; then
  echo "$(date -u +%FT%TZ) upgraded $OLD -> $NEW (healthy)" >> logs/deploy-history.log
  echo "Upgraded $OLD -> $NEW."
else
  echo "$(date -u +%FT%TZ) upgraded $OLD -> $NEW (HEALTH CHECK FAILED)" >> logs/deploy-history.log
  echo "Health check failed after upgrade; see RUNBOOK 'Rollback'." >&2
  exit 1
fi
