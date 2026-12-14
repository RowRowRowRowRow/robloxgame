"""Serve src/ to Roblox Studio for tools/studio_sync.luau.

    python tools/studio_sync.py            # serves 127.0.0.1:8765, exits after 120 s without requests

GET /manifest -> JSON list of {"path": "server/Match.luau", "bytes": n}, where bytes is the
size with CR removed (what Studio's Source length will be). GET /<path> -> the file, CR removed.
"""

import http.server
import json
import pathlib
import sys
import threading
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent / "src"
PORT = 8765
IDLE_EXIT = 120
last_request = time.monotonic()


def read(path: pathlib.Path) -> bytes:
    return path.read_bytes().replace(b"\r", b"")


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        global last_request
        last_request = time.monotonic()
        if self.path == "/manifest":
            files = sorted(ROOT.rglob("*.luau"))
            body = json.dumps(
                [{"path": f.relative_to(ROOT).as_posix(), "bytes": len(read(f))} for f in files]
            ).encode()
        else:
            target = (ROOT / self.path.lstrip("/")).resolve()
            if ROOT not in target.parents or not target.is_file():
                self.send_error(404)
                return
            body = read(target)
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def watchdog(server):
    while time.monotonic() - last_request < IDLE_EXIT:
        time.sleep(2)
    server.shutdown()


if __name__ == "__main__":
    server = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    threading.Thread(target=watchdog, args=(server,), daemon=True).start()
    print(f"serving {ROOT} on 127.0.0.1:{PORT}", flush=True)
    server.serve_forever()
    sys.exit(0)
