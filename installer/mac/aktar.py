# repokurulum
import base64
import datetime
import hashlib
import hmac
import json
import os

TUR = 200000
TUR_ALT, TUR_UST = 100000, 2000000
BICIM = "repokurulum-anahtar-1"


def akis(anahtar, nonce, veri):
    cikti = bytearray(len(veri))
    for i in range(0, len(veri), 32):
        blok = hmac.new(anahtar, nonce + (i // 32).to_bytes(4, "big"), hashlib.sha256).digest()
        for j, bayt in enumerate(veri[i:i + 32]):
            cikti[i + j] = bayt ^ blok[j]
    return bytes(cikti)


def turet(sifre, tuz, tur):
    k = hashlib.pbkdf2_hmac("sha256", sifre.encode("utf-8"), tuz, tur, 64)
    return k[:32], k[32:]


def zarf_olustur(sifre, ortam):
    if not sifre or len(sifre) < 8:
        raise ValueError("Sifre en az 8 karakter olmali.")
    acik = json.dumps({"repokurulum_aktarim": 1, "tarih": datetime.datetime.now().isoformat(), "ortam": ortam},
                      ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    tuz, nonce = os.urandom(16), os.urandom(16)
    k_sif, k_imza = turet(sifre, tuz, TUR)
    sifreli = akis(k_sif, nonce, acik)
    imza = hmac.new(k_imza, tuz + nonce + sifreli, hashlib.sha256).digest()
    b64 = lambda x: base64.b64encode(x).decode("ascii")
    return json.dumps({"bicim": BICIM, "kdf": "pbkdf2-sha256", "tur": TUR, "tuz": b64(tuz), "nonce": b64(nonce),
                       "veri": b64(sifreli), "imza": b64(imza)}, indent=2)


def zarf_oku(metin, sifre):
    z = json.loads(metin.lstrip("\ufeff"))
    if z.get("bicim") != BICIM:
        raise ValueError("Bu dosya bir Repo Kurulum anahtar dosyasi degil.")
    tuz, nonce, sifreli, imza = (base64.b64decode(z[k]) for k in ("tuz", "nonce", "veri", "imza"))
    try:
        tur = int(z["tur"])
    except (TypeError, ValueError):
        tur = 0
    if not TUR_ALT <= tur <= TUR_UST or len(tuz) != 16 or len(nonce) != 16 or len(imza) != 32:
        raise ValueError("Dosya gecersiz (sifreleme ayari kabul edilmiyor).")
    k_sif, k_imza = turet(sifre, tuz, tur)
    if not hmac.compare_digest(hmac.new(k_imza, tuz + nonce + sifreli, hashlib.sha256).digest(), imza):
        raise ValueError("Sifre yanlis ya da dosya bozuk.")
    return json.loads(akis(k_sif, nonce, sifreli).decode("utf-8"))


def ozet(tablo):
    return hashlib.sha256("\n".join(f"{k}={tablo[k]}" for k in sorted(tablo)).encode("utf-8")).hexdigest()
