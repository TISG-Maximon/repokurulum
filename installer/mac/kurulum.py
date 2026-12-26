# repokurulum
import datetime
import getpass
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import aktar as aktar_mod
import google as gesit
import repolar as repo_mod

KOK = Path(__file__).resolve().parents[2]
EV = Path.home()
VERI = EV / ".repokurulum"
ORTAM_DOSYASI = VERI / "ortam.sh"
LOG = VERI / "kurulum.log"
DESTEK = EV / "Library" / "Application Support"
SESSIZ = os.environ.get("REPOKURULUM_SESSIZ") == "1"

MAC_YOK = {
    "windows-terminal": "Windows Terminal yalnizca Windows'ta var",
    "notebooklm-tazele": "Windows zamanlanmis gorevi kullaniyor",
    "durum-satiri": "PowerShell durum satiri",
    "limit-devam": "PowerShell kancalari",
    "claude-hesaplar": "PowerShell + Windows profilleri",
    "claude-sekmeler": "Windows Terminal sekmeleri",
    "oturum-hatirla": "Windows Terminal sekmeleri",
    "kesinti-korumasi": "PowerShell kancalari",
    "notebooklm-hafiza": "PowerShell kancalari",
    "glm-pencere": "Windows Terminal penceresi",
    "github-hesaplar": "Windows pencere uygulamasi",
}

DESTEKLI = {"dosya-kopyala", "calistir", "mcp", "mcp-http", "uvtool", "ayar", "ortam", "etkilesimli", "sh"}

PIPER_SESLER = DESTEK / "piper-sesler"
PIPER_KOMUT = (
    'mkdir -p "{d}" && cd "{d}" && for s in fahrettin dfki fettah; do for u in .onnx.json .onnx; do '
    'f="tr_TR-$s-medium$u"; [ -s "$f" ] && continue; '
    'curl -fL --retry 3 -o "$f.part" "https://huggingface.co/rhasspy/piper-voices/resolve/main/tr/tr_TR/$s/medium/$f?download=true" '
    '&& mv "$f.part" "$f"; done; done; ls tr_TR-*.onnx >/dev/null'
).format(d=PIPER_SESLER)

MAC_OZEL = {
    "git": {"ad": "Git", "kur": [[{"tur": "sh", "komut": "brew install git"}]], "sonra": []},
    "node": {"kur": [[{"tur": "sh", "komut": "brew install node"}]]},
    "uv": {"kur": [[{"tur": "sh", "komut": "curl -LsSf https://astral.sh/uv/install.sh | sh"}], [{"tur": "sh", "komut": "brew install uv"}]]},
    "chrome": {
        "kontrol": {"dosya": ["/Applications/Google Chrome.app", "~/Applications/Google Chrome.app"]},
        "kur": [[{"tur": "sh", "komut": "brew install --cask google-chrome"}]],
    },
    "ffmpeg": {"kur": [[{"tur": "sh", "komut": "brew install ffmpeg"}]]},
    "osv-scanner": {"kur": [[{"tur": "sh", "komut": "brew install osv-scanner"}]]},
    "gitleaks": {"kur": [[{"tur": "sh", "komut": "brew install gitleaks"}]]},
    "claude": {
        "kur": [
            [{"tur": "sh", "komut": "curl -fsSL https://claude.ai/install.sh | bash"}],
            [{"tur": "sh", "komut": "npm install -g @anthropic-ai/claude-code"}],
        ]
    },
    "piper-tts": {
        "kontrol": {"dosya": [str(PIPER_SESLER / "tr_TR-fahrettin-medium.onnx")]},
        "kur": [[
            {"tur": "uvtool", "paket": "piper-tts"},
            {"tur": "sh", "komut": PIPER_KOMUT},
            {"tur": "ortam", "ad": "PIPER_SESLER", "deger": str(PIPER_SESLER)},
        ]],
    },
    "gemini-ses": {"kur": [[]]},
}

PROFIL_BLOK = (
    "# >>> repokurulum >>>\n"
    '[ -f "$HOME/.repokurulum/ortam.sh" ] && . "$HOME/.repokurulum/ortam.sh"\n'
    "# <<< repokurulum <<<\n"
)

RENK = sys.stdout.isatty()


def renkli(metin, kod):
    return f"\033[{kod}m{metin}\033[0m" if RENK else metin


def yaz(metin, seviye="BILGI"):
    renkler = {"OK": "32", "UYARI": "33", "HATA": "31", "BASLIK": "36;1"}
    print(renkli(metin, renkler[seviye]) if seviye in renkler else metin, flush=True)
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(f"[{seviye}] {metin}\n")


def sor(metin):
    if SESSIZ:
        return ""
    try:
        return input(metin)
    except EOFError:
        return ""


def yol_ac(metin):
    if metin is None:
        return ""
    s = str(metin)
    for k, v in {
        "%USERPROFILE%": str(EV),
        "%LOCALAPPDATA%": str(DESTEK),
        "%APPDATA%": str(DESTEK),
        "%TEMP%": "/tmp",
    }.items():
        s = s.replace(k, v)
    s = re.sub(r"%([A-Za-z0-9_]+)%", lambda m: os.environ.get(m.group(1), m.group(0)), s)
    if s.startswith(str(EV)) or s.startswith("/"):
        s = s.replace("\\", "/")
    for k, v in GIZLILER.items():
        s = s.replace("{" + k + "}", v)
    return os.path.expanduser(s)


def mac_yolu(yol):
    y = yol_ac(yol)
    for uz in (".cmd", ".exe", ".bat"):
        if y.lower().endswith(uz):
            return y[: -len(uz)]
    return y


