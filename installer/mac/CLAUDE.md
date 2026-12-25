# mac
Amaç: Mac'te `bilesenler.json`'daki bileşenleri Terminal menüsüyle kurmak.

## İçerik
- `aktar.py` — `.rka` şifreleme/çözme (Windows `aktar.ps1` ile aynı biçim)
- `google.py` — Google girişi (tarayıcı + 127.0.0.1 geri dönüş, PKCE), Drive `appDataFolder`, `~/.repokurulum/google.json`
- `repolar.py` — Repolarım (`~/.repokurulum/repolarim.json`): ekle, indir/güncelle, kaldır, içerik, `additionalDirectories` eşitleme, kurallar bölümü, `oner` ile GitHub'a öneri ve `repo-katalogu.json`'dan amaç/talimat (Windows `repolar.ps1` ile aynı mantık)
- `kurulum.py` — menü, adım çalıştırıcı, kontrol, gizli anahtar sorma, anahtar aktarma, Google eşitleme ve Repolarım (`g`/`i`/`d`/`r`, `--repo-ekle`, `--repo-oner`, `--repo-sil`, `--repo-listele`, `--google-bagla`, `--google-otomatik`, `--disa-aktar`, `--ice-aktar`, `--goster`; açılışta ve kurulum sonunda otomatik eşitler), araç seçim kurallarını `~/.claude/rules` dosyasına yazma

## Kurallar
- Windows'a özel bileşenler `MAC_YOK`'ta; platforma göre farklı kurulanlar (git, node, uv, chrome, ffmpeg, osv-scanner, gitleaks, claude, piper-tts, gemini-ses) `MAC_OZEL`'de. Yeni Windows'a özel bileşen eklenirse buraya da yazılır.
- Yollar `%USERPROFILE%` → `~`, `%LOCALAPPDATA%` → `~/Library/Application Support`; `.cmd/.bat/.ps1/.vbs` kaynakları kopyalanmaz.
- Ortam değişkenleri ve anahtarlar `~/.repokurulum/ortam.sh`'e (izin 600) yazılır; `.zprofile`, `.bash_profile`, `.zshrc` bunu `# >>> repokurulum >>>` bloğuyla bir kez yükler.
- Araç seçim kuralları `~/.claude/rules/repokurulum-arac-kurallari.md`'ye yazılır (`kural_dosyasi_yaz`, başlık `bilesenler.json` `kural_dosya_ust`). Kullanıcının `CLAUDE.md`'sine yalnız eski kopyalanmış bölümü silmek için ve onay alınarak dokunulur (`eski_kurallari_temizle`, yedekli).
- `REPOKURULUM_SESSIZ=1` + `REPOKURULUM_BILESENLER` ile menüsüz çalışır (CI bunu kullanır).
- Python 3.12, yalnız standart kütüphane; `RepoKurulumMac.command` `uv run` ile başlatır.

## Bağlantılar
- Kullanan: `RepoKurulumMac.command`
- Kullandığı: `../bilesenler.json`, `../claude/` altındaki kopyalanacak dosyalar
