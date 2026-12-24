# CLAUDE.md

Bu repo, Windows'ta Claude Code + Playwright MCP + graphify ortamını kuran betikleri içerir.
Amaç: Windows ve Mac'te Claude Code ortamını (MCP, skill, ajan, kanca, GLM) tek tıkla kurmak ve güncel tutmak.

## Kurallar
- Kullanıcıyla Türkçe konuş.
- `.bat` dosyalarında: ASCII karakter kullan (Türkçe karakter yok), `.cmd` olan araçları (`claude`, `npm`, `npx`) her zaman `call` ile çağır, satır sonları CRLF olmalı (`.gitattributes` zorlar).
- Betikler idempotent olmalı: tekrar çalıştırıldığında kurulu olanı atlamalı, MCP kayıtlarını önce `claude mcp remove` ile silip sonra eklemeli.
- Windows'ta stdio MCP sunucuları `cmd /c npx ...` ile eklenir.
- Kod yorumu ekleme (kullanıcı kararı): yeni açıklama/yorum satırı yazma; açıklamayı sohbette yap. Çalışma için gerekli başlıklar ve `repokurulum` işaretleri hariç. Var olan yorumları silme.
- graphify'in PyPI adı `graphifyy`'dir; `uv tool install --python 3.12` ile kur.
- Dal notları: kod yorumsuz kalır; her klasörün amacı, içeriği ve kuralları o klasörün `CLAUDE.md` notundadır. Yazmadan önce `dal.py zincir <klasör>` ile notları oku, bitirince notları güncelle ve `dal.py kontrol` TAMAM olsun (`installer/claude/skills/dal-notlari`).

## Araçlar
- Tarayıcı işleri için Playwright MCP araçlarını (`browser_*`) kullan.
- `graphify-out/graph.json` varsa, geniş Grep/Glob aramasından önce `graphify query "<soru>"` ile grafiği sorgula.

## Yeni bileşen ekleme kuralı (kullanıcı kararı)
- Sadece **ücretsiz** araçlar eklenir. Ücret, abonelik veya ücretli API anahtarı isteyen (ücretsiz kotası olsa bile) eklenmez.
- `installer/bilesenler.json`'da aynı işi yapan bir bileşen zaten varsa yenisi eklenmez.
- Mevcut bileşenler silinmez; bu kural yalnızca bundan sonra eklenecekler için geçerlidir.
- İstisna: `glm-ajanlar` (GLM 5.3 kod ajanları) kullanıcının açık isteğiyle, kendi ücretsiz Z.ai API anahtarıyla kullanılmak üzere eklendi.
- İstisna: gerçekçi video klipleri kullanıcının kendi Gemini (Google AI Pro, Veo) kotasıyla, elle üretilir (kullanıcı kararı: "ücretsiz veya kotalı"). Kuruluma bileşen olarak eklenmez; `video-seslendirme` skill'i istem listesini hazırlar ve klipleri işler.
- İstisna: `gemini-ses` (Gemini TTS) kullanıcının açık isteğiyle, kendi ücretsiz kotalı Google AI Studio anahtarıyla; kota dolarsa Microsoft Emel'e düşer.
- Her yeni bileşene `kurallar` alanında ne işe yaradığı ve hangi ihtiyaçta kaçıncı sırada kullanılacağı yazılır.

## İçerik
- `installer/` — kurulum uygulaması, bileşen listesi ve kullanıcının `.claude` klasörüne kopyalanan dosyalar
- `scripts/` — elle çalıştırılan yardımcı .bat betikleri (doğrulama, graphify, ek MCP)
- `docs/` — `ARAC-SECIMI.md` (bileşen kurallarından üretilir, elle düzenlenmez), `GOOGLE-KURULUM.md` (Google eşitleme için tek seferlik Google Cloud ayarı) ve MIT repo listesi
- `tests/` — CI testlerinin kullandığı örnek girdiler ve sahte Google sunucusu
- `graphify-out/` — graphify grafiği (üretilmiş çıktı)
- `RepoKurulumBaslat.bat` — Windows'ta tek tıkla en güncel sürümü indirip kurulum penceresini açar (`bootstrap.ps1`'i çalıştırır)
- `bootstrap.ps1` — repoyu ZIP olarak `%LOCALAPPDATA%\RepoKurulum\app`'e indirir ve `installer/RepoKurulum.ps1`'i başlatır; CI bunu `RepoKurulum.exe`'ye derler
- `RepoKurulum.bat` — repo yerel kopyasından kurulum penceresini açar (`-Sessiz`, `-Liste` parametreleri)
- `RepoKurulumMac.command` — Mac başlatıcısı: Homebrew ve uv'yi hazırlar, repoyu `~/.repokurulum/app`'e indirir, `installer/mac/kurulum.py`'yi çalıştırır
- `ClaudeAc.bat` — klasör, hesap ve konuşma seçip Claude'u açar; Windows Terminal sekme profili de bunu çalıştırır
- `kurulum.bat` — eski, pencere açmayan tek parça kurulum (Claude + Playwright + graphify)
