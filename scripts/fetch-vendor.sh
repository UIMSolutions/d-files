#!/bin/sh
# Puts Tabler's CSS into public/vendor/ so the service serves it itself. Needs npm.
# Commit the result: afterwards builds and runs need no network.
set -eu
TABLER=${TABLER:-1.8.6}
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p public/vendor/tabler
npm pack "@tabler/core@$TABLER" --silent --pack-destination "$tmp" >/dev/null
tar -xzf "$tmp"/*.tgz -C "$tmp"
cp "$tmp/package/LICENSE" public/vendor/tabler/ 2>/dev/null || true
cp "$tmp/package/dist/css/tabler.min.css" public/vendor/tabler/
ls -l public/vendor/tabler
