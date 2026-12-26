# shellcheck shell=bash
# Shared helpers, sourced by the other scripts.

# Where .github/workflows/publish_vynor_image.yml publishes the application image.
export VYNOR_IMAGE_REPO=ghcr.io/alkanni/vynor-omnichannel-crm

# Loads .env as literal KEY=value pairs (the same way docker compose reads it). Sourcing .env with `.` would
# break on values like `MAILER_SENDER_EMAIL=Vynor CRM <noreply@example.id>`.
load_env() {
  [ -f .env ] || { echo "Missing .env; run scripts/gen-env.sh first." >&2; exit 1; }
  read_env_file .env
}

# Also loads backup.env, the off-site backup settings, when it exists (README "Off-site backups"). It is a file of
# its own because docker compose passes all of .env to the app containers.
load_backup_env() {
  [ -f backup.env ] && read_env_file backup.env
  return 0
}

read_env_file() {
  local key value
  while IFS='=' read -r key value; do
    export "$key=$value"
  done < <(grep -E '^[A-Za-z_][A-Za-z0-9_]*=' "$1")
}

# Pulls an image unless SKIP_PULL=1 (offline installs that loaded it with scripts/ship-image.sh), then makes sure
# it is on this server.
pull_image() {
  if [ "${SKIP_PULL:-}" != 1 ] && ! docker pull "$1"; then
    echo "Could not pull $1. If it is a new main commit, wait for the 'Publish VYNOR image' workflow to finish;" >&2
    echo "for an offline server, load it with scripts/ship-image.sh and re-run with SKIP_PULL=1." >&2
    exit 1
  fi
  docker image inspect "$1" >/dev/null || { echo "Image $1 is not on this server." >&2; exit 1; }
}

# The image with age and rclone (backup-tools/Dockerfile), built on first use. Its tag follows the Dockerfile, so a
# changed Dockerfile builds a new image.
backup_tools_image() {
  local tag
  tag="vynor-backup-tools:$(sha256sum backup-tools/Dockerfile | cut -c1-12)"
  docker image inspect "$tag" >/dev/null 2>&1 || docker build -q -t "$tag" backup-tools >/dev/null
  echo "$tag"
}

# Runs a shell command in the backup tools container as the current user, with the off-site bucket as the rclone
# remote `offsite` and the backups' place in it as $OFFSITE (README "Off-site backups"). The credentials reach the
# container through its environment, not its command line.
# Usage: offsite_run [docker run options] -- '<sh command using $1 ...>' [args]
offsite_run() {
  : "${BACKUP_S3_BUCKET:?set BACKUP_S3_BUCKET in backup.env}" "${BACKUP_S3_ENDPOINT:?set BACKUP_S3_ENDPOINT in backup.env}"
  : "${BACKUP_S3_ACCESS_KEY_ID:?set BACKUP_S3_ACCESS_KEY_ID in backup.env}" "${BACKUP_S3_SECRET_ACCESS_KEY:?set BACKUP_S3_SECRET_ACCESS_KEY in backup.env}"
  export RCLONE_CONFIG_OFFSITE_TYPE=s3 RCLONE_CONFIG_OFFSITE_PROVIDER="${BACKUP_S3_PROVIDER:-Other}"
  export RCLONE_CONFIG_OFFSITE_ENDPOINT="$BACKUP_S3_ENDPOINT" RCLONE_CONFIG_OFFSITE_REGION="${BACKUP_S3_REGION:-auto}"
  export RCLONE_CONFIG_OFFSITE_ACCESS_KEY_ID="$BACKUP_S3_ACCESS_KEY_ID"
  export RCLONE_CONFIG_OFFSITE_SECRET_ACCESS_KEY="$BACKUP_S3_SECRET_ACCESS_KEY"
  # A key limited to one bucket may not list or create buckets.
  export RCLONE_CONFIG_OFFSITE_NO_CHECK_BUCKET=true
  export OFFSITE="offsite:$BACKUP_S3_BUCKET${BACKUP_S3_PREFIX:+/$BACKUP_S3_PREFIX}"
  local options=()
  while [ "$1" != -- ]; do options+=("$1"); shift; done
  shift
  docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e OFFSITE \
    -e RCLONE_CONFIG_OFFSITE_TYPE -e RCLONE_CONFIG_OFFSITE_PROVIDER -e RCLONE_CONFIG_OFFSITE_ENDPOINT \
    -e RCLONE_CONFIG_OFFSITE_REGION -e RCLONE_CONFIG_OFFSITE_ACCESS_KEY_ID -e RCLONE_CONFIG_OFFSITE_SECRET_ACCESS_KEY \
    -e RCLONE_CONFIG_OFFSITE_NO_CHECK_BUCKET "${options[@]}" "$(backup_tools_image)" sh -euc "set -o pipefail; $1" sh "${@:2}"
}

# Waits until the rails container reports healthy (its compose healthcheck calls /api).
wait_for_rails() {
  echo "Waiting for the app to become healthy ..."
  for _ in $(seq 1 40); do
    [ "$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q rails)")" = healthy ] && return 0
    sleep 5
  done
  echo "rails did not become healthy; see docker compose logs rails." >&2
}
