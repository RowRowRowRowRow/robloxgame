"""Serves art/hammer_v2/bake.html and saves the PNGs it posts to art/exports/hammer/v2/fx/."""
import http.server, functools
from pathlib import Path
A = Path(__file__).resolve().parents[1]; OUT = A/"exports/hammer/v2/fx"; OUT.mkdir(parents=True, exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def do_POST(self):
        name = Path(self.path).name
        if not name.endswith(".png"): return self.send_error(400)
        (OUT/name).write_bytes(self.rfile.read(int(self.headers["Content-Length"]))); self.send_response(200); self.end_headers()
http.server.ThreadingHTTPServer(("127.0.0.1", 8792), functools.partial(H, directory=str(A/"hammer_v2"))).serve_forever()
