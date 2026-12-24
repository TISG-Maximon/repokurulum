# repokurulum
import base64
import hashlib
import json
import os
import re
import secrets
import ssl
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

DOSYA_ADI = "repokurulum-anahtarlar.rka"
KAPSAM = "openid email https://www.googleapis.com/auth/drive.appdata"
DURUM = Path.home() / ".repokurulum" / "google.json"


def uclar():
    t = (os.environ.get("REPOKURULUM_GOOGLE_TEST_URL") or "").rstrip("/")
    if t and not re.fullmatch(r"http://(127\.0\.0\.1|localhost):\d{2,5}", t):
        t = ""
    if t:
        return {"yetki": t + "/auth", "token": t + "/token", "drive": t + "/drive/v3", "yukle": t + "/upload/drive/v3"}
    return {"yetki": "https://accounts.google.com/o/oauth2/v2/auth", "token": "https://oauth2.googleapis.com/token",
            "drive": "https://www.googleapis.com/drive/v3", "yukle": "https://www.googleapis.com/upload/drive/v3"}


def istemci(kok):
    test = uclar()["token"].startswith("http://")
    yol = Path((os.environ.get("REPOKURULUM_GOOGLE_ISTEMCI") if test else None) or Path(kok) / "installer" / "google-istemci.json")
    try:
        j = json.loads(yol.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError):
        return None
    j = j.get("installed", j)
    return {"kimlik": j["client_id"], "gizli": j.get("client_secret", "")} if j.get("client_id") else None


def b64url(b):
    return base64.urlsafe_b64encode(b).decode("ascii").rstrip("=")


def _baglam():
    b = ssl.create_default_context()
    if not b.get_ca_certs() and Path("/etc/ssl/cert.pem").exists():
        b.load_verify_locations("/etc/ssl/cert.pem")
    return b


def istek(yontem, url, veri=None, basliklar=None):
    r = urllib.request.Request(url, data=veri, method=yontem, headers=basliklar or {})
    try:
        with urllib.request.urlopen(r, timeout=60, context=_baglam() if url.startswith("https") else None) as y:
            return y.read()
    except urllib.error.HTTPError as e:
        govde = e.read().decode("utf-8", "replace")
        if "invalid_grant" in govde:
            raise RuntimeError("Google baglantisinin suresi doldu ya da izin geri alindi; Google ile yeniden baglan.")
        raise RuntimeError(f"Google istegi basarisiz ({e.code}): {govde[:200]}")


def _form(veri):
    return urllib.parse.urlencode(veri).encode("ascii")


