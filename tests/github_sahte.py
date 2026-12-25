import json
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ISSUES = [{"number": 1, "title": "[repo-oneri] zaten/var"}]


class Isleyici(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def gonder(self, kod, veri):
        b = json.dumps(veri).encode()
        self.send_response(kod)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        yol = self.path.split("?")[0].lower()
        if yol in ("/repos/tisg-maximon/repokurulum/issues", "/durum"):
            return self.gonder(200, ISSUES)
        if yol in ("/repos/octocat/hello-world", "/repos/zaten/var"):
            return self.gonder(200, {"private": False})
        self.gonder(404, {"message": "Not Found"})

    def do_POST(self):
        v = json.loads(self.rfile.read(int(self.headers.get("Content-Length") or 0)))
        if self.headers.get("Authorization") != "Bearer ghp_yazabilir1234567890":
            return self.gonder(403, {"message": "Resource not accessible"})
        ISSUES.append({"number": len(ISSUES) + 1, "title": v["title"], "body": v["body"]})
        self.gonder(201, {"number": len(ISSUES), "html_url": f"https://github.com/ornek/{len(ISSUES)}"})


ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Isleyici).serve_forever()
