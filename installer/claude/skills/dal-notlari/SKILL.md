---
name: dal-notlari
description: Kod tabanında yazma, düzeltme ve refactor yaparken kullan. Kodun kendisine yorum ya da not yazılmaz; her klasörün (dalın) bilgisi o klasördeki CLAUDE.md notunda tutulur. Yazmaya başlamadan önce kökten dala kadar notlar okunur, iş bitince notlar güncellenip `dal.py kontrol` ile hiyerarşi ve yeni yorum denetlenir. Kullanıcı "kod tabanı notu", "dal notu", "hiyerarşi", "projeyi dallara böl" dediğinde de kullan.
---

# Dal notları

Kod tabanı düz koddur: koda açıklama, yorum, docstring ya da not yazılmaz. Bir klasörün (dalın) ne olduğu, içinde ne bulunduğu ve orada bilinmesi gerekenler, o klasördeki tek bir `CLAUDE.md` notunda durur. Claude Code bir klasördeki dosyayı okuduğunda ya da düzenlediğinde o klasörün `CLAUDE.md`'sini kendisi yükler. Aradaki üst dalların notları ise her zaman yüklenmez; bu yüzden zinciri aşağıdaki komutla oku.

Araç: `uv run --script ~/.claude/skills/dal-notlari/dal.py <komut>` (aşağıda kısaca `dal.py`). Komutu proje klasörünün içinde çalıştır.

| Komut | Ne yapar |
|---|---|
| `dal.py agac` | Tüm dalları ve her birinin `Amaç:` satırını ağaç olarak gösterir; notu olmayan dal `(NOT YOK)` görünür |
| `dal.py zincir <dosya-ya-da-klasör>` | Kökten o klasöre kadar her dalın notunu sırayla yazdırır |
| `dal.py iskelet <klasör>` | Notu yoksa şablon oluşturur; varsa İçerik'te eksik olan öğeleri listeler |
| `dal.py kontrol` | Değişen dosyaların dallarını denetler: eksik/eski not, İçerik uyumu, doldurulmamış `?`, koda yeni eklenmiş yorum. Hata varsa çıkış kodu 1 |
| `dal.py kontrol --hepsi` | Aynı denetim, tüm repo için |

## 1. Yazmaya başlamadan

1. Proje ilk kez açılıyorsa ya da iş birden çok dalı kapsıyorsa `dal.py agac` ile haritayı gör.
2. Dokunacağın her klasör için `dal.py zincir <klasör>` çalıştır ve notları oku. Notlardaki **Kurallar** bağlayıcıdır.
3. Notu olmayan bir dalda çalışacaksan önce o dalın dosyalarını oku, sonra işin sonunda notunu yaz (adım 3).
4. İşi alt ajana veriyorsan görev metnine `zincir` çıktısını ekle ya da ajana ilk iş olarak `zincir` çalıştırmasını yaz; alt ajanlar üst dalların notlarını kendiliğinden görmeyebilir.

## 2. Yazarken

- Koda yorum, docstring, açıklama satırı ya da `TODO` ekleme. Kalıcı olarak bilinmesi gereken bir bilgi çıkarsa onu dalın notuna, **Kurallar** altına yaz.
- Yalnız çalışma için gereken başlıklar istisnadır: shebang, `# /// script` bağımlılık bloğu, YAML frontmatter, lisans başlığı, araçların aradığı işaretler (`repokurulum`, `noqa`, `eslint-disable`, `@ts-...` gibi). Var olan yorumlara dokunma.
- **Bir dal = bir iş.** Dosya ~300-400 satırı ya da klasör ~8-10 kod dosyasını geçiyorsa ve iş zaten o koda dokunuyorsa, onu alt dala (alt klasör + kendi notu) böl. İşin dokunmadığı kodu bölmek için değiştirme.
- **Bağımlılık yönü:** Bir dal kendi alt dallarını ve kardeş dallarını yalnızca notlarında yazan giriş noktalarından kullanır. Döngüsel bağımlılık kurma. İki dalın ortak kodu, ikisinin en yakın ortak üst dalına gider.
- Yeni klasör açarken adı ne iş yaptığını söylesin. `utils`, `misc`, `helpers` gibi her şeyin toplandığı klasör açma.

## 3. Bitirirken

1. Dokunduğun her dalın notunu güncelle:
   - Dosya ya da alt klasör eklediysen, sildiysen ya da adını değiştirdiysen **İçerik**'i değiştir.
   - Dalın işi değiştiyse **Amaç**'ı, yeni bir tuzak ya da kural çıktıysa **Kurallar**'ı güncelle.
2. Yeni dal açtıysan `dal.py iskelet <klasör>` çalıştır ve `?` olan yerleri doldur; boş kalacak bölümleri sil. Üst dalın İçerik'ine yeni dalı ekle.
3. `dal.py kontrol` çalıştır. Tüm **HATA** satırlarını düzelt ve `SONUÇ: TAMAM` görene kadar tekrar çalıştır. **UYARI** satırlarını kullanıcıya bildir.
4. Kontrol geçmeden işi bitti sayma.

## Not biçimi

```markdown
# <klasör adı>
Amaç: <bu dalın tek cümlelik işi>

## İçerik
- `dosya.py` — <ne yapar, tek satır>
- `alt-dal/` — <ne yapar, tek satır>

## Kurallar
- <koddan hemen anlaşılmayan kural, tuzak ya da karar>

## Bağlantılar
- Kullanan: <bu dalı kullanan dallar>
- Kullandığı: <bu dalın kullandığı dallar ya da dış servisler>
```

- **İçerik** zorunludur. Dalın her kod dosyası ve her alt dalı burada tek satırla yer alır; listede olup diskte olmayan öğe hatadır.
- Yalnız koddan çabucak anlaşılmayanı yaz. Kodu tekrar etme; değişiklik geçmişi ve tarih yazma; not 60 satırı geçmesin. Uzuyorsa dal fazla iş yapıyordur, böl.
- Notlar Türkçe yazılır.
- Kök dalda kullanıcının kendi `CLAUDE.md`'si varsa ona yalnız `## İçerik` bölümünü ekle; başka bölümlerine dokunma.

## Var olan bir projede

- Kullanıcı istemedikçe bütün repoya bir seferde not yazma. Yalnız dokunduğun dalların notlarını oluştur; harita zamanla tamamlanır. Varsayılan `dal.py kontrol` bu yüzden yalnız değişen dalları denetler.
- Kullanıcı tüm projenin haritasını isterse `dal.py agac` ile `(NOT YOK)` dalları bul, her birini oku ve not yaz, sonra `dal.py kontrol --hepsi` ile denetle.

## Üretilen yapıyı etkilememe

- Notlar yalnız `CLAUDE.md` dosyalarıdır. Kodu, ayar dosyalarını ya da derleme çıktısını değiştirmez; `dal.py` hiçbir kod dosyasına yazmaz (`iskelet` yalnız yeni `CLAUDE.md` oluşturur).
- Proje klasörleri olduğu gibi ürüne kopyalıyorsa notların ürüne girmemesi için uygun dışlama satırını ekle: `.dockerignore` → `**/CLAUDE.md`; npm paketi → `.npmignore` ya da `package.json` `files`; statik site ya da paketleyici kopyalama ayarı → `CLAUDE.md` hariç. `dal.py kontrol`, `.dockerignore` ya da `.npmignore` bu satırı içermiyorsa uyarır.
