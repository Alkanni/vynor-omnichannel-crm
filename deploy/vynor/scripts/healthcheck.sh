#!/usr/bin/env bash
# Quick health report; exits non-zero on a problem, so it can run from cron or an uptime monitor.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
load_env
status=0
HOSTPORT=${FRONTEND_URL#https://}; HOSTPORT=${HOSTPORT%%/*}; HOST=${HOSTPORT%%:*}
[ "$HOST" = "$HOSTPORT" ] && HOSTPORT="$HOST:443"

api=$(curl -fsS -m 10 "${FRONTEND_URL}/api" 2>&1) && echo "$api" | grep -q '"queue_services":"ok"' && echo "$api" | grep -q '"data_services":"ok"' \
  && echo "OK   ${FRONTEND_URL}/api  $api" || { echo "FAIL ${FRONTEND_URL}/api  $api"; status=1; }

echo "INFO running $CHATWOOT_IMAGE (commit $(docker compose exec -T rails cat /app/.git_sha 2>/dev/null | cut -c1-7))"

for svc in caddy rails sidekiq postgres redis; do
  state=$(docker compose ps --format '{{.State}}' "$svc" 2>/dev/null)
  [ "$state" = running ] && echo "OK   $svc running" || { echo "FAIL $svc: ${state:-missing}"; status=1; }
done

cert_days=$(echo | openssl s_client -servername "$HOST" -connect "$HOSTPORT" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
[ -n "$cert_days" ] && echo "OK   TLS certificate valid until $cert_days" || { echo "FAIL could not read TLS certificate"; status=1; }

disk=$(df -P / | awk 'NR==2{gsub("%","",$5); print $5}')
[ "$disk" -lt 85 ] && echo "OK   disk ${disk}% used" || { echo "WARN disk ${disk}% used"; status=1; }

latest=$(ls -1t "${BACKUP_DIR}"/db-*.dump 2>/dev/null | head -1)
if [ -n "$latest" ] && [ -n "$(find "$latest" -mmin -1560)" ]; then echo "OK   latest backup $(basename "$latest")"
else echo "WARN no database backup in the last 26 hours"; status=1; fi
exit $status
