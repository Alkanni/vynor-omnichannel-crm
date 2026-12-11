#!/usr/bin/env bash
# Daily backup ON THE VPS: database (pg_dump custom format) + uploaded files. Keeps BACKUP_KEEP_DAYS days,
# optionally copies to BACKUP_REMOTE. Cron: 15 2 * * * /opt/vynor-pilot/scripts/backup.sh >> /var/log/vynor-backup.log 2>&1
# The .env file is NOT included: keep it in a password manager. Without its encryption keys, encrypted
# columns (e.g. the Telegram bot token) in a restored database cannot be read.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
load_env
TS=$(date -u +%Y%m%dT%H%M%SZ)
install -d -m 700 "$BACKUP_DIR"

docker compose exec -T postgres pg_dump -U "$POSTGRES_USERNAME" -d "$POSTGRES_DATABASE" -Fc > "$BACKUP_DIR/db-$TS.dump.partial"
mv "$BACKUP_DIR/db-$TS.dump.partial" "$BACKUP_DIR/db-$TS.dump"
# Streamed through stdout so the archive is owned by the user running this script, not by root in the container.
docker compose run --rm --no-deps -T --entrypoint tar sidekiq czf - -C /app/storage . > "$BACKUP_DIR/storage-$TS.tgz.partial"
mv "$BACKUP_DIR/storage-$TS.tgz.partial" "$BACKUP_DIR/storage-$TS.tgz"
chmod 600 "$BACKUP_DIR"/*-"$TS".*

# A dump that pg_restore cannot list is not a backup.
docker compose exec -T postgres pg_restore --list < "$BACKUP_DIR/db-$TS.dump" > /dev/null

find "$BACKUP_DIR" -name 'db-*.dump' -mtime +"$BACKUP_KEEP_DAYS" -delete
find "$BACKUP_DIR" -name 'storage-*.tgz' -mtime +"$BACKUP_KEEP_DAYS" -delete
[ -n "${BACKUP_REMOTE:-}" ] && rsync -a "$BACKUP_DIR"/ "$BACKUP_REMOTE"/

echo "$(date -u +%FT%TZ) backup ok: db-$TS.dump ($(du -h "$BACKUP_DIR/db-$TS.dump" | cut -f1)), storage-$TS.tgz"
