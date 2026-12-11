#!/usr/bin/env bash
# Creates .env from .env.example with fresh random secrets.
# Usage: DOMAIN=crm.example.id ACME_EMAIL=ops@example.id scripts/gen-env.sh
# Then edit the SMTP_* and MAILER_SENDER_EMAIL lines in .env.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${DOMAIN:?set DOMAIN, e.g. DOMAIN=crm.example.id}"
: "${ACME_EMAIL:?set ACME_EMAIL for certificate expiry notices}"
[ -e .env ] && { echo ".env already exists; refusing to overwrite (it holds the encryption keys)." >&2; exit 1; }

hex() { openssl rand -hex "$1"; }
umask 077
sed \
  -e "s#^DOMAIN=.*#DOMAIN=${DOMAIN}#" \
  -e "s#^ACME_EMAIL=.*#ACME_EMAIL=${ACME_EMAIL}#" \
  -e "s#^FRONTEND_URL=.*#FRONTEND_URL=https://${DOMAIN}#" \
  -e "s#^SECRET_KEY_BASE=.*#SECRET_KEY_BASE=$(hex 64)#" \
  -e "s#^ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=.*#ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=$(hex 16)#" \
  -e "s#^ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=.*#ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=$(hex 16)#" \
  -e "s#^ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=.*#ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=$(hex 16)#" \
  -e "s#^POSTGRES_PASSWORD=.*#POSTGRES_PASSWORD=$(hex 24)#" \
  -e "s#^REDIS_PASSWORD=.*#REDIS_PASSWORD=$(hex 24)#" \
  .env.example > .env
chmod 600 .env
echo "Created .env for https://${DOMAIN}. Next: fill in SMTP_* and MAILER_SENDER_EMAIL, then store a copy of .env in your password manager."
