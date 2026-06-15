"""Tiny OpenAI-compatible proxy that injects Authorization for router APIs."""
from __future__ import annotations

import http.server
import os
import sys
import urllib.error
import urllib.request


BASE_URL = os.environ.get("ROUTER_BASE_URL", "https://openrouter.ai/api/v1").rstrip("/")
API_KEY = os.environ.get("ROUTER_API_KEY", "")
PORT = int(os.environ.get("ROUTER_PROXY_PORT", "8765"))


class Proxy(http.server.BaseHTTPRequestHandler):
    def _forward(self) -> None:
        if not API_KEY:
            self.send_error(500, "ROUTER_API_KEY is missing")
            return

        path = self.path
        if path.startswith("/v1/"):
            path = path[3:]
        target = BASE_URL + path
        body = self.rfile.read(int(self.headers.get("Content-Length", "0") or "0"))

        headers = {
            "Authorization": "Bearer " + API_KEY,
            "Content-Type": self.headers.get("Content-Type", "application/json"),
            "Accept": self.headers.get("Accept", "application/json"),
            "Accept-Language": "en-US,en;q=0.9",
            "User-Agent": "Mozilla/5.0",
            "HTTP-Referer": "http://localhost/observathon",
            "X-Title": "observathon",
        }
        req = urllib.request.Request(target, data=body if body else None, headers=headers, method=self.command)

        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                data = resp.read()
                self.send_response(resp.status)
                for key, value in resp.headers.items():
                    if key.lower() not in {"transfer-encoding", "connection", "content-encoding"}:
                        self.send_header(key, value)
                self.end_headers()
                self.wfile.write(data)
        except urllib.error.HTTPError as exc:
            data = exc.read()
            self.send_response(exc.code)
            self.send_header("Content-Type", exc.headers.get("Content-Type", "application/json"))
            self.end_headers()
            self.wfile.write(data)
        except Exception as exc:
            self.send_error(502, repr(exc))

    def do_GET(self) -> None:
        self._forward()

    def do_POST(self) -> None:
        self._forward()

    def log_message(self, fmt: str, *args) -> None:
        sys.stderr.write("[router-proxy] " + (fmt % args) + "\n")


if __name__ == "__main__":
    print(f"router proxy listening on 127.0.0.1:{PORT} -> {BASE_URL}", flush=True)
    http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Proxy).serve_forever()
