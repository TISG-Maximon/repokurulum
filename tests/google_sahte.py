import base64
import json
import sys
import threading
import urllib.parse
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DOSYALAR = {}
SAYAC = [0]
KILIT = threading.Lock()
EPOSTA = "deneme@gmail.com"


def jwt(veri):
    p = lambda d: base64.urlsafe_b64encode(json.dumps(d).encode()).decode().rstrip("=")
    return p({"alg": "none"}) + "." + p(veri) + ".imza"


def zaman():
    SAYAC[0] += 1
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.") + f"{SAYAC[0]:03d}Z"


class Isleyici(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def gonder(self, kod, govde, tur="application/json"):
        b = govde if isinstance(govde, bytes) else json.dumps(govde).encode()
        self.send_response(kod)
        self.send_header("Content-Type", tur)
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def govde(self):
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n) if n else b""

    def yetkili(self):
        if not (self.headers.get("Authorization") or "").startswith("Bearer erisim-"):
            self.gonder(401, {"error": "yetkisiz"})
            return False
        return True

    def do_POST(self):
        u = urllib.parse.urlparse(self.path)
        if u.path == "/token":
            f = dict(urllib.parse.parse_qsl(self.govde().decode()))
            if f.get("grant_type") == "authorization_code":
                if f.get("code") != "sahte-kod" or not f.get("code_verifier") or not f.get("client_secret"):
                    return self.gonder(400, {"error": "invalid_grant"})
                return self.gonder(200, {"access_token": "erisim-1", "refresh_token": "yenileme-1", "id_token": jwt({"email": EPOSTA})})
            if f.get("grant_type") == "refresh_token":
                if f.get("refresh_token") != "yenileme-1":
                    return self.gonder(400, {"error": "invalid_grant"})
                return self.gonder(200, {"access_token": "erisim-2"})
            return self.gonder(400, {"error": "unsupported_grant_type"})
        if u.path == "/upload/drive/v3/files" and self.yetkili():
            b = self.govde()
            sinir = self.headers.get("Content-Type", "").split("boundary=")[-1].encode()
            parcalar = [p for p in b.split(b"--" + sinir) if p.strip() not in (b"", b"--")]
            ust = json.loads(parcalar[0].split(b"\r\n\r\n", 1)[1].strip())
            icerik = parcalar[1].split(b"\r\n\r\n", 1)[1].rstrip(b"\r\n")
            with KILIT:
                kimlik = f"d{len(DOSYALAR) + 1}"
                DOSYALAR[kimlik] = {"name": ust["name"], "parents": ust.get("parents"), "icerik": icerik, "modifiedTime": zaman()}
            return self.gonder(200, {"id": kimlik, "modifiedTime": DOSYALAR[kimlik]["modifiedTime"]})
        self.gonder(404, {"error": "yok"})

    def do_PATCH(self):
        u = urllib.parse.urlparse(self.path)
        if u.path.startswith("/upload/drive/v3/files/") and self.yetkili():
            kimlik = u.path.rsplit("/", 1)[1]
            if kimlik not in DOSYALAR:
                return self.gonder(404, {"error": "yok"})
            with KILIT:
                DOSYALAR[kimlik]["icerik"] = self.govde()
                DOSYALAR[kimlik]["modifiedTime"] = zaman()
            return self.gonder(200, {"id": kimlik, "modifiedTime": DOSYALAR[kimlik]["modifiedTime"]})
        self.gonder(404, {"error": "yok"})

    def do_GET(self):
        u = urllib.parse.urlparse(self.path)
        q = dict(urllib.parse.parse_qsl(u.query))
        if u.path == "/durum":
            return self.gonder(200, {k: {"name": v["name"], "parents": v["parents"], "icerik": v["icerik"].decode()} for k, v in DOSYALAR.items()})
        if u.path == "/drive/v3/files" and self.yetkili():
            if q.get("spaces") != "appDataFolder":
                return self.gonder(400, {"error": "spaces"})
            ad = q.get("q", "").split("'")[1] if "'" in q.get("q", "") else None
            return self.gonder(200, {"files": [{"id": k, "modifiedTime": v["modifiedTime"]} for k, v in DOSYALAR.items() if v["name"] == ad]})
        if u.path.startswith("/drive/v3/files/") and self.yetkili():
            kimlik = u.path.rsplit("/", 1)[1]
            if q.get("alt") == "media" and kimlik in DOSYALAR:
                return self.gonder(200, DOSYALAR[kimlik]["icerik"], "application/octet-stream")
        self.gonder(404, {"error": "yok"})


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 8765), Isleyici).serve_forever()
