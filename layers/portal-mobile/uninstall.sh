#!/usr/bin/env bash
#
# Removes the mobile adaptation layer and restores the portal to its previous
# HTML.  Nothing outside the include and the static directory is touched.
#
set -euo pipefail

WEB_DIR="/var/www/onlyoffice/portal-mobile"
NGINX_INCLUDE="/etc/nginx/includes/onlyoffice-communityserver-97-mobile.conf"

die() { echo "error: $*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || die "run as root (sudo ./uninstall.sh)"

[ "$WEB_DIR" = "/var/www/onlyoffice/portal-mobile" ] || die "unexpected WEB_DIR"
[ "$NGINX_INCLUDE" = "/etc/nginx/includes/onlyoffice-communityserver-97-mobile.conf" ] || die "unexpected NGINX_INCLUDE"

echo "==> removing nginx include"
rm -f "$NGINX_INCLUDE"
nginx -t
systemctl reload nginx

echo "==> removing static files"
rm -rf -- "$WEB_DIR"

echo "Done. Reload the portal on the phone to drop the injected stylesheet and script."
