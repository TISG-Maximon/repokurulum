# video-seslendirme
Amaç: senaryo JSON'undan WhatsApp/Instagram hikayesine uygun (1080x1920, ≤60 sn) seslendirmeli, altyazılı video üretmek.

## İçerik
- `seslendir.py` — komutlar (`yeni`, `olustur`, `gorsel`, `kalite` ...): ses motoru (Gemini → Emel → Piper), ses temizliği, sahne birleştirme, altyazı, kalite raporu
- `gorsel.py` — sahne görsellerini HTML'den tarayıcıyla (Edge/Chrome) PNG'ye çizer
- `parcalar.py` — 3B görünümlü teknik parça çizimleri (SVG)
- `ikon-dizin.json` — Fluent 3D emoji adları → indirme yolu
- `ornek-senaryo.json`, `ornek-gercekci.json` — `yeni` komutunun şablonları
- `ornekler/` — hazır tanıtım senaryoları
- `marka/` — logo

## Kurallar
- Ortak ayarlar (marka, ses, telaffuz, format) kullanıcıda `~/ClaudeProjeler/videolar/ayarlar.json`; senaryoda yalnız sahneler olur.
- Ses parçalarına açılış/kapanış geçişi, uğultu filtresi ve tepe sınırlayıcı uygulanır; Gemini sesinin sonundaki artık kırpılır. Bunlar kaldırılırsa başta/sonda "pat" sesi geri gelir.
- Gemini ses metnine talimat eklenmez (talimatı yüksek sesle okur); üretilen ses yazıya döktürülüp metinle karşılaştırılır.
- Kalite kontrolü KALDI ise video teslim edilmez.
- Gemini anahtarı `GEMINI_API_KEY` (Windows'ta kayıt defterinden de okunur); Piper sesleri `PIPER_SESLER` ya da `%LOCALAPPDATA%\piper-sesler`.

## Bağlantılar
- Kullanan: `SKILL.md`, `bilesenler.json` (`video-rehber`, `gemini-ses`, `piper-tts`)
- Kullandığı: ffmpeg, edge-tts, Gemini API, Edge/Chrome
