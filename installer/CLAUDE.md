# installer
Amaç: kurulumun kendisi; ne kurulacağı `bilesenler.json`'da, nasıl kurulacağı platform motorlarında.

## İçerik
- `bilesenler.json` — tüm bileşenler (id, kategori, varsayılan, gerekir, kontrol, kur adımları, kurallar) ve CLAUDE.md'ye kopyalanan araç seçim kuralları
- `RepoKurulum.ps1` — Windows motoru: WinForms penceresi (Claude/GLM sekmeleri), sessiz kurulum, güncelleme kontrolü, kural metni üretimi
- `claude/` — kullanıcının `~/.claude`'una kopyalanan betikler, ajanlar ve skill'ler
- `mac/` — Mac motoru (`bilesenler.json`'u okur)

## Kurallar
- Yeni bileşen yalnız `bilesenler.json`'a eklenir; iki motor da oradan okur. Her bileşene `kurallar` (ihtiyaç + öncelik) yazılır; sonra `docs/ARAC-SECIMI.md` yeniden üretilir ve `surum` artırılır.
- Adım türleri: winget, ps, calistir, mcp, mcp-http, uvtool, ayar, ortam, dosya-kopyala, hook-ekle, izin-ekle, etkilesimli. Mac'te winget/ps/hook-ekle/izin-ekle yoktur; yalnız bunlardan oluşan bileşen Mac'te görünmez.
- `dosya-kopyala` hedefi yalnız içinde `repokurulum` işareti varsa üzerine yazılır; kopyalanan her dosya bu işareti taşımalı.
- MCP kaydı her zaman önce `claude mcp remove`, sonra `add` (idempotent). Windows'ta stdio sunucusu `cmd /c npx ...` ile eklenir.
- `bilesenler.json` LF, sonunda satır sonu yok; `RepoKurulum.ps1` ASCII + CRLF (PowerShell 5.1).
- CI (`.github/workflows/derle-test.yml`) gerçek Windows ve Mac'te sessiz kurulum yapar; yeni bileşen için orada test adımı eklenir.

## Bağlantılar
- Kullanan: `bootstrap.ps1`, `RepoKurulum.bat`, `RepoKurulumMac.command`
- Kullandığı: `claude/` (kopyalanan dosyalar)