def baglan(kok, eposta):
    ist = istemci(kok)
    if not ist:
        raise RuntimeError("Google baglantisi henuz ayarlanmamis (installer/google-istemci.json yok). Ayrinti: docs/GOOGLE-KURULUM.md")
    u = uclar()
    dogrulayici = b64url(secrets.token_bytes(48))
    meydan = b64url(hashlib.sha256(dogrulayici.encode("ascii")).digest())
    durum = b64url(secrets.token_bytes(16))
    sonuc = {}

    class Isleyici(BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def setup(self):
            super().setup()
            self.request.settimeout(5)

        def do_GET(self):
            q = dict(urllib.parse.parse_qsl(urllib.parse.urlparse(self.path).query))
            tutar = secrets.compare_digest(q.get("state", "").encode(), durum.encode())
            mesaj = "Repo Kurulum: Google girisi tamamlandi. Bu sekmeyi kapatabilirsin."
            if not tutar:
                mesaj = "Repo Kurulum: bu istek tanimadigim bir girise ait."
            elif q.get("error"):
                mesaj = "Repo Kurulum: Google girisi yapilmadi. Terminale donup tekrar deneyebilirsin."
                sonuc["hata"] = re.sub(r"[^A-Za-z0-9_]", "", q["error"])
            elif q.get("code"):
                sonuc["kod"] = q["code"]
            govde = f"<html><head><meta charset='utf-8'></head><body style='font-family:sans-serif;padding:40px'><h2>{mesaj}</h2></body></html>".encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(govde)))
            self.end_headers()
            self.wfile.write(govde)

    sunucu = HTTPServer(("127.0.0.1", 0), Isleyici)
    yonlendir = f"http://127.0.0.1:{sunucu.server_port}"
    q = {"client_id": ist["kimlik"], "redirect_uri": yonlendir, "response_type": "code", "scope": KAPSAM,
         "code_challenge": meydan, "code_challenge_method": "S256", "state": durum, "access_type": "offline",
         "prompt": "consent select_account"}
    if eposta:
        q["login_hint"] = eposta
    url = u["yetki"] + "?" + urllib.parse.urlencode(q, quote_via=urllib.parse.quote)
    if os.environ.get("REPOKURULUM_GOOGLE_TARAYICI") == "yok":
        print("GOOGLE_YETKI_URL " + url, flush=True)
    else:
        print("Tarayicida Google giris sayfasi aciliyor. Acilmazsa bu adresi tarayiciya yapistir:\n" + url, flush=True)
        webbrowser.open(url)
    sunucu.timeout = 1
    bitis = time.time() + 300
    try:
        while "kod" not in sonuc and "hata" not in sonuc and time.time() < bitis:
            sunucu.handle_request()
    finally:
        sunucu.server_close()
    if "hata" in sonuc:
        raise RuntimeError("Google girisi yapilmadi: " + sonuc["hata"])
    if "kod" not in sonuc:
        raise RuntimeError("Google girisi 5 dakika icinde tamamlanmadi.")
    t = json.loads(istek("POST", u["token"], _form({"code": sonuc["kod"], "client_id": ist["kimlik"], "client_secret": ist["gizli"],
                                                     "redirect_uri": yonlendir, "grant_type": "authorization_code", "code_verifier": dogrulayici}),
                         {"Content-Type": "application/x-www-form-urlencoded"}))
    if not t.get("refresh_token"):
        raise RuntimeError("Google yenileme anahtari vermedi; tekrar dene.")
    adres = ""
    if t.get("id_token"):
        p = t["id_token"].split(".")[1]
        adres = json.loads(base64.urlsafe_b64decode(p + "=" * (-len(p) % 4))).get("email", "")
    return {"eposta": adres or eposta, "yenileme": t["refresh_token"], "erisim": t["access_token"]}


def erisim_al(kok, yenileme):
    ist = istemci(kok)
    if not ist:
        raise RuntimeError("Google baglantisi ayarlanmamis (installer/google-istemci.json yok).")
    t = json.loads(istek("POST", uclar()["token"], _form({"refresh_token": yenileme, "client_id": ist["kimlik"],
                                                          "client_secret": ist["gizli"], "grant_type": "refresh_token"}),
                         {"Content-Type": "application/x-www-form-urlencoded"}))
    return t["access_token"]


def dosya_bul(erisim):
    q = urllib.parse.quote(f"name='{DOSYA_ADI}'")
    r = json.loads(istek("GET", uclar()["drive"] + f"/files?spaces=appDataFolder&fields=files(id,modifiedTime)&q={q}",
                         basliklar={"Authorization": "Bearer " + erisim}))
    dosyalar = r.get("files") or []
    return dosyalar[0] if dosyalar else None


def indir(erisim, kimlik):
    return istek("GET", uclar()["drive"] + f"/files/{kimlik}?alt=media", basliklar={"Authorization": "Bearer " + erisim}).decode("utf-8")


def gonder(erisim, kimlik, icerik):
    h = {"Authorization": "Bearer " + erisim}
    if kimlik:
        h["Content-Type"] = "application/json"
        return json.loads(istek("PATCH", uclar()["yukle"] + f"/files/{kimlik}?uploadType=media&fields=id,modifiedTime", icerik.encode("utf-8"), h))
    sinir = "repokurulum" + secrets.token_hex(12)
    ust = json.dumps({"name": DOSYA_ADI, "parents": ["appDataFolder"]})
    govde = (f"--{sinir}\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n{ust}\r\n--{sinir}\r\n"
             f"Content-Type: application/json\r\n\r\n{icerik}\r\n--{sinir}--\r\n").encode("utf-8")
    h["Content-Type"] = f"multipart/related; boundary={sinir}"
    return json.loads(istek("POST", uclar()["yukle"] + "/files?uploadType=multipart&fields=id,modifiedTime", govde, h))


def durum_oku():
    try:
        return json.loads(DURUM.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def durum_yaz(d):
    DURUM.parent.mkdir(parents=True, exist_ok=True)
    yeni = DURUM.with_suffix(".tmp")
    try:
        yeni.unlink()
    except OSError:
        pass
    fd = os.open(yeni, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(d, f, indent=2)
    os.replace(yeni, DURUM)


def kes():
    try:
        DURUM.unlink()
    except OSError:
        pass
