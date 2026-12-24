#!/usr/bin/env bash
#
# Download the offline Elasticsearch 7.16.3 Debian package used by the
# ONLYOFFICE base installer.  The package is stored as an asset of the
# "elasticsearch-7.16.3" GitHub Release in this repository.
#
set -euo pipefail

REPO="RoBiN19666/onlyoffice-workspace"
TAG="elasticsearch-7.16.3"
ASSET="elasticsearch-7.16.3-amd64.deb"
EXPECTED_SHA256="03992d97930b734155981076b3cd250c22742f3876f5f135f374940d1cb3ae2e"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="${1:-$HERE/bundles/$ASSET}"
URL="https://github.com/${REPO}/releases/download/${TAG}/${ASSET}"

verify() {
    printf '%s  %s\n' "$EXPECTED_SHA256" "$1" | sha256sum -c -
}

[ "$(id -u)" -eq 0 ] || echo "note: download can run as a normal user; use sudo only for installation" >&2

if [ -f "$DEST" ]; then
    verify "$DEST"
    echo "Elasticsearch bundle already present: $DEST"
    exit 0
fi

mkdir -p "$(dirname "$DEST")"
tmp="$DEST.part"
rm -f "$tmp"

echo "==> downloading $ASSET"
curl -fL --retry 5 --retry-delay 5 -A "Mozilla/5.0" -o "$tmp" "$URL"
verify "$tmp" || { rm -f "$tmp"; exit 1; }
mv "$tmp" "$DEST"

echo "Elasticsearch bundle saved: $DEST"
