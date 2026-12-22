# /// script
# requires-python = ">=3.10"
# ///
# repokurulum
import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

NOT_ADI = "CLAUDE.md"
UZUN_NOT = 80
BUYUK_DOSYA = 400

KOD_UZANTILARI = {
    ".py", ".pyw", ".js", ".mjs", ".cjs", ".ts", ".tsx", ".jsx", ".vue", ".svelte", ".astro",
    ".go", ".rs", ".java", ".kt", ".kts", ".swift", ".m", ".mm", ".c", ".h", ".cc", ".cpp", ".cxx",
    ".hpp", ".hh", ".cs", ".fs", ".vb", ".rb", ".php", ".lua", ".pl", ".pm", ".r", ".dart", ".scala",
    ".ex", ".exs", ".erl", ".hs", ".ml", ".clj", ".groovy", ".gradle", ".sh", ".bash", ".zsh",
    ".fish", ".ps1", ".psm1", ".bat", ".cmd", ".vbs", ".sql", ".html", ".htm", ".css", ".scss",
    ".sass", ".less", ".command",
}

ATLANAN_KLASORLER = {
    ".git", "node_modules", ".venv", "venv", "env", "__pycache__", "dist", "build", "out", "target",
    ".next", ".nuxt", ".svelte-kit", ".turbo", "coverage", "vendor", "graphify-out", ".idea", ".vscode",
    ".cache", ".pytest_cache", ".mypy_cache", ".ruff_cache", ".tox", "site-packages", "bin", "obj",
    ".gradle", "Pods", "DerivedData", ".dart_tool", ".claude",
}

DIYEZ = {".py", ".pyw", ".rb", ".pl", ".pm", ".r", ".sh", ".bash", ".zsh", ".fish", ".ps1", ".psm1",
         ".ex", ".exs", ".command", ".gradle"}
CIFT_EGIK = {".js", ".mjs", ".cjs", ".ts", ".tsx", ".jsx", ".vue", ".svelte", ".astro", ".go", ".rs",
             ".java", ".kt", ".kts", ".swift", ".m", ".mm", ".c", ".h", ".cc", ".cpp", ".cxx", ".hpp",
             ".hh", ".cs", ".fs", ".php", ".dart", ".scala", ".groovy", ".scss", ".sass", ".less", ".clj"}
BLOK = {".css", ".scss", ".less", ".sass"} | CIFT_EGIK
HTML = {".html", ".htm", ".vue", ".svelte", ".astro", ".xml"}
CIFT_TIRE = {".sql", ".lua", ".hs"}
BAT = {".bat", ".cmd"}
VBS = {".vbs", ".vb"}

MUAF = re.compile(
    r"repokurulum|^#!|-\*-\s*coding|noqa|type:\s*ignore|pylint:|pyright:|mypy:|fmt:\s*(off|on|skip)|isort:|"
    r"eslint-|@ts-|prettier-ignore|istanbul ignore|c8 ignore|biome-ignore|stylelint-|nolint|go:build|go:generate|"
    r"\+build|#\s*(region|endregion)|SPDX-License|Copyright|@license|@preserve|#requires",
    re.I,
)


def cikti_utf8():
    for akim in (sys.stdout, sys.stderr):
        try:
            akim.reconfigure(encoding="utf-8")
        except Exception:
            pass


def git(kok, *argumanlar):
    try:
        r = subprocess.run(["git", "-C", str(kok), *argumanlar], capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=60)
    except (FileNotFoundError, subprocess.TimeoutExpired):
        return None
    return r.stdout if r.returncode == 0 else None


def kok_bul(baslangic):
    b = Path(baslangic).resolve()
    while not b.exists() and b != b.parent:
        b = b.parent
    if b.is_file():
        b = b.parent
    ust = git(b, "rev-parse", "--show-toplevel")
    return Path(ust.strip()).resolve() if ust else Path.cwd().resolve()


def atlanir(goreli):
    return any(p in ATLANAN_KLASORLER or (p.startswith(".") and p not in (".github",)) for p in goreli.parts[:-1])


def dosyalar(kok):
    liste = git(kok, "ls-files", "--cached", "--others", "--exclude-standard", "-z")
    if liste is not None:
        yollar = [Path(p) for p in liste.split("\0") if p]
    else:
        yollar = []
        for d, alt, ds in os.walk(kok):
            alt[:] = [a for a in alt if a not in ATLANAN_KLASORLER and not a.startswith(".")]
            yollar += [Path(d, f).relative_to(kok) for f in ds]
    return [p for p in yollar if not atlanir(p) and (kok / p).is_file()]


