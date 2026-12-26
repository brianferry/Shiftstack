#!/usr/bin/env python3
"""Serves build/web locally the way a static host should.

  python3 tools/serve_web.py [port]     then open http://127.0.0.1:8060/

Sends .wasm as application/wasm and serves the precompressed .gz copies with
Content-Encoding: gzip when the browser accepts it. /embed_test.html is a
page that embeds the game in an iframe (tools/embed_test.html), to check that
it works embedded. Only listens on 127.0.0.1.
"""

import http.server
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "web")
EMBED = os.path.join(os.path.dirname(os.path.abspath(__file__)), "embed_test.html")
TYPES = {
    ".wasm": "application/wasm",
    ".js": "text/javascript",
    ".pck": "application/octet-stream",
    ".html": "text/html; charset=utf-8",
    ".png": "image/png",
}


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def do_GET(self):
        path = self.path.split("?", 1)[0]
        if path == "/":
            path = "/index.html"
        if path == "/embed_test.html":
            return self._send(EMBED, ".html", gzip=False)
        local = os.path.normpath(os.path.join(ROOT, path.lstrip("/")))
        if not local.startswith(os.path.normpath(ROOT)) or not os.path.isfile(local):
            return self.send_error(404)
        ext = os.path.splitext(local)[1]
        accepts = "gzip" in self.headers.get("Accept-Encoding", "")
        if accepts and os.path.isfile(local + ".gz"):
            return self._send(local + ".gz", ext, gzip=True)
        return self._send(local, ext, gzip=False)

    def _send(self, file, ext, gzip):
        with open(file, "rb") as f:
            data = f.read()
        self.send_response(200)
        self.send_header("Content-Type", TYPES.get(ext, "application/octet-stream"))
        if gzip:
            self.send_header("Content-Encoding", "gzip")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        self.wfile.write(data)


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8060
    if not os.path.isfile(os.path.join(ROOT, "index.html")):
        sys.exit("serve_web.py: no build yet; run tools/export_web.sh first")
    print(f"Serving build/web on http://127.0.0.1:{port}/  (embed test: /embed_test.html)")
    http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()


if __name__ == "__main__":
    main()
