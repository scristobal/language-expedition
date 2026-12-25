"""Serves a folder to this computer only. Files are sent as they are."""
import functools
import hashlib
import http.server
import os
import sys

folder, port = sys.argv[1], int(sys.argv[2])


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = http.server.SimpleHTTPRequestHandler.extensions_map | {
        ".wasm": "application/wasm", ".js": "text/javascript", ".zst": "application/octet-stream",
    }

    def tag(self):
        """Says which file this is. A new build has another path in the store, so it gets other tags."""
        path = self.translate_path(self.path)
        path = os.path.realpath(os.path.join(path, "index.html") if os.path.isdir(path) else path)
        try:
            about = os.stat(path)
        except OSError:
            return None
        return '"%s"' % hashlib.sha256(f"{path} {about.st_size} {about.st_mtime_ns}".encode()).hexdigest()[:24]

    def send_head(self):
        # Everything in the store is dated 1970. If browsers could ask by date, they would
        # hear that nothing changed, and show what was on this port before.
        del self.headers["If-Modified-Since"]
        tag = self.tag()
        if tag and tag in self.headers.get("If-None-Match", ""):
            self.send_response(304)
            self.end_headers()
            return None
        return super().send_head()

    def send_header(self, name, value):
        if name != "Last-Modified":
            super().send_header(name, value)

    def end_headers(self):
        # The names of these files change when their contents do.
        self.send_header("Cache-Control", "max-age=86400" if self.path.startswith(("/machine/files/", "/machine/pc/parts/")) else "no-cache")
        if tag := self.tag():
            self.send_header("ETag", tag)
        # Browsers only let a page use threads, which the 64-bit machine needs, if
        # it's kept apart from other websites.
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()

    def log_message(self, *args):
        pass


class Server(http.server.ThreadingHTTPServer):
    # A page opens more connections at once than the default of 5.
    request_queue_size = 128


try:
    server = Server(("127.0.0.1", port), functools.partial(Handler, directory=folder))
except OSError as error:
    sys.exit(f"Can't use port {port}: {error.strerror}. If another copy is still running, stop that one first.")
try:
    server.serve_forever()
except KeyboardInterrupt:
    pass
