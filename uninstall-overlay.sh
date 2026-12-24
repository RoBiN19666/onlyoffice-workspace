#!/usr/bin/env bash
#
# Remove the ONLYOFFICE Workspace overlay installed by install-overlay.sh.
# The official ONLYOFFICE base installation is left untouched.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root: sudo bash uninstall-overlay.sh"

for layer in portal-mobile workspace-fix; do
    script="$HERE/layers/$layer/uninstall.sh"
    if [ -f "$script" ]; then
        echo "==> removing layer: $layer"
        bash "$script"
    fi
done

echo "Overlay removed. The ONLYOFFICE Workspace base installation was not modified."
