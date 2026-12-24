#!/usr/bin/env bash
#
# Mobile adaptation layer for ONLYOFFICE Workspace.
# Installs static files and one nginx include.  Nothing in WebStudio, its
# database, systemd units or the existing nginx includes is modified.
#
set -euo pipefail

WEB_DIR="/var/www/onlyoffice/portal-mobile"
NGINX_INCLUDE="/etc/nginx/includes/onlyoffice-communityserver-97-mobile.conf"
PORTAL_DIR="/var/www/onlyoffice/WebStudio"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root (sudo ./install.sh)"
[ -d "$PORTAL_DIR" ] || die "ONLYOFFICE portal not found at $PORTAL_DIR"
command -v nginx >/dev/null || die "nginx is required"
nginx -V 2>&1 | grep -q -- '--with-http_sub_module' || die "nginx is built without http_sub_module"
[ -d /etc/nginx/includes ] || die "/etc/nginx/includes not found"

echo "==> installing static files"
install -d -m 755 "$WEB_DIR"
install -m 644 "$(dirname "$0")/portal-mobile.css" "$WEB_DIR/portal-mobile.css"
install -m 644 "$(dirname "$0")/portal-mobile.js" "$WEB_DIR/portal-mobile.js"
# Windows editors may add a BOM; nginx and browsers handle it poorly.
for f in "$WEB_DIR/portal-mobile.css" "$WEB_DIR/portal-mobile.js"; do
  sed -i '1s/^\xEF\xBB\xBF//' "$f"
done

echo "==> configuring nginx"
install -m 644 "$(dirname "$0")/nginx/onlyoffice-communityserver-97-mobile.conf" "$NGINX_INCLUDE"
sed -i '1s/^\xEF\xBB\xBF//' "$NGINX_INCLUDE"
nginx -t
systemctl reload nginx

[ -s "$WEB_DIR/portal-mobile.css" ] || die "portal-mobile.css was not installed"
[ -s "$WEB_DIR/portal-mobile.js" ] || die "portal-mobile.js was not installed"

# A local check is only meaningful when the caller knows the portal URL and
# sends the right Host header.  Do not probe 127.0.0.1: on many installations
# that lands on another default server and produces a misleading 404.
if [ -n "${PORTAL_URL:-}" ]; then
  command -v curl >/dev/null || die "curl is required when PORTAL_URL is set"
  for name in portal-mobile.css portal-mobile.js; do
    code="$(curl -sk -o /dev/null -w '%{http_code}' "${PORTAL_URL%/}/portal-mobile/$name" || true)"
    case "$code" in
      200) echo "    $name -> HTTP $code" ;;
      *) die "asset ${PORTAL_URL%/}/portal-mobile/$name is not reachable (HTTP ${code:-none})" ;;
    esac
  done
fi

cat <<'EOF'

Installed.

The layer is active at widths up to 1023 CSS px.  Desktop browsers wider
than that receive the same HTML, but the stylesheet's media query does not
apply and the script does nothing.  DevTools "Responsive" mode works by
width alone, without selecting a touch device.

Reload the portal with Ctrl+F5 (or close the tab and reopen it).
Verify the injection in the HTML of a portal page (or use PORTAL_URL=... when
installing to run the optional asset check).
Rollback: sudo ./uninstall.sh
EOF