def kod_mu(p):
    return p.suffix.lower() in KOD_UZANTILARI


def dallar(kok, tum):
    d = {Path(".")}
    for p in tum:
        if kod_mu(p):
            ata = p.parent
            while True:
                d.add(ata)
                if ata == Path("."):
                    break
                ata = ata.parent
    return d


def icerik_girdileri(metin):
    girdiler, bolumde = [], False
    for satir in metin.splitlines():
        if re.match(r"^##\s", satir):
            bolumde = re.match(r"^##\s*(İçerik|Icerik|İcerik|Contents?)\b", satir, re.I) is not None
            continue
        if bolumde:
            m = re.match(r"^\s*[-*]\s*`([^`]+)`", satir)
            if m:
                girdiler.append((m.group(1).strip(), satir))
    return girdiler


def icerik_var(metin):
    return re.search(r"^##\s*(İçerik|Icerik|İcerik|Contents?)\b", metin, re.I | re.M) is not None


def dal_ogeleri(kok, dal, tum, dal_kumesi):
    ogeler = set()
    for p in tum:
        if p.parent == dal and kod_mu(p):
            ogeler.add(p.name)
    for d in dal_kumesi:
        if d != Path(".") and d.parent == dal:
            ogeler.add(d.name + "/")
    return ogeler


def oku(yol):
    try:
        return yol.read_text(encoding="utf-8")
    except UnicodeDecodeError:
        return yol.read_text(encoding="utf-8", errors="replace")


def amac(metin):
    for satir in metin.splitlines():
        m = re.match(r"^\s*(Amaç|Amac)\s*:\s*(.+)", satir, re.I)
        if m:
            return m.group(2).strip()
    return ""


def degisen_dosyalar(kok):
    cikti = git(kok, "status", "--porcelain", "-z", "--untracked-files=all")
    if cikti is None:
        return []
    yollar, parcalar, i = [], cikti.split("\0"), 0
    while i < len(parcalar):
        g = parcalar[i]
        if len(g) > 3:
            durum, yol = g[:2], g[3:]
            if "R" in durum or "C" in durum:
                i += 1
            yollar.append(Path(yol))
        i += 1
    return [p for p in yollar if not atlanir(p)]


def eklenen_satirlar(kok, p):
    durum = git(kok, "ls-files", "--error-unmatch", str(p))
    if durum is None:
        return list(enumerate(oku(kok / p).splitlines(), 1))
    fark = git(kok, "diff", "HEAD", "-U0", "--no-color", "--", str(p))
    if fark is None:
        fark = git(kok, "diff", "-U0", "--no-color", "--", str(p)) or ""
    sonuc, no = [], 0
    for satir in fark.splitlines():
        m = re.match(r"^@@ -\S+ \+(\d+)(?:,\d+)? @@", satir)
        if m:
            no = int(m.group(1))
            continue
        if satir.startswith("+") and not satir.startswith("+++"):
            sonuc.append((no, satir[1:]))
            no += 1
    return sonuc


def script_blogu(metin):
    satirlar, aralik, ici = metin.splitlines(), set(), False
    for i, s in enumerate(satirlar, 1):
        if re.match(r"^# /// \w", s):
            ici = True
        if ici:
            aralik.add(i)
        if ici and s.strip() == "# ///":
            ici = False
    return aralik


def dizgileri_sil(s):
    return re.sub(r"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'|`(?:\\.|[^`\\])*`", '""', s)


def yorum_mu(uz, satir):
    s = satir.strip()
    if not s or MUAF.search(s):
        return False
    if uz in DIYEZ:
        if s.startswith("#"):
            return True
        if uz in (".py", ".pyw") and re.match(r'^[rRbBuU]?("""|\'\'\')', s):
            return True
        return re.search(r"\s#\s", dizgileri_sil(s)) is not None and uz not in (".sh", ".bash", ".zsh")
    if uz in BLOK and (s.startswith("/*") or s.startswith("*/") or s.startswith("* ")):
        return True
    if uz in CIFT_EGIK:
        if s.startswith("//"):
            return True
        return re.search(r"(^|\s)//\s", dizgileri_sil(s)) is not None
    if uz in HTML and "<!--" in s:
        return True
    if uz in CIFT_TIRE and (s.startswith("--") or re.search(r"\s--\s", dizgileri_sil(s))):
        return True
    if uz in BAT and re.match(r"^(@?rem\b|::)", s, re.I):
        return True
    if uz in VBS and (s.startswith("'") or re.match(r"^rem\b", s, re.I)):
        return True
    return False


