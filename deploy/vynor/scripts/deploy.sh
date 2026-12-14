#!/usr/bin/env bash
# First deploy (and safe re-deploy): checks prerequisites, pulls the images, prepares the database, starts everything.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
load_env

grep -q '^SMTP_ADDRESS=smtp.example.com' .env && echo "WARNING: SMTP is still the placeholder; agent invites and password resets will fail." >&2

# DNS must point at this server before Caddy can obtain a certificate.
if [ "${SKIP_DNS_CHECK:-}" != 1 ]; then
  SERVER_IP=$(curl -fsS4 https://api.ipify.org || true)
  DNS_IP=$(getent ahostsv4 "$DOMAIN" | awk 'NR==1{print $1}')
  if [ -z "$DNS_IP" ] || [ "$DNS_IP" != "$SERVER_IP" ]; then
    echo "DNS check: $DOMAIN -> ${DNS_IP:-nothing}, this server -> ${SERVER_IP:-unknown}." >&2
    echo "Fix the A record (or set SKIP_DNS_CHECK=1 if the server sits behind a proxy)." >&2
    exit 1
  fi
fi

pull_image "$CHATWOOT_IMAGE"
[ "${SKIP_PULL:-}" = 1 ] || docker compose pull --quiet
docker compose up -d postgres redis
docker compose run --rm rails bundle exec rails db:chatwoot_prepare
docker compose up -d
wait_for_rails
case "$FRONTEND_URL" in
  https://*)
    echo "Waiting for HTTPS (certificate issuance) ..."
    for _ in $(seq 1 24); do
      curl -fsS -m 5 -o /dev/null "$FRONTEND_URL/api" 2>/dev/null && break
      sleep 5
    done
    ;;
esac
scripts/healthcheck.sh || echo "Check the FAIL/WARN lines above (no backup yet is expected on a first deploy)." >&2
echo "Open $FRONTEND_URL to create the super admin, then follow README \"Set up the app\"."
