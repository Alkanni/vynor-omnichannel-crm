#!/usr/bin/env bash
# Downloads an encrypted off-site backup (README "Off-site backups") and decrypts it into BACKUP_DIR, ready for
# scripts/restore.sh. Decrypting needs the age private key from the password manager in a file; keep that file
# only for the restore.
# Usage: scripts/fetch-offsite.sh --list
#        scripts/fetch-offsite.sh <timestamp> <identity file>     e.g. scripts/fetch-offsite.sh 20261101T021500Z ~/age.key
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
load_env
load_backup_env

if [ "${1:-}" = --list ]; then
  offsite_run -- 'rclone lsl "$OFFSITE"'
  exit 0
fi
TS="${1:?timestamp required (see scripts/fetch-offsite.sh --list)}"
KEY="${2:?age identity file required}"
[ -f "$KEY" ] || { echo "Identity file $KEY not found." >&2; exit 1; }
install -d -m 700 "$BACKUP_DIR"

for file in "db-$TS.dump" "storage-$TS.tgz"; do
  offsite_run -v "$BACKUP_DIR":/backups -v "$(realpath "$KEY")":/identity:ro -- \
    'rclone cat "$OFFSITE/$1.age" | age -d -i /identity > "/backups/$1.partial"' "$file"
  mv "$BACKUP_DIR/$file.partial" "$BACKUP_DIR/$file"
  chmod 600 "$BACKUP_DIR/$file"
done
echo "Fetched $TS into $BACKUP_DIR. Restore it with scripts/restore.sh $TS --yes."