def yeni_yorumlar(kok, degisen):
    bulunan = []
    for p in degisen:
        uz = p.suffix.lower()
        if not kod_mu(p):
            continue
        muaf = script_blogu(oku(kok / p)) if uz in DIYEZ else set()
        for no, satir in eklenen_satirlar(kok, p):
            if no in muaf:
                continue
            if yorum_mu(uz, satir):
                bulunan.append((p, no, satir.strip()[:100]))
    return bulunan


def komut_agac(kok, _):
    tum = dosyalar(kok)
    dk = sorted(dallar(kok, tum), key=lambda d: d.parts)
    for d in dk:
        derinlik = 0 if d == Path(".") else len(d.parts)
        n = kok / d / NOT_ADI
        ad = kok.name + "/" if d == Path(".") else d.name + "/"
        aciklama = amac(oku(n)) if n.exists() else "(NOT YOK)"
        print(f"{'  ' * derinlik}{ad}  {aciklama}".rstrip())
    return 0


def komut_zincir(kok, args):
    hedef = Path(args.yol).resolve()
    if hedef.is_file() or not hedef.exists():
        hedef = hedef.parent
    try:
        goreli = hedef.relative_to(kok)
    except ValueError:
        print(f"HATA: {hedef} proje kökü {kok} altında değil", file=sys.stderr)
        return 2
    zincir = [Path(".")] + [Path(*goreli.parts[: i + 1]) for i in range(len(goreli.parts))]
    for d in zincir:
        n = kok / d / NOT_ADI
        baslik = (d / NOT_ADI).as_posix()
        if n.exists():
            print(f"===== {baslik}")
            print(oku(n).rstrip())
            print()
        else:
            print(f"===== {baslik}  (not yok)")
            print()
    return 0


def komut_iskelet(kok, args):
    dal = Path(args.klasor).resolve()
    goreli = dal.relative_to(kok)
    tum = dosyalar(kok)
    dk = dallar(kok, tum)
    ogeler = sorted(dal_ogeleri(kok, goreli, tum, dk), key=lambda x: (not x.endswith("/"), x.lower()))
    n = dal / NOT_ADI
    if n.exists():
        metin = oku(n)
        listede = {g for g, _ in icerik_girdileri(metin)}
        eksik = [o for o in ogeler if o not in listede and o.rstrip("/") not in listede]
        if not icerik_var(metin):
            print(f"{n} var ama '## İçerik' bölümü yok. Şu bölümü ekle:\n\n## İçerik")
            eksik = ogeler
        elif eksik:
            print(f"{n} İçerik bölümüne eklenecekler:")
        else:
            print(f"{n} güncel; eklenecek öğe yok.")
        for o in eksik:
            print(f"- `{o}` — ?")
        return 0
    satirlar = [f"# {dal.name if goreli != Path('.') else kok.name}", "Amaç: ?", "", "## İçerik"]
    satirlar += [f"- `{o}` — ?" for o in ogeler] or ["- (henüz dosya yok)"]
    satirlar += ["", "## Kurallar", "- ?", "", "## Bağlantılar", "- Kullanan: ?", "- Kullandığı: ?", ""]
    n.write_text("\n".join(satirlar), encoding="utf-8", newline="\n")
    print(f"Oluşturuldu: {n}  ('?' olan yerleri doldur; gereksiz satırları sil)")
    return 0


