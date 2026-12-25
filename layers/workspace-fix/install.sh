#!/usr/bin/env bash
#
# unload + short-link layer for ONLYOFFICE Workspace 12.9.1+.
#
# ONLYOFFICE 12.9.1 fixed the Files XSLT issue upstream. The 12.9.0
# XSLTProcessor polyfill (and its /transform endpoint) is deliberately not
# installed here; use onlyoffice-workspace-fix for 12.9.0.
#
set -euo pipefail

PORTAL_DIR="/var/www/onlyoffice/WebStudio"
FILES_TPL="$PORTAL_DIR/Products/Files/js/templatemanager.js"
# Historical paths: kept so this layer can replace a 12.9.0 overlay in place.
OPT_DIR="/opt/xslt-service"
WEB_DIR="/var/www/onlyoffice/xslt-polyfill"
NGINX_INCLUDE="/etc/nginx/includes/onlyoffice-communityserver-99-polyfill.conf"
UNIT="/etc/systemd/system/xslt-transform.service"
SERVICE_USER="www-data"
SERVICE_PORT="5099"

die() { echo "error: $*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || die "run as root (sudo ./install.sh)"
[ -d "$PORTAL_DIR" ] || die "ONLYOFFICE portal not found at $PORTAL_DIR"
[ -f "$FILES_TPL" ] || die "Files module not found: $FILES_TPL"
# Refuse to install on 12.9.0: the Files list there still needs the XSLT layer.
if grep -q 'new XSLTProcessor' "$FILES_TPL"; then
  die "installed ONLYOFFICE still uses XSLTProcessor (12.9.0). This layer is for 12.9.1+; for 12.9.0 use onlyoffice-workspace-fix + onlyoffice-workspace-mobile."
fi
if ! grep -q 'XPathEvaluator' "$FILES_TPL"; then
  die "cannot determine the installed ONLYOFFICE Files XSLT implementation; expected 12.9.1+ (XPathEvaluator)."
fi
command -v python3 >/dev/null || die "python3 is required"
python3 -c "import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)" || die "python3 >= 3.7 is required"
command -v mysql >/dev/null || die "mysql client is required: apt-get install -y mysql-client"
command -v curl >/dev/null || die "curl is required for the service health check: apt-get install -y curl"
nginx -V 2>&1 | grep -q -- "--with-http_sub_module" || die "nginx is built without http_sub_module"

echo "==> installing short-link/unload service"
install -d -m 755 "$OPT_DIR" "$WEB_DIR"

# Remove files left by the 12.9.0 XSLT overlay, so an in-place upgrade cannot
# keep serving them.
find "$OPT_DIR" -maxdepth 1 -type f -name '*.xsl' -delete
rm -f "$OPT_DIR/localized.xsl" "$WEB_DIR/xslt-shim.js"

install -m 644 "$(dirname "$0")/service.py" "$OPT_DIR/service.py"
install -m 644 "$(dirname "$0")/unload-shim.js" "$WEB_DIR/unload-shim.js"
install -m 644 "$(dirname "$0")/shortlink-shim.js" "$WEB_DIR/shortlink-shim.js"
install -m 644 "$(dirname "$0")/theme-shim.js" "$WEB_DIR/theme-shim.js"

# A UTF-8 BOM (Windows editors add one) makes nginx reject the config and can
# confuse other parsers, so drop it from everything we install.
for f in "$OPT_DIR/service.py" "$WEB_DIR"/*.js; do
  sed -i '1s/^\xEF\xBB\xBF//' "$f"
done

# DB credentials for the short-link index. Parsed from the portal's own
# connection string so we never ask the admin to retype them.
DB_CONF_SRC="$PORTAL_DIR/web.connections.config"
if [ -f "$DB_CONF_SRC" ]; then
  echo "==> reading portal database credentials"
  python3 - "$DB_CONF_SRC" "$OPT_DIR/db.json" <<'PY'
import json, re, sys
raw = open(sys.argv[1], encoding="utf-8", errors="ignore").read()
m = re.search(r'connectionString="([^"]+)"', raw)
if not m:
    raise SystemExit("connectionString not found")
parts = dict(kv.split("=", 1) for kv in m.group(1).split(";") if "=" in kv)
json.dump({
    "host": parts.get("Server", "127.0.0.1"),
    "user": parts.get("User ID", "root"),
    "password": parts.get("Password", ""),
    "database": parts.get("Database", "onlyoffice"),
}, open(sys.argv[2], "w"))
PY
  chown root:"$SERVICE_USER" "$OPT_DIR/db.json"
  chmod 640 "$OPT_DIR/db.json"
else
  echo "warning: $DB_CONF_SRC not found; short-link shim will run without the map" >&2
fi

echo "==> installing systemd unit"
install -m 644 "$(dirname "$0")/systemd/xslt-transform.service" "$UNIT"
sed -i '1s/^\xEF\xBB\xBF//' "$UNIT"
sed -i "s/__PORT__/$SERVICE_PORT/" "$UNIT"
systemctl daemon-reload
systemctl enable xslt-transform >/dev/null 2>&1 || true
systemctl restart xslt-transform

echo "==> configuring nginx"
install -m 644 "$(dirname "$0")/nginx/onlyoffice-polyfill.conf" "$NGINX_INCLUDE"
sed -i '1s/^\xEF\xBB\xBF//' "$NGINX_INCLUDE"
nginx -t
systemctl reload nginx

sleep 1
health="$(curl -sS -m 5 "http://127.0.0.1:$SERVICE_PORT/health" || true)"
[ "$health" = "ok" ] || die "service did not come up (health='$health')"

cat <<EOF

Installed.

XSLTProcessor polyfill is not installed: ONLYOFFICE 12.9.1+ handles XSLT
itself. This layer only installs the unload shim and the short-link memory.

Just reload the portal with Ctrl+F5.

Rollback: sudo ./uninstall.sh
EOF
