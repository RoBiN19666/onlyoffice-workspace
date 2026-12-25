#!/usr/bin/env bash
#
# Overlay for ONLYOFFICE Workspace 12.9.1+: mobile adaptation and
# unload/short-link fixes. The 12.9.0 XSLT polyfill lives in
# onlyoffice-workspace-fix and is not installed here.
#
# The base ONLYOFFICE Workspace installation must already exist on this host.
# This repository is a fork of the official OneClickInstall installer and adds
# the overlay layers from layers/ on top of that base.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORTAL_DIR="/var/www/onlyoffice/WebStudio"
NGINX_INCLUDES="/etc/nginx/includes"

die() { echo "error: $*" >&2; exit 1; }

usage() {
    cat <<'EOF'
Usage: sudo bash install-overlay.sh [--only-mobile | --only-fix]

  --only-mobile   install only the mobile adaptation layer
  --only-fix      install only the unload/short-link layer
  (no flag)       install both layers
EOF
}

[ "$(id -u)" -eq 0 ] || die "run as root: sudo bash install-overlay.sh"
[ -d "$PORTAL_DIR" ] || die "ONLYOFFICE Workspace native installation not found at $PORTAL_DIR; Docker installations are not supported by this overlay"
[ -d "$NGINX_INCLUDES" ] || die "$NGINX_INCLUDES not found (is ONLYOFFICE installed on this host?)"
command -v nginx >/dev/null || die "nginx is required"

MODE="${1:-}"
case "$MODE" in
    "") MODE="all" ;;
    --only-mobile) MODE="mobile" ;;
    --only-fix) MODE="fix" ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

echo "==> ONLYOFFICE Workspace overlay"

if [ "$MODE" = "all" ] || [ "$MODE" = "fix" ]; then
    FILES_TPL="$PORTAL_DIR/Products/Files/js/templatemanager.js"
    [ -f "$FILES_TPL" ] || die "Files module not found: $FILES_TPL"
    if grep -q 'new XSLTProcessor' "$FILES_TPL"; then
        die "installed ONLYOFFICE still uses XSLTProcessor (12.9.0). This overlay targets 12.9.1+; for 12.9.0 use onlyoffice-workspace-fix + onlyoffice-workspace-mobile."
    fi
    if ! grep -q 'XPathEvaluator' "$FILES_TPL"; then
        die "cannot determine the installed ONLYOFFICE Files XSLT implementation; expected 12.9.1+ (XPathEvaluator)."
    fi
    echo "==> layer: unload / short-link"
    bash "$HERE/layers/workspace-fix/install.sh"
fi

if [ "$MODE" = "all" ] || [ "$MODE" = "mobile" ]; then
    echo "==> layer: mobile adaptation"
    bash "$HERE/layers/portal-mobile/install.sh"
fi

# Guard against the stale-install failure mode: the files that matter must
# actually reach the web root and the service directory.
if [ "$MODE" = "all" ] || [ "$MODE" = "fix" ]; then
    SHIM="/var/www/onlyoffice/xslt-polyfill/shortlink-shim.js"
    [ -f "$SHIM" ] || die "$SHIM is missing"
    grep -q 'doc|share' "$SHIM" || die "installed shortlink-shim.js is stale (no doc/share support); check layers/workspace-fix/install.sh"
    [ -s /var/www/onlyoffice/xslt-polyfill/theme-shim.js ] || die "theme-shim.js was not installed"
    [ -s /opt/xslt-service/service.py ] || die "short-link service was not installed"
fi
if [ "$MODE" = "all" ] || [ "$MODE" = "mobile" ]; then
    [ -s /var/www/onlyoffice/portal-mobile/portal-mobile.css ] || die "mobile CSS was not installed"
    [ -s /var/www/onlyoffice/portal-mobile/portal-mobile.js ] || die "mobile JS was not installed"
fi

cat <<'EOF'

Overlay installed.

  mobile layer: /var/www/onlyoffice/portal-mobile/
                /etc/nginx/includes/onlyoffice-communityserver-97-mobile.conf
  unload/short-link layer:
                /opt/xslt-service/service.py
                /etc/nginx/includes/onlyoffice-communityserver-99-polyfill.conf
                /var/www/onlyoffice/xslt-polyfill/

  The XSLTProcessor polyfill is not installed; ONLYOFFICE 12.9.1+ handles
  XSLT itself.

Reload the portal with Ctrl+F5.
Verify short-link support:
  curl -s https://<ваш-портал>/xslt-polyfill/shortlink-shim.js | grep -q 'share=' && echo "shortlink shim: OK"

Update:  git pull --ff-only && sudo bash install-overlay.sh
Remove:  sudo bash uninstall-overlay.sh
EOF
