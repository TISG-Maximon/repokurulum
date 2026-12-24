# Google ile anahtar eşitleme: tek seferlik kurulum

Bu ayar **bir kez** yapılır, repoya eklenir ve sonra her PC'de (Windows ve Mac) kendiliğinden çalışır. Ücretsizdir; kart bilgisi istemez.

## Ne yapar?
- Repo Kurulum'da **Anahtarlar / Google** → Gmail adresini yaz → **Google ile bağlan**. Tarayıcıda Google giriş sayfası açılır; girişten sonra pencereye dönülür.
- API anahtarların ve GitHub hesapların **senin şifrenle şifrelenip** Google Drive'ındaki gizli uygulama klasörüne kaydedilir. Bu klasör Drive'da görünmez ve başka uygulamalar onu okuyamaz.
- Bağlandığın anda eşitleme başlar. Yeni bir PC'de aynı Gmail ile bağlanıp şifreni bir kez girince her şey yüklenir. Sonra elle bir şey yapman gerekmez; eşitleme kendiliğinden olur: açılışta, kurulumdan sonra, dosyadan içe aktarınca, GitHub hesabı ekleyince.
- Araya bir sunucu girmez: bilgisayar doğrudan Google'a bağlanır, veri yalnızca senin Google hesabında durur.

## 1. Google Cloud projesi
1. https://console.cloud.google.com adresine Gmail hesabınla gir.
2. Üstteki proje seçicide **Yeni proje** → ad: `RepoKurulum` → **Oluştur**.

## 2. Drive API'yi aç
1. Sol menü → **API'ler ve Hizmetler** → **Kitaplık**.
2. "Google Drive API" ara → **Etkinleştir**.

## 3. Uygulama bilgileri (OAuth izin ekranı)
1. Sol menü → **Google Auth Platform** (ya da **OAuth izin ekranı**) → **Başlayın**.
2. Uygulama adı: `Repo Kurulum`, destek e-postası: kendi Gmail'in → **İleri**.
3. Kitle: **Harici** → iletişim e-postası: kendi Gmail'in → koşulları kabul et → **Oluştur**.
4. **Veri erişimi** → **Kapsam ekle veya kaldır** → şu üçünü işaretle → **Güncelle** → **Kaydet**:
   - `openid`
   - `.../auth/userinfo.email`
   - `.../auth/drive.appdata` (listede yoksa altta "Manuel olarak kapsam ekle" kutusuna `https://www.googleapis.com/auth/drive.appdata` yaz)
5. **Kitle** → **Uygulamayı yayınla** → **Onayla** ("Üretimde" görünmeli). Bu adım şart: "Test" durumunda bağlantı 7 günde bir düşer. Bu kapsamlar hassas olmadığı için Google incelemesi gerekmez.

## 4. Masaüstü istemcisi
1. **İstemciler** → **İstemci oluştur** → Uygulama türü: **Masaüstü uygulaması** → ad: `Repo Kurulum` → **Oluştur**.
2. Açılan pencerede **JSON'u indir**.

## 5. Dosyayı repoya ekle
İndirilen dosyanın adını `google-istemci.json` yap ve repoda `installer/` klasörüne koy:
- GitHub'da repoyu aç → `installer` klasörü → **Add file** → **Upload files** → dosyayı sürükle → **Commit changes**.
- GitHub "secret" uyarısı gösterirse **It's used in tests / I'll fix it later** seçeneğiyle izin verebilirsin. Masaüstü uygulamalarında bu bilgi Google'a göre gizli sayılmaz. Tek başına hiçbir hesaba erişim vermez; yalnızca giriş sayfasında uygulamanın adını gösterir. Erişim için her kullanıcının kendi Google girişi ve izni gerekir.

Bundan sonra `RepoKurulumBaslat.bat` (ya da Mac'te `RepoKurulumMac.command`) her PC'de Google bağlantısını açık getirir.

## Sorun giderme
- **"Google bağlantısı henüz ayarlanmamış"**: `installer/google-istemci.json` repoda yok.
- **"Bu uygulama doğrulanmadı" uyarısı**: 3. adımdaki kapsamlar dışında bir kapsam eklenmiş olabilir; yalnızca üçü kalsın.
- **"Bağlantının süresi doldu"**: uygulama "Test" durumunda kalmış (3.5) ya da Google hesabından izin kaldırılmış. Yayınla, sonra **Google ile bağlan**'a yeniden bas.
- **Şifreyi unuttum**: Google'daki yedek eski şifre olmadan açılamaz. Anahtarların bulunduğu bir PC'de **Google ile bağlan** → şifre penceresinde **Şifremi unuttum** (Mac'te şifre yerine `yeni` yaz): yedek o PC'deki anahtarlarla ve yeni şifreyle değiştirilir.
