"""Static HTTP server with no-cache & microphone permissions policy for Flutter Web preview."""

from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

WEB_DIR = Path(r"d:\DSAI\Energy_up-main\build\web")


class NoCacheHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(WEB_DIR), **kwargs)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
        self.send_header("Pragma", "no-cache")
        self.send_header("Expires", "0")
        self.send_header("Permissions-Policy", "microphone=(self), autoplay=(self)")
        super().end_headers()


if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", 8080), NoCacheHandler)
    print(f"Serving {WEB_DIR} on http://127.0.0.1:8080 (no-cache, mic allowed)", flush=True)
    server.serve_forever()
