#!/usr/bin/env bash
# Runs docker compose on one bench stack, the project NAVBENCH_PROJECT (default navbench) made by setup.sh.
# Usage: scripts/perf/navbench/compose.sh <compose arguments>, e.g. `compose.sh logs --no-log-prefix rails` or `compose.sh down -v`.
set -euo pipefail
dir=$(cd "$(dirname "$0")" && pwd)
project=${NAVBENCH_PROJECT:-navbench}
export NAVBENCH_STATE="$dir/state/$project"
[ -f "$NAVBENCH_STATE/stack.env" ] || { echo "No bench stack $project: run setup.sh first." >&2; exit 1; }
exec docker compose -p "$project" --project-directory "$dir" -f "$dir/docker-compose.yaml" --env-file "$NAVBENCH_STATE/stack.env" "$@"