def komut_kontrol(kok, args):
    tum = dosyalar(kok)
    dk = dallar(kok, tum)
    notlu = {p.parent for p in tum if p.name == NOT_ADI}
    tum_degisen = degisen_dosyalar(kok)
    degisen = [p for p in tum_degisen if (kok / p).is_file()]
    if args.hepsi:
        kapsam = dk | notlu
    else:
        kapsam = set()
        for p in tum_degisen:
            ata = p.parent
            while True:
                if ata in dk or ata in notlu:
                    kapsam.add(ata)
                if ata == Path("."):
                    break
                ata = ata.parent
    hatalar, uyarilar = [], []
    for d in sorted(kapsam, key=lambda x: x.parts):
        n = kok / d / NOT_ADI
        ad = (d / NOT_ADI).as_posix()
        if d not in dk and n.exists() and not any((kok / d / g.rstrip("/")).exists() for g, _ in icerik_girdileri(oku(n))):
            hatalar.append(f"{ad}: bu klasörde artık kod yok; notu sil ya da üst dalın notundan çıkar")
            continue
        if not n.exists():
            hatalar.append(f"{ad}: not yok (oluştur: dal.py iskelet {d.as_posix()})")
            continue
        metin = oku(n)
        if not icerik_var(metin):
            hatalar.append(f"{ad}: '## İçerik' bölümü yok (dal.py iskelet {d.as_posix()})")
            continue
        if re.search(r"(—|-)\s*\?\s*$|^Amaç:\s*\?\s*$", metin, re.M):
            hatalar.append(f"{ad}: doldurulmamış '?' yerleri var")
        girdiler = icerik_girdileri(metin)
        listede = {g.rstrip("/") for g, _ in girdiler}
        for g, _ in girdiler:
            if not (kok / d / g.rstrip("/")).exists():
                hatalar.append(f"{ad}: İçerik'te olan '{g}' artık yok")
        for o in sorted(dal_ogeleri(kok, d, tum, dk)):
            if o.rstrip("/") not in listede:
                hatalar.append(f"{ad}: '{o}' İçerik'te yok")
        if len(metin.splitlines()) > UZUN_NOT and d != Path("."):
            uyarilar.append(f"{ad}: {len(metin.splitlines())} satır; {UZUN_NOT} satırı geçmesin (dalı böl ya da kısalt)")
    for p, no, satir in yeni_yorumlar(kok, degisen):
        hatalar.append(f"{p.as_posix()}:{no}: koda yorum eklenmiş: {satir}  (sil; bilgi gerekiyorsa dalın {NOT_ADI} notuna yaz)")
    for p in degisen:
        if kod_mu(p):
            uzunluk = len(oku(kok / p).splitlines())
            if uzunluk > BUYUK_DOSYA:
                uyarilar.append(f"{p.as_posix()}: {uzunluk} satır; işin gerektirdiği yerde parçalara bölmeyi düşün")
    for f in (".dockerignore", ".npmignore"):
        y = kok / f
        if y.exists() and "CLAUDE.md" not in oku(y):
            uyarilar.append(f"{f}: '**/CLAUDE.md' satırı yok; notlar ürüne girebilir")
    for h in hatalar:
        print("HATA  " + h)
    for u in uyarilar:
        print("UYARI " + u)
    kapsam_metni = "tüm dallar" if args.hepsi else f"değişen {len(tum_degisen)} dosyanın dalları"
    if hatalar:
        print(f"\nSONUÇ: {len(hatalar)} hata ({kapsam_metni}). Düzeltip tekrar çalıştır.")
        return 1
    print(f"\nSONUÇ: TAMAM ({kapsam_metni}, {len(kapsam)} dal, {len(uyarilar)} uyarı)")
    return 0


def main():
    cikti_utf8()
    ap = argparse.ArgumentParser(prog="dal.py", description="Dal notları: hiyerarşik CLAUDE.md notları ve kontrolü")
    ap.add_argument("--kok", default=".", help="proje klasörü (varsayılan: içinde bulunulan git reposu)")
    alt = ap.add_subparsers(dest="komut", required=True)
    alt.add_parser("agac", help="dalları ve amaçlarını ağaç olarak göster")
    z = alt.add_parser("zincir", help="kökten hedef klasöre kadar tüm notları yazdır")
    z.add_argument("yol")
    i = alt.add_parser("iskelet", help="klasöre not şablonu oluştur ya da eksik İçerik öğelerini listele")
    i.add_argument("klasor")
    k = alt.add_parser("kontrol", help="notları ve yeni eklenen kod yorumlarını denetle")
    k.add_argument("--hepsi", action="store_true", help="yalnız değişen dalları değil tüm repoyu denetle")
    args = ap.parse_args()
    kok = kok_bul(getattr(args, "yol", None) or getattr(args, "klasor", None) or args.kok)
    try:
        return {"agac": komut_agac, "zincir": komut_zincir, "iskelet": komut_iskelet, "kontrol": komut_kontrol}[args.komut](kok, args)
    except BrokenPipeError:
        return 0


if __name__ == "__main__":
    sys.exit(main())
