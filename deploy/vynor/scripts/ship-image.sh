#!/usr/bin/env bash
# Offline alternative to the published image: builds the app image at an exact main commit (if not already built)
# and copies it to a server over SSH with docker save/load. Run on a BUILD machine that has Docker and a clone of
# this repository; only needed when the server cannot pull from ghcr.io.
# Usage: scripts/ship-image.sh <commit-sha> <ssh-target>      e.g. scripts/ship-image.sh 1a2b3c4 deploy@203.0.113.10
# On the server, use the printed image name with SKIP_PULL=1 (scripts/deploy.sh or scripts/upgrade.sh).
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
SHA_ARG="${1:?commit sha required}"
TARGET="${2:?ssh target required, e.g. deploy@vps}"
REPO=$(git rev-parse --show-toplevel)

git -C "$REPO" fetch -q origin main
SHA=$(git -C "$REPO" rev-parse --verify "${SHA_ARG}^{commit}")
git -C "$REPO" merge-base --is-ancestor "$SHA" FETCH_HEAD || { echo "$SHA is not on origin/main; refusing." >&2; exit 1; }
IMAGE="$VYNOR_IMAGE_REPO:main-${SHA:0:7}"

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  WORK=$(mktemp -d)
  trap 'rm -rf "$WORK"' EXIT
  # A separate clone keeps the developer's working tree untouched; the Dockerfile needs a real .git directory.
  git clone -q --no-checkout "$REPO" "$WORK/src"
  git -C "$WORK/src" fetch -q "$REPO" "$SHA"
  git -C "$WORK/src" checkout -q "$SHA"
  docker build -f "$WORK/src/docker/Dockerfile" -t "$IMAGE" "$WORK/src"
fi

BUILT_SHA=$(docker run --rm --entrypoint cat "$IMAGE" /app/.git_sha)
[ "$BUILT_SHA" = "$SHA" ] || { echo "Image $IMAGE was built from $BUILT_SHA, expected $SHA." >&2; exit 1; }

echo "Shipping $IMAGE to $TARGET ..."
docker save "$IMAGE" | gzip -1 | ssh "$TARGET" 'gunzip | docker load'
REMOTE_SHA=$(ssh "$TARGET" "docker run --rm --entrypoint cat $IMAGE /app/.git_sha")
[ "$REMOTE_SHA" = "$SHA" ] && echo "OK: $IMAGE on $TARGET is commit $SHA. On the server: SKIP_PULL=1 scripts/upgrade.sh $IMAGE" \
  || { echo "Remote image commit mismatch: $REMOTE_SHA" >&2; exit 1; }
