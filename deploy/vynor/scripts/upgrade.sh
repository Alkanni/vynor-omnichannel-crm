#!/usr/bin/env bash
# Upgrades to another image: pull -> backup -> switch image -> migrate -> restart -> health check.
# Usage: scripts/upgrade.sh ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>
#        (SKIP_PULL=1 for an image loaded with scripts/ship-image.sh)
# Rollback: scripts/upgrade.sh <previous image> works when the new version added no migrations.
# If it did, see RUNBOOK "Rollback".
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
NEW="${1:?new image required, e.g. $VYNOR_IMAGE_REPO:main-1a2b3c4}"
OLD=$(grep '^CHATWOOT_IMAGE=' .env | cut -d= -f2)
[ "$OLD" = "$NEW" ] && { echo "Already on $NEW."; exit 0; }
pull_image "$NEW"

scripts/backup.sh
sed -i "s#^CHATWOOT_IMAGE=.*#CHATWOOT_IMAGE=$NEW#" .env
if grep -q '^PREVIOUS_IMAGE=' .env; then
  sed -i "s#^PREVIOUS_IMAGE=.*#PREVIOUS_IMAGE=$OLD#" .env
else
  echo "PREVIOUS_IMAGE=$OLD" >> .env
fi

docker compose run --rm rails bundle exec rails db:chatwoot_prepare
docker compose up -d rails sidekiq
wait_for_rails
mkdir -p logs
if scripts/healthcheck.sh; then
  echo "$(date -u +%FT%TZ) upgraded $OLD -> $NEW (healthy)" >> logs/deploy-history.log
  echo "Upgraded $OLD -> $NEW."
else
  echo "$(date -u +%FT%TZ) upgraded $OLD -> $NEW (HEALTH CHECK FAILED)" >> logs/deploy-history.log
  echo "Health check failed after upgrade; see RUNBOOK 'Rollback'." >&2
  exit 1
fi