def path_guncelle():
    ekler = [str(EV / ".local" / "bin"), "/opt/homebrew/bin", "/opt/homebrew/sbin", "/usr/local/bin"]
    try:
        r = subprocess.run(["npm", "prefix", "-g"], capture_output=True, text=True, timeout=30)
        if r.returncode == 0 and r.stdout.strip():
            ekler.append(str(Path(r.stdout.strip()) / "bin"))
    except Exception:
        pass
    parcalar = os.environ.get("PATH", "").split(":")
    for e in reversed(ekler):
        if e not in parcalar:
            parcalar.insert(0, e)
    os.environ["PATH"] = ":".join(parcalar)


def komut_var(ad):
    return shutil.which(ad) is not None


def calistir(argumanlar, zaman=900, goster=False, kabuk=False):
    metin = argumanlar if kabuk else " ".join(argumanlar)
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(f"> {re.sub(r'(Bearer |=)[A-Za-z0-9_./-]{12,}', r'\1***', metin)}\n")
    try:
        r = subprocess.run(argumanlar, shell=kabuk, capture_output=True, text=True, timeout=zaman,
                           stdin=subprocess.DEVNULL, executable="/bin/bash" if kabuk else None)
    except FileNotFoundError:
        return 127, f"komut bulunamadi: {argumanlar[0] if not kabuk else argumanlar}"
    except subprocess.TimeoutExpired:
        return 124, "zaman asimi"
    cikti = (r.stdout or "") + (r.stderr or "")
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(cikti[-4000:] + "\n")
    if goster and cikti.strip():
        print(cikti.strip()[-2000:])
    return r.returncode, cikti


def ortam_oku():
    d = {}
    if ORTAM_DOSYASI.exists():
        for satir in ORTAM_DOSYASI.read_text(encoding="utf-8").splitlines():
            m = re.match(r"export ([A-Za-z_][A-Za-z0-9_]*)='(.*)'$", satir)
            if m:
                d[m.group(1)] = m.group(2).replace("'\\''", "'")
    return d


ORTAM_BASI = [
    'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac',
    '[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"',
]


