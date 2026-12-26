#!/usr/bin/env bash
# Quick health report; exits non-zero on a problem, so it can run from cron or an uptime monitor.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
load_env
load_backup_env
status=0

api=$(curl -fsS -m 10 "${FRONTEND_URL}/api" 2>&1) && echo "$api" | grep -q '"queue_services":"ok"' && echo "$api" | grep -q '"data_services":"ok"' \
  && echo "OK   ${FRONTEND_URL}/api  $api" || { echo "FAIL ${FRONTEND_URL}/api  $api"; status=1; }

echo "INFO running $CHATWOOT_IMAGE (commit $(docker compose exec -T rails cat /app/.git_sha 2>/dev/null | cut -c1-7))"

# Only the services this install runs (an override may disable caddy behind a shared reverse proxy).
for svc in $(docker compose config --services); do
  state=$(docker compose ps --format '{{.State}}' "$svc" 2>/dev/null)
  [ "$state" = running ] && echo "OK   $svc running" || { echo "FAIL $svc: ${state:-missing}"; status=1; }
done

# The certificate check only applies when this stack serves HTTPS itself or through a proxy on FRONTEND_URL.
case "$FRONTEND_URL" in
  https://*)
    HOSTPORT=${FRONTEND_URL#https://}; HOSTPORT=${HOSTPORT%%/*}; HOST=${HOSTPORT%%:*}
    [ "$HOST" = "$HOSTPORT" ] && HOSTPORT="$HOST:443"
    cert_days=$(echo | openssl s_client -servername "$HOST" -connect "$HOSTPORT" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
    [ -n "$cert_days" ] && echo "OK   TLS certificate valid until $cert_days" || { echo "FAIL could not read TLS certificate"; status=1; }
    ;;
  *) echo "INFO ${FRONTEND_URL} is not HTTPS; skipping the certificate check" ;;
esac

disk=$(df -P / | awk 'NR==2{gsub("%","",$5); print $5}')
[ "$disk" -lt 85 ] && echo "OK   disk ${disk}% used" || { echo "WARN disk ${disk}% used"; status=1; }

latest=$(find "${BACKUP_DIR}" -maxdepth 1 -name 'db-*.dump' -mmin -1560 2>/dev/null | sort | tail -1)
if [ -n "$latest" ]; then echo "OK   latest backup $(basename "$latest")"
else echo "WARN no database backup in the last 26 hours"; status=1; fi

if [ -n "${BACKUP_S3_BUCKET:-}" ]; then
  if [ -n "$(find "${BACKUP_DIR}" -maxdepth 1 -name offsite-last-ok -mmin -1560 2>/dev/null)" ]; then
    echo "OK   off-site copy $(cat "${BACKUP_DIR}/offsite-last-ok")"
  else echo "WARN no off-site copy in the last 26 hours (see logs/backup.log)"; status=1; fi
fi
exit $status
