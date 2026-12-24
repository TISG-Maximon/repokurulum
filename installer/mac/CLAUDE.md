# mac
Amaç: Mac'te `bilesenler.json`'daki bileşenleri Terminal menüsüyle kurmak.

## İçerik
- `kurulum.py` — menü, adım çalıştırıcı, kontrol, gizli anahtar sorma, anahtar aktarma (`i`/`d`, `--disa-aktar`, `--ice-aktar`, `--goster`), araç seçim kurallarını panoya kopyalama

## Kurallar
- Windows'a özel bileşenler `MAC_YOK`'ta; platforma göre farklı kurulanlar (git, node, uv, chrome, ffmpeg, claude, piper-tts, gemini-ses) `MAC_OZEL`'de. Yeni Windows'a özel bileşen eklenirse buraya da yazılır.
- Yollar `%USERPROFILE%` → `~`, `%LOCALAPPDATA%` → `~/Library/Application Support`; `.cmd/.bat/.ps1/.vbs` kaynakları kopyalanmaz.
- Ortam değişkenleri ve anahtarlar `~/.repokurulum/ortam.sh`'e (izin 600) yazılır; `.zprofile`, `.bash_profile`, `.zshrc` bunu `# >>> repokurulum >>>` bloğuyla bir kez yükler.
- Kullanıcının `CLAUDE.md`'sine yazılmaz; kurallar `~/.repokurulum/kurallar.md` ve panoya gider.
- `REPOKURULUM_SESSIZ=1` + `REPOKURULUM_BILESENLER` ile menüsüz çalışır (CI bunu kullanır).
- Python 3.12, yalnız standart kütüphane; `RepoKurulumMac.command` `uv run` ile başlatır.

## Bağlantılar
- Kullanan: `RepoKurulumMac.command`
- Kullandığı: `../bilesenler.json`, `../claude/` altındaki kopyalanacak dosyalar
