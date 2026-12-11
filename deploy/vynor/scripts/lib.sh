# shellcheck shell=bash
# Shared helpers, sourced by the other scripts.
# Loads .env as literal KEY=value pairs (the same way docker compose reads it). Sourcing .env with `.` would
# break on values like `MAILER_SENDER_EMAIL=Vynor CRM <noreply@example.id>`.
load_env() {
  [ -f .env ] || { echo "Missing .env; run scripts/gen-env.sh first." >&2; exit 1; }
  local key value
  while IFS='=' read -r key value; do
    export "$key=$value"
  done < <(grep -E '^[A-Za-z_][A-Za-z0-9_]*=' .env)
}
