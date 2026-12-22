# dal-notlari
Amaç: kodu yorumsuz tutup her klasörün bilgisini o klasörün `CLAUDE.md`'sinde hiyerarşik yönetmek.

## İçerik
- `dal.py` — `agac`, `zincir`, `iskelet`, `kontrol [--hepsi]` komutları; yalnız standart kütüphane

## Kurallar
- Dal = en az bir kod dosyası içeren klasör (ve kök). Dosya listesi `git ls-files` (gitignore'a uyar), git yoksa klasör taraması; `ATLANAN_KLASORLER` ve nokta ile başlayan klasörler (`.github` hariç) dışarıda.
- `kontrol` varsayılan olarak yalnız `git status`'taki değişen ve silinen dosyaların dallarını denetler; yorum taraması yalnız eklenen satırlarda yapılır (izlenmeyen dosyada tümü).
- Çalışma için gereken başlıklar (`MUAF` deseni, shebang, `# /// script` bloğu) yorum sayılmaz.
- `dal.py` kod dosyasına asla yazmaz; `iskelet` yalnız olmayan `CLAUDE.md`'yi oluşturur.
- Çıktı Türkçe ve UTF-8; Windows konsolu için `reconfigure` yapılır.
- CI'daki "Dal notlari" adımı gerçek Windows'ta Git Bash'ten aynı komutları dener; davranış değişirse orayı da güncelle.

## Bağlantılar
- Kullanan: `SKILL.md`, `bilesenler.json` (`dal-notlari` bileşeni), CI
