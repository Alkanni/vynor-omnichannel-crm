#!/usr/bin/env bash
# Restores a backup ON THE VPS. DESTRUCTIVE: replaces the current database and uploaded files.
# Usage: scripts/restore.sh <timestamp> --yes        e.g. scripts/restore.sh 20261101T021500Z --yes
# The current .env (same encryption keys as when the backup was made) must be in place.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
load_env
TS="${1:?timestamp required (see ls \$BACKUP_DIR)}"
[ "${2:-}" = --yes ] || { echo "This replaces the live database and files with backup $TS. Re-run with --yes to proceed." >&2; exit 1; }
DB="$BACKUP_DIR/db-$TS.dump"; FILES="$BACKUP_DIR/storage-$TS.tgz"
[ -f "$DB" ] && [ -f "$FILES" ] || { echo "Backup files for $TS not found in $BACKUP_DIR." >&2; exit 1; }

docker compose stop caddy rails sidekiq
docker compose exec -T postgres dropdb -U "$POSTGRES_USERNAME" --if-exists "$POSTGRES_DATABASE"
docker compose exec -T postgres createdb -U "$POSTGRES_USERNAME" "$POSTGRES_DATABASE"
docker compose exec -T postgres pg_restore -U "$POSTGRES_USERNAME" -d "$POSTGRES_DATABASE" --no-owner < "$DB"
docker compose run --rm --no-deps -T -v "$BACKUP_DIR":/backup:ro --entrypoint sh sidekiq \
  -c "find /app/storage -mindepth 1 -delete && tar xzf /backup/storage-$TS.tgz -C /app/storage"
docker compose up -d
echo "Restored $TS. Run scripts/healthcheck.sh in a minute."
