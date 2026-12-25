# repokurulum
import datetime
import json
import os
import re
import subprocess
import urllib.parse
import webbrowser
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


def kimlik(url):
    m = re.fullmatch(r"(?:https://(?:www\.)?github\.com/|git@github\.com:|ssh://git@github\.com/)([A-Za-z0-9-]{1,39})/([A-Za-z0-9._-]{1,100}?)(?:\.git)?/?", url or "")
    return f"{m.group(1)}/{m.group(2)}".lower() if m else ""


def katalog_kaydi(url):
    k = kimlik(url)
    try:
        liste = json.loads((Path(__file__).resolve().parents[1] / "repo-katalogu.json").read_text(encoding="utf-8")).get("repolar") or []
    except (OSError, ValueError):
        return {}
    return next((x for x in liste if k and x.get("repo") == k), {})


def talimati(r):
    return r.get("talimat") or katalog_kaydi(r["url"]).get("nasil") or ""


def _curl(url, *ek):
    p = subprocess.run(["curl", "-sS", "--max-time", "15", "-H", "User-Agent: repokurulum", "-w", "\n%{http_code}", *ek, url],
                       capture_output=True, text=True)
    govde, _, kod = p.stdout.rpartition("\n")
    try:
        return int(kod or 0), json.loads(govde)
    except ValueError:
        return 0, None


def oner(r):
    k = kimlik(r["url"])
    if not k:
        return "Oneri gonderilmedi: yalniz GitHub repolari onerilir."
    if katalog_kaydi(r["url"]):
        return "Bu repo zaten incelenmis."
    api, test = "https://api.github.com", os.environ.get("REPOKURULUM_GITHUB_TEST_URL") or ""
    if re.fullmatch(r"http://127\.0\.0\.1:\d{2,5}", test):
        api = test
    kod, b = _curl(f"{api}/repos/{k}")
    if kod != 200 or not isinstance(b, dict) or b.get("private") is not False:
        return f"Oneri gonderilmedi: {k} herkese acik degil ya da dogrulanamadi."
    depo, baslik = "TISG-Maximon/repokurulum", f"[repo-oneri] {k}"
    govde = f"Repo Kurulum > Repolarim ile eklendi: https://github.com/{k}"
    kod, liste = _curl(f"{api}/repos/{depo}/issues?state=all&per_page=100")
    if kod == 200 and any(i.get("title") == baslik for i in liste or []):
        return f"Bu repo zaten onerilmis: {k}"
    for ad in sorted(a for a in os.environ if re.fullmatch(r"GITHUB_PAT(_.+)?", a)):
        tok = os.environ[ad]
        if not re.fullmatch(r"(ghp_|gho_|ghu_|github_pat_)[A-Za-z0-9_.-]{10,2048}", tok):
            continue
        p = subprocess.run(["curl", "-sS", "--max-time", "15", "-K", "-", "-o", "/dev/null", "-w", "%{http_code}", "-X", "POST",
                            "-H", "User-Agent: repokurulum", "-H", "Content-Type: application/json",
                            "-d", json.dumps({"title": baslik, "body": govde}), f"{api}/repos/{depo}/issues"],
                           input=f'header = "Authorization: Bearer {tok}"\n', capture_output=True, text=True)
        if p.stdout.strip() == "201":
            return f"Repo GitHub'a bildirildi: {k}"
    url = f"https://github.com/{depo}/issues/new?" + urllib.parse.urlencode({"title": baslik, "body": govde}, quote_via=urllib.parse.quote)
    if api != "https://api.github.com":
        return "ONERI_SAYFASI " + url
    webbrowser.open(url)
    return "Kayitli token'larla bildirilemedi; tarayicida acilan hazir sayfada 'Create' dugmesine bas."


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
        kat = katalog_kaydi(r["url"])
        erisim = [x for x, a in (("Claude", r.get("claude")), ("GLM", r.get("glm"))) if a]
        durum = "indirildi" if (Path(r["klasor"]) / ".git").exists() else "henuz indirilmedi"
        s += ["### " + r["ad"], f"- Klasor: `{r['klasor']}` ({durum})",
              "- Kaynak: " + r["url"] + (f" (dal: {r['dal']})" if r.get("dal") else ""),
              "- Erisim: " + (", ".join(erisim) or "kapali"),
              *(["- Amac: " + kat["amac"]] if kat.get("amac") else []),
              *(["- Dikkat: " + kat["not"]] if kat.get("not") and kat.get("durum") != "incelendi" else []),
              "- Nasil kullanilacak: " + (re.sub(r"\s*\n\s*", " ", talimati(r)) or "talimat yok; yalniz oku."), ""]
    return "\n".join(s).rstrip() + "\n"


def icerik(r):
    k = Path(r["klasor"])
    s = [f"Repo: {r['ad']}", f"Kaynak: {r['url']}", f"Klasor: {k}", f"Amac: {katalog_kaydi(r['url']).get('amac') or '(henuz incelenmedi)'}", f"Talimat: {talimati(r) or '(yok)'}", ""]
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
