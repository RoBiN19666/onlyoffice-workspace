#!/usr/bin/env python3
"""
Companion service for the ONLYOFFICE Workspace browser shims (12.9.1+).

ONLYOFFICE 12.9.1 renders the Files list with its own browser-side XSLT
implementation, so the server-side /transform endpoint that was needed on
12.9.0 is intentionally not provided here.

The only job left is the short-link lookup used by shortlink-shim.js:

    GET /short-link?url=...
        Look up the already-created short code for one share link in the
        portal's `short_links` table, so the share dialog can show and copy
        the short variant again after it is reopened.

    GET /health
        Liveness probe.
"""
import base64
import json
import os
import re
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

# Historical paths: kept so the 12.9.0 overlay can be replaced in place.
DB_CONFIG = "/opt/xslt-service/db.json"
MYSQL_TIMEOUT = 15
INDEX_TTL = 60  # seconds

_index = {"map": {}, "ts": 0.0, "last_attempt": 0.0}
_index_lock = threading.Lock()


# --------------------------------------------------------------- short links


def _b64_to_text(chunk: str):
    """Decode one base64 chunk, tolerating the URL-safe alphabet and padding."""
    s = chunk.replace("-", "+").replace("_", "/")
    s += "=" * (-len(s) % 4)
    try:
        return base64.b64decode(s, validate=False).decode("utf-8", "ignore")
    except Exception:
        return None


def _decode_doc(doc: str):
    """doc holds base64 payload; some old links carry one stray trailing char."""
    for candidate in (doc, doc[:-1] if len(doc) > 1 else ""):
        if not candidate:
            continue
        txt = _b64_to_text(candidate)
        if txt:
            return txt
    return None


def key_from_url(url: str):
    """Extract the link identity from a file or folder share URL.

    Two shapes exist: a normal share link carries {"entry","link"} (entry id +
    link id), a "quick external link" carries just the entry id as a string.
    Both are normalized to one key: "<entry>|<link>" or "quick|<entry>".

    A file share uses the ``doc`` query parameter; a folder share uses
    ``share`` and appends the folder id as a fragment (``#<folderId>``).
    """
    m = re.search(r"[?&](?:doc|share)=([^&#]+)", url or "")
    if not m:
        return None
    txt = _decode_doc(m.group(1))
    if not txt:
        return None
    start, end = txt.find("{"), txt.rfind("}")
    if 0 <= start < end:
        try:
            payload = json.loads(txt[start:end + 1].replace('\\"', '"'))
        except Exception:
            payload = None
        if isinstance(payload, dict) and payload.get("entry") and payload.get("link"):
            return "%s|%s" % (payload["entry"], payload["link"])
    quoted = re.search(r'"([^"]+)"', txt)
    if quoted:
        return "quick|" + quoted.group(1)
    return None


def _db_config():
    with open(DB_CONFIG, "r", encoding="utf-8") as fh:
        return json.load(fh)


def _load_short_links():
    cfg = _db_config()
    env = dict(os.environ, MYSQL_PWD=cfg["password"])
    cmd = [
        "/usr/bin/mysql",
        "-u" + cfg["user"],
        "-h" + cfg["host"],
        "-N", "-B", cfg["database"],
        "-e", "select short, link from short_links",
    ]
    out = subprocess.run(cmd, env=env, capture_output=True,
                         timeout=MYSQL_TIMEOUT, check=True).stdout
    result = {}
    for line in out.decode("utf-8", "ignore").splitlines():
        parts = line.split("\t")
        if len(parts) != 2:
            continue
        short, link = parts[0].strip(), parts[1].strip()
        if not short or not link:
            continue
        key = key_from_url(link)
        if not key:
            continue
        parsed = urlparse(link)
        base = "%s://%s" % (parsed.scheme, parsed.netloc) if parsed.scheme else ""
        result[key] = base + "/sh/" + short
    return result


def short_index(force=False):
    with _index_lock:
        now = time.time()
        if not force and _index["map"] and now - _index["ts"] < INDEX_TTL:
            return _index["map"]
        # Never start more than one DB refresh per second, even when the map is
        # empty because MySQL is unavailable: the browser calls this endpoint
        # synchronously from an XHR response handler.
        if now - _index["last_attempt"] < 1:
            return _index["map"]
        _index["last_attempt"] = now
        try:
            _index["map"] = _load_short_links()
            _index["ts"] = time.time()
        except Exception as exc:  # keep serving the stale map rather than fail
            print("short_links refresh failed: %s" % exc, flush=True)
        return _index["map"]


# --------------------------------------------------------------------- http


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "workspace-overlay/1.0"

    def _send(self, code: int, body: bytes, ctype: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parsed = urlparse(self.path)
        if parsed.path == "/health":
            self._send(200, b"ok", "text/plain; charset=utf-8")
            return
        if parsed.path == "/short-link":
            url = (parse_qs(parsed.query).get("url") or [""])[0]
            key = key_from_url(url)
            found = short_index().get(key) if key else None
            if key and not found:
                # The cached table can be up to INDEX_TTL old. A link shortened a
                # moment ago is not in it yet, so refresh once and retry.
                found = short_index(force=True).get(key)
            if found:
                self._send(200, found.encode("utf-8"), "text/plain; charset=utf-8")
            else:
                self._send(204, b"", "text/plain; charset=utf-8")
            return
        self._send(404, b"not found", "text/plain; charset=utf-8")

    def do_POST(self):
        # The XSLT transform endpoint was removed together with the 12.9.0
        # XSLT layer. Do not leave a POST route that could be mistaken for it.
        self._send(404, b"not found", "text/plain; charset=utf-8")

    def log_message(self, fmt, *args):  # keep journald quiet
        pass


def main() -> None:
    host = "127.0.0.1"
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 5099
    try:
        short_index(force=True)  # warm the cache before the first request
    except Exception:
        pass
    ThreadingHTTPServer((host, port), Handler).serve_forever()


if __name__ == "__main__":
    main()
