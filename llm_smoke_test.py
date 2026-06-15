from __future__ import annotations

import json
import os
import urllib.error
import urllib.request


def load_env(path=".env"):
    if not os.path.exists(path):
        return
    with open(path, encoding="utf-8") as f:
        for raw in f:
            line = raw.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


load_env()

LLM_KEY = os.getenv("LLM_KEY", "")
LLM_MODEL = os.getenv("LLM_MODEL", "deepseek-v4-flash")
LLM_URL = os.getenv("LLM_URL", "https://opencode.ai/zen/go/v1").rstrip("/")

headers = {
    "Authorization": f"Bearer {LLM_KEY}",
    "Content-Type": "application/json",
    "Accept": "application/json",
    "User-Agent": "Mozilla/5.0",
}


def request(method, url, body=None):
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.status, resp.read().decode("utf-8", "replace")


def pretty_print_response(title, status, body):
    print(f"\n== {title}")
    print(f"status: {status}")
    print(body[:2000])


print("Testing base URL:", LLM_URL)
print("Testing model:", LLM_MODEL)
print("Key present:", bool(LLM_KEY))

try:
    status, body = request("GET", f"{LLM_URL}/models")
    pretty_print_response("GET /models", status, body)
except urllib.error.HTTPError as e:
    pretty_print_response("GET /models", e.code, e.read().decode("utf-8", "replace"))
except Exception as e:
    print("\n== GET /models")
    print("error:", type(e).__name__, str(e))

payload = {
    "model": LLM_MODEL,
    "messages": [{"role": "user", "content": "Reply with exactly: ok"}],
    "temperature": 0,
    "max_tokens": 16,
}

try:
    status, body = request(
        "POST",
        f"{LLM_URL}/chat/completions",
        json.dumps(payload).encode("utf-8"),
    )
    pretty_print_response("POST /chat/completions", status, body)
except urllib.error.HTTPError as e:
    pretty_print_response("POST /chat/completions", e.code, e.read().decode("utf-8", "replace"))
except Exception as e:
    print("\n== POST /chat/completions")
    print("error:", type(e).__name__, str(e))
