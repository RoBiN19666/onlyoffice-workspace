#!/usr/bin/env bash
#
# One-command offline bootstrap:
#   1. fetch the bundled Elasticsearch 7.16.3 .deb;
#   2. run the official ONE CLICK installer with local scripts (native .deb);
#   3. apply the mobile + fix overlay.
#
# For Docker installation use workspace-install.sh directly; the overlay is
# only compatible with the native-package base.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root: sudo bash install-workspace-offline.sh"

cd "$HERE"
bash "$HERE/scripts/fetch-elasticsearch.sh"

echo
echo "Starting ONLYOFFICE Workspace installer."
echo "Choose N (native .deb packages) when asked Docker or RPM/DEB."
echo

bash "$HERE/workspace-install.sh" --localscripts true "$@"

if [ -d /var/www/onlyoffice/WebStudio ]; then
    bash "$HERE/install-overlay.sh"
else
    echo
    echo "ONLYOFFICE was not installed as native packages; overlay was not applied." >&2
    echo "Docker installation is not supported by this overlay." >&2
    exit 1
fi
