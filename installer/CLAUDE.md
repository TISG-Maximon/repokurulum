# installer
Amaç: kurulumun kendisi; ne kurulacağı `bilesenler.json`'da, nasıl kurulacağı platform motorlarında.

## İçerik
- `bilesenler.json` — tüm bileşenler (id, kategori, varsayılan, gerekir, kontrol, kur adımları, kurallar) ve CLAUDE.md'ye kopyalanan araç seçim kuralları
- `RepoKurulum.ps1` — Windows motoru: WinForms penceresi (Claude/GLM sekmeleri), sessiz kurulum, güncelleme kontrolü, kural metni üretimi
- `aktar.ps1` — anahtarları (API anahtarları, GitHub hesapları) şifreli `.rka` dosyasına dışa aktarır / dosyadan içe alır; kurulum penceresindeki 'Anahtarlari Aktar' düğmesi
- `claude/` — kullanıcının `~/.claude`'una kopyalanan betikler, ajanlar ve skill'ler
- `mac/` — Mac motoru (`bilesenler.json`'u okur)

## Kurallar
- Yeni bileşen yalnız `bilesenler.json`'a eklenir; iki motor da oradan okur. Her bileşene `kurallar` (ihtiyaç + öncelik) yazılır; sonra `docs/ARAC-SECIMI.md` yeniden üretilir ve `surum` artırılır.
- Adım türleri: winget, ps, calistir, mcp, mcp-http, uvtool, ayar, ortam, dosya-kopyala, hook-ekle, izin-ekle, etkilesimli. Mac'te winget/ps/hook-ekle/izin-ekle yoktur; yalnız bunlardan oluşan bileşen Mac'te görünmez.
- `dosya-kopyala` hedefi yalnız içinde `repokurulum` işareti varsa üzerine yazılır; kopyalanan her dosya bu işareti taşımalı.
- MCP kaydı her zaman önce `claude mcp remove`, sonra `add` (idempotent). Windows'ta stdio sunucusu `cmd /c npx ...` ile eklenir.
- `bilesenler.json` LF, sonunda satır sonu yok; `RepoKurulum.ps1` ASCII + CRLF (PowerShell 5.1).
- `.rka` biçimi (Windows `aktar.ps1` ve Mac `kurulum.py` aynı): PBKDF2-SHA256 (200000 tur) → 32 bayt şifreleme + 32 bayt imza anahtarı; şifreleme HMAC-SHA256 sayaç akışı (`nonce || sayaç(4 bayt, büyük uç)`), imza HMAC-SHA256(`tuz || nonce || şifreli`). Biri değişirse ikisi birlikte değişir; `tests/aktar-ornek.rka` (şifre `ornek-sifre-2026`, sahte değerler) iki platformda da CI'da açılır.
- Aktarılan adlar: bileşenlerin `gizli` adları + `GITHUB_(PAT|GIRIS|MCP)_*` + `GLM_MODEL`, `GOOGLE_API_KEY`.
- CI (`.github/workflows/derle-test.yml`) gerçek Windows ve Mac'te sessiz kurulum yapar; yeni bileşen için orada test adımı eklenir.

## Bağlantılar
- Kullanan: `bootstrap.ps1`, `RepoKurulum.bat`, `RepoKurulumMac.command`
- Kullandığı: `claude/` (kopyalanan dosyalar)
