#!/usr/bin/env bash
# Starts a navigation bench stack on a published image and fills its empty database with the bench data (seed.rb).
# Usage: scripts/perf/navbench/setup.sh <image tag, e.g. main-d6c0d06, or a full image name>
#   NAVBENCH_PROJECT  compose project, one per stack (default navbench); its secrets and login live in state/<project>/
#   NAVBENCH_PORT     first of the five localhost ports it takes: Rails, then the four Caddy origins (default 3351)
# Run it again with another tag to move the same stack and data to that image: migrations run and the seed changes nothing.
set -euo pipefail
dir=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 1 ] || { sed -n '3,6p' "$0" >&2; exit 1; }
case $1 in
  */*) image=$1 ;;
  *) image=ghcr.io/alkanni/vynor-omnichannel-crm:$1 ;;
esac
export NAVBENCH_PROJECT=${NAVBENCH_PROJECT:-navbench}
state="$dir/state/$NAVBENCH_PROJECT"
compose() { "$dir/compose.sh" "$@"; }

umask 077
if [ ! -f "$state/stack.env" ]; then
  if docker volume inspect "${NAVBENCH_PROJECT}_postgres" >/dev/null 2>&1; then
    echo "Volume ${NAVBENCH_PROJECT}_postgres exists, but $state/stack.env with its passwords does not." >&2
    echo "Remove that stack (docker compose -p $NAVBENCH_PROJECT down -v) or choose another NAVBENCH_PROJECT." >&2
    exit 1
  fi
  port=${NAVBENCH_PORT:-3351}
  hex() { openssl rand -hex "$1"; }
  mkdir -p "$state"
  cat > "$state/stack.env" <<EOF
NAVBENCH_IMAGE=$image
NAVBENCH_RAILS_PORT=$port
NAVBENCH_WEB_PORT_1=$((port + 1))
NAVBENCH_WEB_PORT_2=$((port + 2))
NAVBENCH_WEB_PORT_3=$((port + 3))
NAVBENCH_WEB_PORT_4=$((port + 4))
FRONTEND_URL=http://127.0.0.1:$((port + 1))
FORCE_SSL=false
RAILS_ENV=production
NODE_ENV=production
INSTALLATION_ENV=docker
ENABLE_ACCOUNT_SIGNUP=false
DISABLE_TELEMETRY=true
RAILS_LOG_TO_STDOUT=true
LOG_LEVEL=info
RAILS_MAX_THREADS=5
SIDEKIQ_CONCURRENCY=10
ACTIVE_STORAGE_SERVICE=local
MAILER_SENDER_EMAIL=bench@navbench.test
SECRET_KEY_BASE=$(hex 64)
ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=$(hex 16)
ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=$(hex 16)
ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=$(hex 16)
POSTGRES_HOST=postgres
POSTGRES_DATABASE=chatwoot_production
POSTGRES_USERNAME=postgres
POSTGRES_PASSWORD=$(hex 24)
REDIS_URL=redis://redis:6379
REDIS_PASSWORD=$(hex 24)
EOF
  # Random, plus the uppercase letter, digit, and special character the password rules ask for.
  printf 'URL=http://127.0.0.1:%s\nEMAIL=admin@navbench.test\nPASSWORD=%sAa1!\n' "$((port + 1))" "$(hex 12)" > "$state/credentials.txt"
fi
sed -i "s#^NAVBENCH_IMAGE=.*#NAVBENCH_IMAGE=$image#" "$state/stack.env"

compose pull --quiet rails
compose up -d --wait postgres redis
compose run --rm --no-deps rails bundle exec rails db:chatwoot_prepare
compose up -d --wait rails sidekiq caddy
password=$(sed -n 's/^PASSWORD=//p' "$state/credentials.txt")
compose exec -T -e NAVBENCH_ADMIN_PASSWORD="$password" -e LOG_LEVEL=warn rails bundle exec rails runner /navbench/seed.rb
echo "Bench $NAVBENCH_PROJECT on $image: sign in with $state/credentials.txt; other origins in $state/stack.env (NAVBENCH_WEB_PORT_*)."
