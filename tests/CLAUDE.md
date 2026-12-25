# tests
Amaç: CI testlerinin kullandığı örnek girdiler ve sahte sunucular; kullanıcıya kurulmaz.

## İçerik
- `google_sahte.py` — Google token ve Drive `appDataFolder` uçlarını taklit eden yerel sunucu (`python google_sahte.py <port>`, `/durum` saklanan dosyaları gösterir)
- `github_sahte.py` — repo önerisi için GitHub issue uçlarını taklit eder (`/durum` gelenleri gösterir; yalnız `ghp_yazabilir1234567890` yazabilir)
- `aktar-ornek.rka` — Mac biçimiyle üretilmiş örnek anahtar dosyası (şifre `ornek-sifre-2026`, sahte değerler); Windows ve Mac CI açar
- `statusline-ornek.json` — durum satırı testi girdisi
- `transkript-ornek.jsonl` — oturum/çıkış testi transkripti

## Kurallar
- Gerçek anahtar ya da token koyma; değerler sahte olmalı.
- Sahte sunucu yalnız `code=sahte-kod`, `refresh_token=yenileme-1` ve `Bearer erisim-*` kabul eder; testler bu değerlere dayanır.
