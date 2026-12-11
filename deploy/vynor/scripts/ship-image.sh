#!/usr/bin/env bash
# Builds the app image from the fork at an exact commit (if not already built) and copies it to the VPS
# over SSH with docker save/load, so no image registry is involved. Run on the BUILD machine.
# Usage: scripts/ship-image.sh <commit-sha> <ssh-target>      e.g. scripts/ship-image.sh e6413ed deploy@203.0.113.10
set -euo pipefail
SHA_ARG="${1:?commit sha required}"
TARGET="${2:?ssh target required, e.g. deploy@vps}"
REPO="${REPO:-/home/acgix/vynor-omnichannel-crm}"

git -C "$REPO" fetch -q origin
SHA=$(git -C "$REPO" rev-parse --verify "${SHA_ARG}^{commit}")
git -C "$REPO" merge-base --is-ancestor "$SHA" origin/main || { echo "$SHA is not on origin/main; refusing." >&2; exit 1; }
IMAGE="vynor/chatwoot:main-${SHA:0:7}"

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  WORK=$(mktemp -d)
  trap 'rm -rf "$WORK"' EXIT
  # A separate clone keeps the developer's working tree untouched; the Dockerfile needs a real .git directory.
  git clone -q --no-checkout "$REPO" "$WORK/src"
  git -C "$WORK/src" checkout -q "$SHA"
  docker build -f "$WORK/src/docker/Dockerfile" -t "$IMAGE" "$WORK/src"
fi

BUILT_SHA=$(docker run --rm --entrypoint cat "$IMAGE" /app/.git_sha)
[ "$BUILT_SHA" = "$SHA" ] || { echo "Image $IMAGE was built from $BUILT_SHA, expected $SHA." >&2; exit 1; }

echo "Shipping $IMAGE to $TARGET ..."
docker save "$IMAGE" | gzip -1 | ssh "$TARGET" 'gunzip | docker load'
REMOTE_SHA=$(ssh "$TARGET" "docker run --rm --entrypoint cat $IMAGE /app/.git_sha")
[ "$REMOTE_SHA" = "$SHA" ] && echo "OK: $IMAGE on $TARGET is commit $SHA. Set CHATWOOT_IMAGE=$IMAGE in .env." \
  || { echo "Remote image commit mismatch: $REMOTE_SHA" >&2; exit 1; }
