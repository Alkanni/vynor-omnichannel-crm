# shellcheck shell=bash
# Shared helpers, sourced by the other scripts.

# Where .github/workflows/publish_vynor_image.yml publishes the application image.
export VYNOR_IMAGE_REPO=ghcr.io/alkanni/vynor-omnichannel-crm

# Loads .env as literal KEY=value pairs (the same way docker compose reads it). Sourcing .env with `.` would
# break on values like `MAILER_SENDER_EMAIL=Vynor CRM <noreply@example.id>`.
load_env() {
  [ -f .env ] || { echo "Missing .env; run scripts/gen-env.sh first." >&2; exit 1; }
  local key value
  while IFS='=' read -r key value; do
    export "$key=$value"
  done < <(grep -E '^[A-Za-z_][A-Za-z0-9_]*=' .env)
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

# Waits until the rails container reports healthy (its compose healthcheck calls /api).
wait_for_rails() {
  echo "Waiting for the app to become healthy ..."
  for _ in $(seq 1 40); do
    [ "$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q rails)")" = healthy ] && return 0
    sleep 5
  done
  echo "rails did not become healthy; see docker compose logs rails." >&2
}