def ortam_kaydet(d):
    VERI.mkdir(parents=True, exist_ok=True)
    satirlar = ORTAM_BASI + [f"export {k}='" + v.replace("'", "'\\''") + "'" for k, v in d.items()
                             if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", k) and deger_izinli(v)]
    yeni = ORTAM_DOSYASI.with_suffix(".tmp")
    try:
        yeni.unlink()
    except OSError:
        pass
    fd = os.open(yeni, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write("\n".join(satirlar) + "\n")
    os.replace(yeni, ORTAM_DOSYASI)


def deger_izinli(v):
    return bool(v) and len(v) <= 8192 and not re.search(r"[\r\n\x00]", v)


def ortam_yaz(ad, deger):
    d = ortam_oku()
    d[ad] = deger
    ortam_kaydet(d)
    os.environ[ad] = deger


def profil_bagla():
    if not ORTAM_DOSYASI.exists():
        ortam_kaydet({})
    for ad in (".zprofile", ".bash_profile", ".zshrc"):
        p = EV / ad
        mevcut = p.read_text(encoding="utf-8") if p.exists() else ""
        if "# >>> repokurulum >>>" in mevcut:
            continue
        with open(p, "a", encoding="utf-8") as f:
            f.write(("\n" if mevcut and not mevcut.endswith("\n") else "") + PROFIL_BLOK)


GIZLILER = {}
CFG = {}


def gizli_al(g, bilesen_adi):
    ad = g["ad"]
    deger = os.environ.get(ad) or ortam_oku().get(ad)
    if deger:
        GIZLILER[ad] = deger
        return True
    if SESSIZ:
        yaz(f"{bilesen_adi} atlandi: {ad} tanimli degil ({g.get('url', '')})", "UYARI")
        return False
    print()
    yaz(f"{bilesen_adi} icin {ad} gerekli.", "UYARI")
    if g.get("url"):
        print(f"Anahtari buradan alabilirsin: {g['url']}")
    if g.get("aciklama"):
        print(g["aciklama"])
    deger = getpass.getpass(f"{ad} (yazdigin gorunmez; bos birakirsan bu bilesen atlanir): ").strip()
    if not deger:
        yaz(f"{bilesen_adi} atlandi (anahtar girilmedi)", "UYARI")
        return False
    GIZLILER[ad] = deger
    ortam_yaz(ad, deger)
    return True


def ayar_yolu():
    return EV / ".claude" / "settings.json"


def ayarlar_oku():
    y = ayar_yolu()
    if not y.exists() or not y.read_text(encoding="utf-8").strip():
        return {}
    return json.loads(y.read_text(encoding="utf-8"))


def ayar_degeri(ayar, anahtar):
    v = ayar
    for p in anahtar.split("."):
        if not isinstance(v, dict) or p not in v:
            return None
        v = v[p]
    return v


ONBELLEK = {}


def mcp_listesi():
    if "mcp" not in ONBELLEK:
        adlar = []
        p = EV / ".claude.json"
        try:
            adlar = list((json.loads(p.read_text(encoding="utf-8")).get("mcpServers") or {}).keys()) if p.exists() else []
        except Exception:
            adlar = []
        ONBELLEK["mcp"] = adlar
    return ONBELLEK["mcp"]


def plugin_var(ad):
    if not komut_var("claude"):
        return False
    if "plugin" not in ONBELLEK:
        ONBELLEK["plugin"] = calistir(["claude", "plugin", "list"], zaman=120)[1]
    return re.search(r"(?im)\b" + re.escape(ad) + r"\b", ONBELLEK["plugin"]) is not None


def kontrol_ana(b):
    k = b.get("kontrol")
    if not k:
        return False
    if k.get("komut"):
        return komut_var(k["komut"])
    if k.get("dosya"):
        return any(os.path.exists(mac_yolu(d)) for d in k["dosya"])
    if k.get("mcp"):
        return k["mcp"] in mcp_listesi()
    if k.get("plugin"):
        return plugin_var(k["plugin"])
    if k.get("ortam"):
        return bool(os.environ.get(k["ortam"]) or ortam_oku().get(k["ortam"]))
    if k.get("ayar"):
        try:
            v = ayar_degeri(ayarlar_oku(), k["ayar"]["anahtar"])
        except Exception:
            return False
        return v is not None and k["ayar"].get("icerir", "") in str(v)
    return False


def ek_kontrol(b):
    e = b.get("ek_kontrol")
    if not e or SESSIZ:
        return True
    if not komut_var(e["dosya"]):
        return False
    return re.search(e["icerir_regex"], calistir([e["dosya"]] + list(e.get("argumanlar") or []), zaman=60)[1]) is not None


def kopyalanabilir(a):
    return not a["kaynak"].lower().endswith((".cmd", ".bat", ".ps1", ".vbs"))


def dosyalar_guncel(b):
    for yontem in b["kur"]:
        for a in yontem:
            if a["tur"] != "dosya-kopyala" or not kopyalanabilir(a):
                continue
            kaynak, hedef = KOK / a["kaynak"], Path(mac_yolu(a["hedef"]))
            if not kaynak.exists() or not hedef.exists():
                continue
            if "repokurulum" not in hedef.read_text(encoding="utf-8", errors="ignore"):
                continue
            if hashlib.sha256(kaynak.read_bytes()).digest() != hashlib.sha256(hedef.read_bytes()).digest():
                return False
    return True


def kurulu(b):
    return kontrol_ana(b) and ek_kontrol(b) and dosyalar_guncel(b)


def adim(a):
    t = a["tur"]
    if t == "sh":
        kod, _ = calistir(a["komut"], zaman=a.get("zaman_asimi", 1800), kabuk=True)
        path_guncelle()
        return kod
    if t == "uvtool":
        py = a.get("python", "3.12")
        kod, c = calistir(["uv", "tool", "install", "--python", py, a["paket"]])
        if kod != 0 and "already installed" in c:
            kod = 0
        if kod != 0 and "Executable already exists" in c:
            yaz(f"Ayni adli eski komut var; --force ile yeniden kuruluyor: {a['paket']}", "UYARI")
            kod, _ = calistir(["uv", "tool", "install", "--force", "--python", py, a["paket"]])
        calistir(["uv", "tool", "update-shell"], zaman=60)
        path_guncelle()
        return kod
    if t == "ortam":
        ortam_yaz(a["ad"], yol_ac(a["deger"]))
        yaz(f"Ortam degiskeni: {a['ad']}={a['deger']}")
        return 0
    if t == "mcp":
        if not komut_var("claude"):
            yaz("claude yok, MCP eklenemez", "HATA")
            return 1
        komut = [yol_ac(x) for x in a["komut"]]
        if komut[0] == "npx":
            yaz(f"Paket onbellege indiriliyor: {' '.join(komut)}")
            calistir(komut + ["--help"], zaman=240)
        elif shutil.which(komut[0]):
            komut[0] = shutil.which(komut[0])
        calistir(["claude", "mcp", "remove", a["ad"], "-s", "user"], zaman=60)
        argumanlar = ["claude", "mcp", "add", "-s", "user", a["ad"]]
        for k, v in (a.get("ortam") or {}).items():
            argumanlar += ["-e", f"{k}={yol_ac(v)}"]
        kod, _ = calistir(argumanlar + ["--"] + komut, zaman=120)
        yaz(f"> claude mcp add -s user {a['ad']} -- {' '.join(komut)}")
        ONBELLEK.clear()
        return kod
    if t == "mcp-http":
        if not komut_var("claude"):
            yaz("claude yok, MCP eklenemez", "HATA")
            return 1
        calistir(["claude", "mcp", "remove", a["ad"], "-s", "user"], zaman=60)
        argumanlar = ["claude", "mcp", "add", "-s", "user", "--transport", "http", a["ad"], a["url"]]
        for h in a.get("basliklar") or []:
            argumanlar += ["-H", yol_ac(h)]
        kod, _ = calistir(argumanlar, zaman=120)
        yaz(f"> claude mcp add -s user --transport http {a['ad']} {a['url']} (basliklar gizlendi)")
        ONBELLEK.clear()
        return kod
    if t == "ayar":
        try:
            ayar = ayarlar_oku()
        except Exception:
            yaz(f"settings.json okunamadi, DEGISTIRILMEDI: {ayar_yolu()}", "HATA")
            return 1
        y = ayar_yolu()
        y.parent.mkdir(parents=True, exist_ok=True)
        yedek = y.with_name(y.name + ".repokurulum.bak")
        if y.exists() and not yedek.exists():
            shutil.copy2(y, yedek)
        deger = a["deger"]
        if isinstance(deger, str):
            deger = mac_yolu(deger) if "%" in deger else deger
        ayar[a["anahtar"]] = deger
        y.write_text(json.dumps(ayar, ensure_ascii=False, indent=2), encoding="utf-8")
        yaz(f"settings.json: '{a['anahtar']}' ayarlandi")
        return 0
    if t == "dosya-kopyala":
        if not kopyalanabilir(a):
            return 0
        kaynak, hedef = KOK / a["kaynak"], Path(mac_yolu(a["hedef"]))
        if not kaynak.exists():
            yaz(f"Kaynak dosya yok: {kaynak}", "HATA")
            return 1
        if hedef.exists() and "repokurulum" not in hedef.read_text(encoding="utf-8", errors="ignore"):
            yaz(f"Hedef dosya sana ait (isaret yok), dokunulmadi: {hedef}", "UYARI")
            return 0
        hedef.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(kaynak, hedef)
        if hedef.parent == EV / ".local" / "bin" or kaynak.read_bytes()[:2] == b"#!":
            os.chmod(hedef, 0o755)
        yaz(f"Dosya kuruldu: {hedef}")
        return 0
    if t == "calistir":
        dosya = a["dosya"]
        for uz in (".cmd", ".exe"):
            if dosya.lower().endswith(uz):
                dosya = dosya[: -len(uz)]
        if not komut_var(dosya):
            yaz(f"Komut bulunamadi: {dosya}", "HATA")
            return 127
        argumanlar = [mac_yolu(x) if ("%" in x or "\\" in x) else x for x in (a.get("argumanlar") or [])]
        kod, c = calistir([dosya] + argumanlar, zaman=a.get("zaman_asimi", 900), goster=bool(a.get("ciktiyi_goster")))
        if kod != 0 and dosya == "claude" and re.search(r"already (installed|exists|added)", c, re.I):
            kod = 0
        if kod != 0 and dosya == "git" and "already exists" in c:
            kod = 0
        return kod
    if t == "etkilesimli":
        komut_metni = " ".join([a["dosya"]] + list(a.get("argumanlar") or []))
        if SESSIZ:
            yaz(f"{a['baslik']} sessiz kurulumda yapilamaz. Elle calistir: {komut_metni}", "UYARI")
            return 0
        if not komut_var("notebooklm" if a["dosya"] == "notebooklm-giris" else a["dosya"]):
            yaz(f"Komut bulunamadi: {a['dosya']}", "HATA")
            return 127
        if a.get("sor") and not gizli_al(a["sor"], a["baslik"]):
            yaz(f"{a['baslik']} atlandi: {a['sor']['ad']} girilmedi", "UYARI")
            return 0
        print()
        yaz(a["baslik"], "BASLIK")
        print(a.get("mesaj", "").replace("\r\n", "\n").replace("Tamam'a basinca", "Enter'a basinca").replace("ayri bir pencere ve ", ""))
        sor("Hazirsan Enter'a bas...")
        if a["dosya"] == "notebooklm-giris":
            return notebooklm_giris(yol_ac(a["argumanlar"][0]))
        return subprocess.run([a["dosya"]] + [yol_ac(x) for x in (a.get("argumanlar") or [])]).returncode
    yaz(f"Mac'te desteklenmeyen adim: {t}", "HATA")
    return 1


def notebooklm_giris(hesap):
    tarayici = "chromium"
    for ad, yol in (("chrome", "Google Chrome.app"), ("msedge", "Microsoft Edge.app")):
        if any((k / yol).exists() for k in (Path("/Applications"), Path.home() / "Applications")):
            tarayici = ad
            break
    if tarayici == "chromium":
        dizin = subprocess.run(["uv", "tool", "dir"], capture_output=True, text=True).stdout.strip()
        if subprocess.run([f"{dizin}/notebooklm-py/bin/python", "-m", "playwright", "install", "chromium"]).returncode:
            return 1
    kod = subprocess.run(["notebooklm", "login", "--master-token", "--account", hesap, "--browser", tarayici, "--browser-timeout", "600"]).returncode
    return kod or subprocess.run(["notebooklm", "auth", "check", "--test"]).returncode


def mac_bileseni(b):
    if b["id"] in MAC_YOK:
        return None
    ozel = MAC_OZEL.get(b["id"])
    yeni = dict(b)
    if ozel:
        yeni.update(ozel)
    yeni["kur"] = [y for y in yeni["kur"] if all(a["tur"] in DESTEKLI and "windows" not in (a.get("argumanlar") or []) for a in y)]
    yeni["sonra"] = [a for a in (yeni.get("sonra") or []) if a["tur"] in DESTEKLI and not str(a.get("dosya", "")).lower().endswith((".exe",))]
    if not yeni["kur"]:
        return None
    return yeni


def not_metni(metin):
    metin = re.sub(r"%USERPROFILE%((?:\\[^\s\\,;]*[^\s\\,;.])+)", lambda m: "~" + m.group(1).replace("\\", "/"), metin)
    return metin.replace("setx GLM_MODEL ", "export GLM_MODEL=").replace(" (Windows'ta Edge hazir)", "")


def bilesen_kur(b):
    yaz(f"==== {b['ad']} ====", "BASLIK")
    if kurulu(b):
        yaz(f"{b['ad']} zaten kurulu", "OK")
        return "Kurulu"
    for g in b.get("gizli") or []:
        if not gizli_al(g, b["ad"]):
            return "Atlandi"
    for sira, yontem in enumerate(b["kur"], 1):
        if sira > 1:
            yaz(f"Alternatif yontem deneniyor ({sira})...", "UYARI")
        for a in yontem:
            kod = adim(a)
            if kod != 0:
                yaz(f"Adim basarisiz (cikis kodu {kod})", "UYARI")
                break
        path_guncelle()
        ONBELLEK.clear()
        if kurulu(b):
            for a in b.get("sonra") or []:
                adim(a)
            yaz(f"{b['ad']} kuruldu", "OK")
            if b.get("kurulum_notu"):
                yaz("NOT: " + not_metni(b["kurulum_notu"]), "UYARI")
            return "Kuruldu"
    yaz(f"{b['ad']} KURULAMADI. Ayrinti: {LOG}", "HATA")
    return "Hata"


def bagimliliklarla(idler, tablo, sira):
    secili, yigin = set(), list(idler)
    while yigin:
        i = yigin.pop()
        if i not in tablo or i in secili:
            continue
        secili.add(i)
        yigin.extend(tablo[i].get("gerekir") or [])
    return [b for b in sira if b["id"] in secili]


def kural_metni(cfg, bilesenler):
    e = cfg["etiketler"]
    s = ["# " + cfg["kural_basligi"], ""] + ["- " + g for g in cfg["genel_kurallar"]] + [""]
    kurallar = [k for b in bilesenler if kurulu(b) for k in (b.get("kurallar") or [])]
    dolu = lambda x: [v for v in (x or []) if v]
    s += ["## " + e["esleme"], e["esleme_aciklama"], "", "| " + e["kosul"] + " | " + e["arac"] + " |", "|---|---|"]
    for ih in cfg["ihtiyaclar"]:
        for k in sorted([k for k in kurallar if k.get("ihtiyac") == ih["id"]], key=lambda k: int(k["oncelik"])):
            for nz in dolu(k.get("ne_zaman")):
                s.append("| " + nz.replace("|", "/") + " | **" + k["arac"] + "** |")
    s += ["", "# " + e["detay"], ""]
    for ih in cfg["ihtiyaclar"]:
        liste = sorted([k for k in kurallar if k.get("ihtiyac") == ih["id"]], key=lambda k: int(k["oncelik"]))
        if not liste:
            continue
        s.append("## " + ih["baslik"])
        if ih.get("tetik"):
            s.append("**" + e["tetik"] + ":** " + ih["tetik"])
        if len(liste) > 1:
            s.append(e["sira"] + " " + " > ".join(k["arac"] for k in liste))
        s.append("")
        for i, k in enumerate(liste, 1):
            s.append("### {0}. **{1}**".format(i, k["arac"]))
            if k.get("metin"):
                s.append("- **" + e["amac"] + ":** " + k["metin"])
            for alan in ("ne_zaman", "ne_zaman_degil", "nasil"):
                if dolu(k.get(alan)):
                    s.append("- **" + e[alan] + ":** " + "; ".join(dolu(k.get(alan))))
            if k.get("dogrula"):
                s.append("- **" + e["dogrula"] + ":** " + k["dogrula"])
            s.append("")
        if ih.get("not"):
            s += ["> " + e["not"] + ": " + ih["not"], ""]
    return "\n".join(s).rstrip() + "\n"



def anahtar_adlari(cfg):
    adlar = []
    for b in cfg["bilesenler"]:
        for g in b.get("gizli") or []:
            if g.get("ad") and g["ad"] not in adlar:
                adlar.append(g["ad"])
    for ad in ("GLM_MODEL", "GOOGLE_API_KEY", "PIPER_SESLER"):
        if ad not in adlar:
            adlar.append(ad)
    tum = set(os.environ) | set(ortam_oku())
    adlar += sorted(k for k in tum if re.match(r"^GITHUB_(PAT|GIRIS|MCP)_.+$", k) and k not in adlar)
    return adlar


def sabit_adlar(cfg):
    adlar = {g["ad"] for b in cfg["bilesenler"] for g in (b.get("gizli") or []) if g.get("ad")}
    return adlar | {"GLM_MODEL", "GOOGLE_API_KEY", "PIPER_SESLER"}


def ad_izinli(ad):
    return bool(re.fullmatch(r"GITHUB_(PAT|GIRIS|MCP)_[A-Za-z0-9_]{1,64}", ad)) or ad in sabit_adlar(CFG)


def github_degeri(ad, v):
    if ad.startswith("GITHUB_PAT_"):
        return bool(re.fullmatch(r"(ghp_|gho_|ghu_|ghs_|ghr_|github_pat_)[A-Za-z0-9_.-]{10,2048}", v))
    if ad.startswith("GITHUB_GIRIS_"):
        return bool(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9-]{0,38}", v))
    if ad.startswith("GITHUB_MCP_"):
        return bool(re.fullmatch(r"github(-[a-z0-9_-]{1,40})?", v))
    return True


def izinliler(tablo):
    return {k: str(v) for k, v in (tablo or {}).items() if ad_izinli(k) and deger_izinli(str(v)) and github_degeri(k, str(v))}


def yerel_ortam(cfg):
    kayitli = ortam_oku()
    ortam = {ad: os.environ.get(ad) or kayitli.get(ad) for ad in anahtar_adlari(cfg)}
    return izinliler({k: v for k, v in ortam.items() if v})


def ortami_yukle(degerler):
    adlar = []
    reddedilen = [k for k in (degerler or {}) if k not in izinliler(degerler)]
    if reddedilen:
        yaz("Izin verilmeyen adlar atlandi: " + ", ".join(reddedilen[:20]), "UYARI")
    for ad, deger in izinliler(degerler).items():
        if deger:
            ortam_yaz(ad, str(deger))
            GIZLILER[ad] = str(deger)
            adlar.append(ad)
    if adlar:
        profil_bagla()
    return adlar


def disa_aktar(cfg, dosya, sifre):
    ortam = yerel_ortam(cfg)
    if not ortam:
        raise ValueError("Bu bilgisayarda aktarilacak anahtar bulunamadi.")
    fd = os.open(dosya, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(aktar_mod.zarf_olustur(sifre, ortam))
    return list(ortam)


def anahtar_oku(dosya, sifre):
    return aktar_mod.zarf_oku(Path(dosya).read_text(encoding="utf-8"), sifre)


def google_esitle(cfg):
    d = gesit.durum_oku()
    if not d or not d.get("yenileme"):
        return None
    erisim = gesit.erisim_al(KOK, d["yenileme"])
    dosya = gesit.dosya_bul(erisim)
    uzak, alinan = {}, []
    if dosya:
        uzak = izinliler(aktar_mod.zarf_oku(gesit.indir(erisim, dosya["id"]), d["sifre"]).get("ortam"))
        if str(dosya.get("modifiedTime")) != str(d.get("son_esitleme")):
            yerel = yerel_ortam(cfg)
            alinan = ortami_yukle({k: v for k, v in uzak.items() if yerel.get(k) != v})
    birlesik = dict(uzak)
    birlesik.update(yerel_ortam(cfg))
    gonderildi = False
    son = str(dosya.get("modifiedTime")) if dosya else ""
    if birlesik and (not dosya or aktar_mod.ozet(birlesik) != aktar_mod.ozet(uzak)):
        r = gesit.gonder(erisim, dosya["id"] if dosya else "", aktar_mod.zarf_olustur(d["sifre"], birlesik))
        son, gonderildi = str(r.get("modifiedTime")), True
    d["son_esitleme"] = son
    gesit.durum_yaz(d)
    return {"eposta": d.get("eposta", ""), "alinan": alinan, "gonderildi": gonderildi, "sayi": len(birlesik)}


def google_bagla(cfg, eposta):
    o = gesit.baglan(KOK, eposta)
    if eposta and o.get("eposta") and o["eposta"].lower() != eposta.strip().lower():
        raise RuntimeError(f"Google'da farkli bir hesapla giris yapildi ({o['eposta']}); yazdigin adres {eposta}. Dogru hesabi secip tekrar dene.")
    dosya = gesit.dosya_bul(o["erisim"])
    alinan = []
    if dosya:
        metin = gesit.indir(o["erisim"], dosya["id"])
        icerik = None
        while True:
            sifre = aktar_sifre(False, "Bu Google hesabinda yedek var. Yedegin sifresi (unuttuysan: yeni): ")
            if sifre == "yeni":
                if sor("Google'daki yedek BU bilgisayardaki anahtarlarla ve yeni sifreyle degistirilecek; baska bilgisayarlarda olup burada olmayan anahtarlar kaybolur. Devam? (evet/hayir): ").strip().lower() == "evet":
                    break
                continue
            try:
                icerik = aktar_mod.zarf_oku(metin, sifre)
                break
            except ValueError:
                if os.environ.get("REPOKURULUM_AKTAR_SIFRE"):
                    raise
                print("Sifre yanlis, tekrar dene.")
        if icerik is not None:
            alinan = ortami_yukle(icerik.get("ortam"))
        else:
            sifre = aktar_sifre(True, "Yeni sifre belirle (en az 8 karakter): ")
            yerel = yerel_ortam(cfg)
            if not yerel:
                raise RuntimeError("Bu bilgisayarda anahtar yok; yeni yedek olusturulamadi.")
            dosya = gesit.gonder(o["erisim"], dosya["id"], aktar_mod.zarf_olustur(sifre, yerel))
    else:
        sifre = aktar_sifre(True, "Google yedegi icin sifre belirle (en az 8 karakter, yazdigin gorunmez): ")
    gesit.durum_yaz({"eposta": o["eposta"], "yenileme": o["yenileme"], "sifre": sifre,
                     "son_esitleme": str(dosya.get("modifiedTime")) if dosya else ""})
    e = google_esitle(cfg)
    return {"eposta": o["eposta"], "alinan": alinan, "sayi": e["sayi"], "vardi": bool(dosya)}


def google_otomatik(cfg):
    if not gesit.durum_oku():
        return
    try:
        e = google_esitle(cfg)
        yaz(f"Google esitlendi ({e['eposta']}): alinan {', '.join(e['alinan']) or 'yok'}, gonderildi {'evet' if e['gonderildi'] else 'hayir'}", "OK")
    except Exception as e:
        yaz(f"Google esitlemesi yapilamadi: {e}", "UYARI")

def ice_aktar(dosya, sifre):
    return ortami_yukle(anahtar_oku(dosya, sifre).get("ortam"))


def aktar_sifre(tekrar, soru="Dosya sifresi (en az 8 karakter, yazdigin gorunmez): "):
    s = os.environ.get("REPOKURULUM_AKTAR_SIFRE")
    if s:
        return s
    while True:
        s = getpass.getpass(soru)
        if len(s) < 8:
            print("Sifre en az 8 karakter olmali.")
            continue
        if tekrar and getpass.getpass("Sifre (tekrar): ") != s:
            print("Iki sifre ayni degil.")
            continue
        return s


def aktar_menu(cfg, islem):
    if islem == "d":
        varsayilan = str(EV / "Desktop" / "repokurulum-anahtarlar.rka")
        dosya = sor(f"Kaydedilecek dosya [{varsayilan}]: ").strip() or varsayilan
        try:
            adlar = disa_aktar(cfg, os.path.expanduser(dosya), aktar_sifre(True))
            yaz(f"Kaydedildi: {dosya}  ({len(adlar)} anahtar: {', '.join(adlar)})", "OK")
            print("Bu dosyayi yeni bilgisayara tasi ve orada Repo Kurulum'da ice aktar. Aktardiktan sonra sil.")
        except Exception as e:
            yaz(f"HATA: {e}", "HATA")
    elif islem == "g":
        d = gesit.durum_oku()
        if not gesit.istemci(KOK):
            yaz("Google baglantisi bu kurulumda henuz ayarlanmamis (docs/GOOGLE-KURULUM.md). Dosya ile aktarmayi (d/i) kullanabilirsin.", "UYARI")
            return
        if d:
            print(f"Bagli Google hesabi: {d.get('eposta')}")
            print("Anahtarlar otomatik esitlenir (baglaninca, acilista, kurulumdan sonra, ice aktarinca).")
            c = sor("k: baglantiyi kes | y: baska hesapla baglan | Enter: geri > ").strip().lower()
            if c == "k":
                gesit.kes()
                yaz("Google baglantisi kaldirildi; anahtarlar bu bilgisayarda kaldi.", "OK")
                return
            if c != "y":
                return
        eposta = sor("Gmail adresin: ").strip()
        try:
            r = google_bagla(cfg, eposta)
            if r["vardi"]:
                yaz(f"Baglandi: {r['eposta']}. Yuklenen anahtarlar: {', '.join(r['alinan']) or 'degisiklik yok'}", "OK")
            else:
                yaz(f"Baglandi: {r['eposta']}. Bu bilgisayardaki {r['sayi']} anahtar Google'a sifreli yedeklendi.", "OK")
        except Exception as e:
            yaz(f"HATA: {e}", "HATA")
    else:
        dosya = sor("Anahtar dosyasinin yolu (Finder'dan Terminal'e surukleyebilirsin): ").strip().strip("'\"")
        if not dosya:
            return
        try:
            adlar = ice_aktar(os.path.expanduser(dosya), aktar_sifre(False))
            for ad in adlar:
                GIZLILER[ad] = os.environ[ad]
            yaz(f"{len(adlar)} anahtar tanimlandi: {', '.join(adlar)}", "OK")
            google_otomatik(cfg)
        except Exception as e:
            yaz(f"HATA: {e}", "HATA")


def kural_dosyasi_yaz(cfg, bilesenler):
    yol = EV / ".claude" / cfg.get("kural_dosyasi", "rules/repokurulum-arac-kurallari.md")
    metin = "\n".join(cfg.get("kural_dosya_ust") or []).replace("{surum}", str(cfg.get("surum", ""))) + "\n" + kural_metni(cfg, bilesenler) + repo_mod.kural_bolumu(cfg)
    if yol.exists():
        eski = yol.read_text(encoding="utf-8")
        if eski == metin:
            return yol
        if "repokurulum" not in eski:
            yaz(f"Kural dosyasi sana ait (isaret yok), dokunulmadi: {yol}", "UYARI")
            return yol
    yol.parent.mkdir(parents=True, exist_ok=True)
    yol.write_text(metin, encoding="utf-8")
    return yol


def eski_kurallari_temizle(cfg):
    yol = EV / ".claude" / "CLAUDE.md"
    if not yol.exists():
        return
    satirlar = yol.read_text(encoding="utf-8").split("\n")
    baslik = "# " + cfg["kural_basligi"]
    bas = next((i for i, x in enumerate(satirlar) if x.rstrip() == baslik), -1)
    if bas < 0:
        return
    bilinen = {baslik, "# " + cfg["etiketler"]["detay"]}
    son = next((i for i in range(bas + 1, len(satirlar)) if satirlar[i].startswith("# ") and satirlar[i].rstrip() not in bilinen), len(satirlar))
    print(f"\n~/.claude/CLAUDE.md icinde elle yapistirilmis eski 'Arac secim kurallari' bolumu var ({son - bas} satir).")
    print("Artik bu kurallar ayri dosyada kendiliginden guncelleniyor; CLAUDE.md'deki kopya gereksiz ve notlarinla karisiyor.")
    if sor("Yalniz bu bolum silinsin mi? Dosyanin geri kalanina dokunulmaz, yedek alinir (evet/hayir): ").strip().lower() != "evet":
        return
    yedek = yol.with_name("CLAUDE.md.repokurulum-yedek-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
    shutil.copy2(yol, yedek)
    yol.write_text("\n".join(satirlar[:bas] + satirlar[son:]).rstrip() + "\n", encoding="utf-8")
    yaz(f"Eski kural bolumu silindi. Yedek: {yedek}", "OK")


def repo_menu(cfg, bilesenler):
    while True:
        v = repo_mod.oku()
        print()
        yaz("Repolarim", "BASLIK")
        if not v["repolar"]:
            print("  (henuz repo yok)")
        for n, r in enumerate(v["repolar"], 1):
            durum = "indirildi" if (Path(r["klasor"]) / ".git").exists() else "indirilmedi"
            erisim = "+".join(x for x, a in (("Claude", r.get("claude")), ("GLM", r.get("glm"))) if a) or "kapali"
            print(f"  {n:2d}. {r['ad']}  [{durum}, {erisim}]  {r.get('talimat', '')[:60]}")
        c = sor("\n  e: ekle | g: hepsini indir/guncelle | <numara>: icerigini gor | s <numara>: kaldir | Enter: geri > ").strip().lower()
        if not c:
            return
        try:
            if c == "e":
                url = sor("Repo adresi: ").strip()
                ad = sor("Ad (bos = adresten): ").strip()
                for i, sb in enumerate(cfg.get("repo_sablonlari") or [], 1):
                    print(f"  {i}. {sb['ad']}: {sb['metin']}")
                t = sor("Claude bu repoyu nasil kullansin? (sablon numarasi ya da kendi metnin): ").strip()
                if t.isdigit() and 1 <= int(t) <= len(cfg.get("repo_sablonlari") or []):
                    t = cfg["repo_sablonlari"][int(t) - 1]["metin"]
                glm = sor("GLM de erissin mi? (evet/hayir) [evet]: ").strip().lower() != "hayir"
                r = repo_mod.ekle(url, ad, t, True, glm)
                repo_mod.indir(r)
                if sor("Repo Kurulum'a onerilsin mi? Herkese acik reponun adresi GitHub'da herkese gorunur bildirilir, amaci incelenir. (evet/hayir) [evet]: ").strip().lower() != "hayir":
                    yaz(repo_mod.oner(r))
            elif c == "g":
                for r in v["repolar"]:
                    repo_mod.indir(r)
            elif c.startswith("s ") and c[2:].strip().isdigit():
                r = v["repolar"][int(c[2:]) - 1]
                k = sor(f"'{r['ad']}' kaldirilsin; indirilen klasor de silinsin mi? (evet/hayir): ").strip().lower() == "evet"
                repo_mod.sil(r["ad"], k)
            elif c.isdigit() and 1 <= int(c) <= len(v["repolar"]):
                print(repo_mod.icerik(v["repolar"][int(c) - 1]))
                continue
        except (ValueError, IndexError) as e:
            yaz(f"HATA: {e}", "HATA")
        repo_mod.izinleri_esitle()
        kural_dosyasi_yaz(cfg, bilesenler)


def menu(bilesenler, secili):
    while True:
        print()
        yaz("Kurulacak bilesenler  ([x] secili, (kurulu) zaten var)", "BASLIK")
        kategori = None
        for n, b in enumerate(bilesenler, 1):
            if b.get("kategori") != kategori:
                kategori = b.get("kategori")
                print(renkli(f"\n  {kategori}", "1"))
            isaret = "[x]" if b["id"] in secili else "[ ]"
            durum = renkli(" (kurulu)", "32") if b["_kurulu"] else ""
            print(f"  {n:2d}. {isaret} {b['ad']}{durum}")
        print()
        print("  Numara yaz (orn: 5 12 14) -> secimi degistir | h: hepsi | t: temizle | Enter: KUR | q: cik")
        print("  Anahtarlar: g: Google hesabi ile esitle | i: dosyadan ice aktar | d: dosyaya disa aktar | r: Repolarim")
        c = sor("> ").strip().lower()
        if c == "r":
            repo_menu(CFG, bilesenler)
            continue
        if c in ("i", "d", "g"):
            aktar_menu(CFG, c)
            for b in bilesenler:
                b["_kurulu"] = kurulu(b)
            continue
        if c == "":
            return secili
        if c == "q":
            sys.exit(0)
        if c == "h":
            secili = {b["id"] for b in bilesenler}
            continue
        if c == "t":
            secili = set()
            continue
        for p in re.split(r"[\s,]+", c):
            if p.isdigit() and 1 <= int(p) <= len(bilesenler):
                i = bilesenler[int(p) - 1]["id"]
                secili.symmetric_difference_update({i})


def main():
    VERI.mkdir(parents=True, exist_ok=True)
    LOG.write_text("", encoding="utf-8")
    path_guncelle()
    profil_bagla()
    for k, v in ortam_oku().items():
        os.environ.setdefault(k, v)
    global CFG
    cfg = json.loads((KOK / "installer" / "bilesenler.json").read_text(encoding="utf-8"))
    CFG = cfg
    arg = sys.argv[1:]
    if arg[:1] == ["--google-otomatik"]:
        try:
            e = google_esitle(cfg)
            print("GOOGLE: bagli degil" if not e else f"GOOGLE ESITLENDI: {e['eposta']} | alinan: {', '.join(e['alinan']) or 'yok'} | gonderildi: {e['gonderildi']} | toplam: {e['sayi']}")
            return 0
        except Exception as e:
            print(f"GOOGLE HATA: {e}")
            return 1
    if len(arg) == 2 and arg[0] == "--google-bagla":
        try:
            r = google_bagla(cfg, arg[1])
            print(f"GOOGLE BAGLANDI: {r['eposta']} | yuklenen: {', '.join(r['alinan']) or 'yok'} | yedek: {r['sayi']} anahtar")
            return 0
        except Exception as e:
            print(f"GOOGLE HATA: {e}")
            return 1
    if arg[:1] in (["--repo-ekle"], ["--repo-oner"], ["--repo-listele"], ["--repo-sil"]):
        try:
            if arg[0] == "--repo-ekle":
                r = repo_mod.ekle(arg[1], "", " ".join(arg[2:]))
                print("REPO EKLENDI: " + r["ad"])
                if repo_mod.indir(r) != 0:
                    print("REPO INDIRILEMEDI")
            elif arg[0] == "--repo-oner":
                r = repo_mod.bul(repo_mod.oku(), arg[1])
                print(repo_mod.oner(r) if r else "REPO YOK")
            elif arg[0] == "--repo-sil":
                print("REPO SILINDI" if repo_mod.sil(arg[1], True) else "REPO YOK")
            for r in repo_mod.oku()["repolar"]:
                print(f"{r['ad']}  {r['klasor']}  {r['url']}")
            repo_mod.izinleri_esitle()
            kural_dosyasi_yaz(cfg, [m for m in (mac_bileseni(b) for b in cfg["bilesenler"]) if m])
            return 0
        except (ValueError, IndexError) as e:
            print(f"HATA: {e}")
            return 1
    if len(arg) == 2 and arg[0] in ("--disa-aktar", "--ice-aktar", "--goster"):
        try:
            if arg[0] == "--disa-aktar":
                print("DISA AKTARILDI: " + ", ".join(disa_aktar(cfg, arg[1], aktar_sifre(True))))
            elif arg[0] == "--ice-aktar":
                print("ICE AKTARILDI: " + ", ".join(ice_aktar(arg[1], aktar_sifre(False))))
            else:
                for ad, deger in anahtar_oku(arg[1], aktar_sifre(False))["ortam"].items():
                    print(f"{ad} ({len(str(deger))} karakter)")
            return 0
        except Exception as e:
            print(f"HATA: {e}")
            return 1
    yaz(f"Repo Kurulum (Mac) - surum {cfg.get('surum', '?')}", "BASLIK")
    google_otomatik(cfg)
    mac = [m for m in (mac_bileseni(b) for b in cfg["bilesenler"]) if m]
    yok = [b for b in cfg["bilesenler"] if b["id"] in MAC_YOK]
    tablo = {b["id"]: b for b in mac}
    for b in mac:
        b["_kurulu"] = kurulu(b)
    if os.environ.get("REPOKURULUM_BILESENLER"):
        secili = {x.strip() for x in os.environ["REPOKURULUM_BILESENLER"].split(",") if x.strip()}
    else:
        secili = {b["id"] for b in mac if b.get("varsayilan")}
    if not SESSIZ:
        if yok:
            print("\nMac'te olmayan (Windows'a ozel) bilesenler: " + ", ".join(b["ad"] for b in yok))
        secili = menu(mac, secili)
    sira = bagimliliklarla(secili, tablo, mac)
    if not sira:
        yaz("Hicbir bilesen secilmedi.", "UYARI")
        return 0
    sonuc = {}
    for b in sira:
        sonuc[b["id"]] = bilesen_kur(b)
    print()
    yaz("==== OZET ====", "BASLIK")
    for b in sira:
        r = sonuc[b["id"]]
        yaz(f"  {r:8s} {b['ad']}", {"Hata": "HATA", "Atlandi": "UYARI"}.get(r, "OK"))
    google_otomatik(cfg)
    yol = kural_dosyasi_yaz(cfg, mac)
    if not SESSIZ:
        eski_kurallari_temizle(cfg)
    yaz(f"Arac secim kurallari (Claude her konusmada okur): {yol}", "OK")
    yaz(f"Kayit dosyasi: {LOG}")
    yaz("Yeni ayarlarin gecerli olmasi icin Terminal'i kapatip yeniden ac, sonra calisacagin klasorde: claude", "UYARI")
    hata = sum(1 for r in sonuc.values() if r == "Hata")
    return 1 if hata else 0


if __name__ == "__main__":
    sys.exit(main())
