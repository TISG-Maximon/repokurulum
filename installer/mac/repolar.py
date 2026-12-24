# repokurulum
import datetime
import json
import os
import re
import subprocess
from pathlib import Path

DOSYA = Path.home() / ".repokurulum" / "repolarim.json"
URL_DESENI = re.compile(r"(https://[A-Za-z0-9.-]+(:\d+)?/[A-Za-z0-9._~/-]+|git@[A-Za-z0-9.-]+:[A-Za-z0-9._~/-]+|ssh://[A-Za-z0-9@._~:/-]+)")


def oku():
    try:
        v = json.loads(DOSYA.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        v = {}
    v.setdefault("repolar", [])
    v.setdefault("yonetilen_dizinler", [])
    v["repolar"] = [r for r in v["repolar"] if isinstance(r, dict) and r.get("ad")]
    return v


def kaydet(v):
    DOSYA.parent.mkdir(parents=True, exist_ok=True)
    DOSYA.write_text(json.dumps(v, ensure_ascii=False, indent=2), encoding="utf-8")


def url_gecerli(url):
    return bool(URL_DESENI.fullmatch(url or ""))


def ad_uret(metin):
    t = re.split(r"[/:]", (metin or "").strip().rstrip("/"))[-1]
    t = re.sub(r"\.git$", "", t).lower()
    return re.sub(r"[^a-z0-9._-]+", "-", t).strip("-.")


def varsayilan_klasor(ad):
    return str(Path.home() / "ClaudeProjeler" / "repolar" / ad)


def bul(v, ad):
    return next((r for r in v["repolar"] if r["ad"] == ad), None)


def ekle(url, ad="", talimat="", claude=True, glm=True, klasor="", dal=""):
    url = (url or "").strip()
    if not url_gecerli(url):
        raise ValueError("Gecersiz repo adresi. https://github.com/sahip/repo ya da git@... bicimi kullan.")
    ad = ad_uret(ad or url)
    if not ad:
        raise ValueError("Repo adi bos.")
    if dal and not re.fullmatch(r"[A-Za-z0-9._/-]{1,100}", dal):
        raise ValueError("Gecersiz dal adi.")
    klasor = str(Path(os.path.expanduser(klasor or varsayilan_klasor(ad))).resolve())
    v = oku()
    eski = bul(v, ad)
    r = {"ad": ad, "url": url, "klasor": klasor, "dal": dal, "talimat": (talimat or "").strip(), "claude": claude, "glm": glm,
         "eklendi": eski["eklendi"] if eski else datetime.datetime.now().isoformat(timespec="seconds")}
    v["repolar"] = [r if x["ad"] == ad else x for x in v["repolar"]] if eski else v["repolar"] + [r]
    kaydet(v)
    return r


def indir(r):
    k = Path(r["klasor"])
    if (k / ".git").exists():
        return subprocess.run(["git", "-C", str(k), "pull", "--ff-only"]).returncode
    if k.exists() and any(k.iterdir()):
        print(f"Klasor dolu ve git reposu degil, indirilmedi: {k}")
        return 1
    k.parent.mkdir(parents=True, exist_ok=True)
    a = ["git", "clone"] + (["--branch", r["dal"]] if r.get("dal") else []) + ["--", r["url"], str(k)]
    return subprocess.run(a).returncode


def sil(ad, klasoru_sil=False):
    v = oku()
    r = bul(v, ad)
    if not r:
        return False
    v["repolar"] = [x for x in v["repolar"] if x["ad"] != ad]
    kaydet(v)
    k = Path(r["klasor"])
    if klasoru_sil and (k / ".git").exists():
        import shutil
        shutil.rmtree(k, ignore_errors=True)
    return True


def izinleri_esitle():
    v = oku()
    istenen = [r["klasor"] for r in v["repolar"] if r.get("claude") and Path(r["klasor"]).exists()]
    yol = Path.home() / ".claude" / "settings.json"
    try:
        ayar = json.loads(yol.read_text(encoding="utf-8")) if yol.exists() and yol.read_text(encoding="utf-8").strip() else {}
    except ValueError:
        return False
    izin = ayar.setdefault("permissions", {})
    mevcut = list(izin.get("additionalDirectories") or [])
    yeni = list(dict.fromkeys([d for d in mevcut if d not in v["yonetilen_dizinler"]] + istenen))
    if yeni != mevcut:
        izin["additionalDirectories"] = yeni
        yol.parent.mkdir(parents=True, exist_ok=True)
        yol.write_text(json.dumps(ayar, ensure_ascii=False, indent=2), encoding="utf-8")
    v["yonetilen_dizinler"] = istenen
    kaydet(v)
    return True


def kural_bolumu(cfg):
    liste = oku()["repolar"]
    if not liste:
        return ""
    s = ["", "## " + cfg.get("repo_kural_basligi", "Kendi repoların"), cfg.get("repo_kural_aciklama", ""), ""]
    for r in liste:
        erisim = [x for x, a in (("Claude", r.get("claude")), ("GLM", r.get("glm"))) if a]
        durum = "indirildi" if (Path(r["klasor"]) / ".git").exists() else "henuz indirilmedi"
        s += ["### " + r["ad"], f"- Klasor: `{r['klasor']}` ({durum})",
              "- Kaynak: " + r["url"] + (f" (dal: {r['dal']})" if r.get("dal") else ""),
              "- Erisim: " + (", ".join(erisim) or "kapali"),
              "- Nasil kullanilacak: " + (re.sub(r"\s*\n\s*", " ", r.get("talimat") or "") or "talimat yok; yalniz oku."), ""]
    return "\n".join(s).rstrip() + "\n"


def icerik(r):
    k = Path(r["klasor"])
    s = [f"Repo: {r['ad']}", f"Kaynak: {r['url']}", f"Klasor: {k}", f"Talimat: {r.get('talimat') or '(yok)'}", ""]
    if not (k / ".git").exists():
        return "\n".join(s + ["Henuz indirilmedi."])
    son = subprocess.run(["git", "-C", str(k), "log", "-1", "--format=%h  %ad  %an%n%s", "--date=short"], capture_output=True, text=True).stdout.strip()
    if son:
        s += ["Son degisiklik:"] + ["  " + x for x in son.splitlines()] + [""]
    s.append("Dosyalar (ilk iki duzey):")
    atla = {".git", "node_modules", ".venv", "__pycache__"}
    for o in sorted((x for x in k.iterdir() if x.name not in atla), key=lambda x: (not x.is_dir(), x.name))[:250]:
        s.append("  " + o.name + ("/" if o.is_dir() else ""))
        if o.is_dir():
            for a in sorted((x for x in o.iterdir() if x.name not in atla), key=lambda x: (not x.is_dir(), x.name))[:25]:
                s.append("      " + a.name + ("/" if a.is_dir() else ""))
    for ad in ("README.md", "readme.md", "README", "CLAUDE.md"):
        f = k / ad
        if f.is_file():
            s += ["", f"----- {ad} (ilk 80 satir) -----"] + f.read_text(encoding="utf-8", errors="replace").splitlines()[:80]
            break
    return "\n".join(s)
