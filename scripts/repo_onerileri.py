# /// script
# requires-python = ">=3.10"
# ///
# repokurulum
import json
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

KOK = Path(__file__).resolve().parents[1]
KATALOG = KOK / "installer" / "repo-katalogu.json"
DEPO = "TISG-Maximon/repokurulum"
BASLIK = re.compile(r"^\[repo-oneri\] ([A-Za-z0-9-]{1,39}/[A-Za-z0-9._-]{1,100})$")
DURUMLAR = {"incelendi", "dikkat", "reddedildi"}
ALANLAR = {"repo": 140, "ad": 100, "amac": 400, "nasil": 600, "durum": 20, "not": 400, "tarih": 10}


def api(yol):
    try:
        r = subprocess.run(["gh", "api", yol], capture_output=True, text=True, encoding="utf-8", timeout=60)
        if r.returncode == 0:
            return json.loads(r.stdout)
        if "404" in r.stderr:
            return None
    except (OSError, subprocess.TimeoutExpired):
        pass
    try:
        q = urllib.request.Request("https://api.github.com/" + yol, headers={"User-Agent": "repokurulum"})
        with urllib.request.urlopen(q, timeout=30) as y:
            return json.load(y)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise


def katalog():
    return json.loads(KATALOG.read_text(encoding="utf-8"))


def ayikla(issues, bilinen):
    yeni, gorulen = [], set(bilinen)
    for i in issues:
        if "pull_request" in i:
            continue
        m = BASLIK.match((i.get("title") or "").strip())
        if not m or m.group(1).lower() in gorulen:
            continue
        gorulen.add(m.group(1).lower())
        yeni.append({"repo": m.group(1).lower(), "oneri": i["number"], "tarih": (i.get("created_at") or "")[:10]})
    return yeni


def yeni():
    issues, sayfa = [], 1
    while sayfa <= 20:
        p = api(f"repos/{DEPO}/issues?state=open&sort=created&direction=asc&per_page=100&page={sayfa}") or []
        issues += p
        if len(p) < 100:
            break
        sayfa += 1
    sonuc = ayikla(issues, {r["repo"].lower() for r in katalog()["repolar"]})
    for s in sonuc:
        b = api("repos/" + s["repo"])
        if not b or b.get("private"):
            s["erisim"] = "yok"
            continue
        s.update(erisim="var", aciklama=b.get("description"), lisans=(b.get("license") or {}).get("spdx_id"),
                 yildiz=b.get("stargazers_count"), arsiv=b.get("archived"), dil=b.get("language"),
                 son_itme=(b.get("pushed_at") or "")[:10], olusturma=(b.get("created_at") or "")[:10])
    print(json.dumps(sonuc, ensure_ascii=False, indent=2))
    return 0


def denetle(k):
    hata, gorulen = [], set()
    for n, r in enumerate(k.get("repolar") or []):
        ad = str(r.get("repo") or f"#{n}")
        if not re.fullmatch(r"[a-z0-9-]{1,39}/[a-z0-9._-]{1,100}", ad):
            hata.append(f"{ad}: repo 'sahip/ad' biciminde ve kucuk harf olmali")
        if ad in gorulen:
            hata.append(f"{ad}: iki kez var")
        gorulen.add(ad)
        if r.get("durum") not in DURUMLAR:
            hata.append(f"{ad}: durum {sorted(DURUMLAR)} olmali")
        fazla = set(r) - set(ALANLAR) - {"oneri"}
        if fazla:
            hata.append(f"{ad}: izin verilmeyen alan {sorted(fazla)}")
        for a, uz in ALANLAR.items():
            v = r.get(a, "")
            if not isinstance(v, str) or len(v) > uz or re.search(r"[\x00-\x1f]", v):
                hata.append(f"{ad}: {a} metin olmali, en fazla {uz} karakter, tek satir")
        for a in ("ad", "amac") + (("nasil",) if r.get("durum") != "reddedildi" else ("not",)):
            if not r.get(a):
                hata.append(f"{ad}: {a} bos")
    return hata


def kontrol():
    hata = denetle(katalog())
    for h in hata:
        print("HATA", h)
    print("SONUC:", "HATALI" if hata else f"TAMAM ({len(katalog()['repolar'])} repo)")
    return 1 if hata else 0


def sina():
    i = lambda n, t, **k: {"number": n, "title": t, "created_at": "2026-12-25T00:00:00Z", **k}
    s = ayikla([i(1, "[repo-oneri] A/B"), i(2, "[repo-oneri] a/b"), i(3, "[repo-oneri] x/y; rm -rf /"), i(4, "baska"),
                i(5, "[repo-oneri] c/d", pull_request={}), i(6, "[repo-oneri] bilinen/repo"), i(7, "[repo-oneri] e/f.js")], {"bilinen/repo"})
    assert [x["repo"] for x in s] == ["a/b", "e/f.js"], s
    iyi = {"repo": "a/b", "ad": "B", "amac": "x", "nasil": "y", "durum": "incelendi", "oneri": 1, "tarih": "2026-12-25"}
    assert denetle({"repolar": [iyi]}) == []
    for bozuk in ({"kur": "x"}, {"durum": "kur"}, {"nasil": "a\nb"}, {"repo": "../x"}, {"amac": ""}, {"amac": "x" * 401}):
        assert denetle({"repolar": [{**iyi, **bozuk}]}), bozuk
    print("SINAMA TAMAM")
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    islem = {"yeni": yeni, "kontrol": kontrol, "sina": sina}.get(sys.argv[1] if len(sys.argv) > 1 else "")
    sys.exit(islem() if islem else "kullanim: repo_onerileri.py yeni|kontrol|sina")
