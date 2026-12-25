# installer
Amaç: kurulumun kendisi; ne kurulacağı `bilesenler.json`'da, nasıl kurulacağı platform motorlarında.

## İçerik
- `bilesenler.json` — tüm bileşenler (id, kategori, varsayılan, gerekir, kontrol, kur adımları, kurallar) ve CLAUDE.md'ye kopyalanan araç seçim kuralları
- `RepoKurulum.ps1` — Windows motoru: WinForms penceresi (Claude/GLM sekmeleri), sessiz kurulum, güncelleme kontrolü, kural metni üretimi
- `aktar.ps1` — anahtarları (API anahtarları, GitHub hesapları) şifreli `.rka` biçiminde dosyaya ya da Google hesabına aktarır, içe alır, Google ile eşitler; 'Anahtarlar / Google' penceresi ve `-GoogleOtomatik` (kurulum penceresi açılışta ve kurulum sonunda çağırır)
- `repolar.ps1` — Repolarım: kullanıcının eklediği repolar (`%LOCALAPPDATA%\RepoKurulum\repolarim.json`), indirme/güncelleme, içerik ve bileşen ayrıntı penceresi, izinli klasörler, kurallar dosyasındaki 'Kendi repoların' bölümü; `RepoKurulum.ps1` içine yüklenir (`-RepoEkle/-RepoIndir/-RepoSil/-RepoListe`)
- `repo-katalogu.json` — önerilen repoların incelenmiş amacı ve kullanım talimatı; günlük görev doldurur, iki motor okur
- `google.ps1` — Google girişi (tarayıcı + 127.0.0.1 geri dönüş, PKCE) ve Drive `appDataFolder` okuma/yazma; `aktar.ps1` içine yüklenir
- `claude/` — kullanıcının `~/.claude`'una kopyalanan betikler, ajanlar ve skill'ler
- `mac/` — Mac motoru (`bilesenler.json`'u okur)

## Kurallar
- Araç seçim kuralları kurulu bileşenlerden üretilip `~/.claude/rules/repokurulum-arac-kurallari.md`'ye yazılır (`Write-KuralDosyasi`: açılışta, kurulum sonunda, sessiz kurulumda). Başlık ve "okundu" talimatı `bilesenler.json` `kural_dosya_ust`'ta. `CLAUDE.md`'ye yazılmaz; eski yapıştırılmış bölüm yalnız kullanıcı onayıyla, yedek alınarak silinir (`Remove-EskiKuralBolumu`).
- Repolarım: repo adresi yalnız `https://`, `git@`, `ssh://` biçiminde kabul edilir, `git clone -- <url>` ile indirilir (seçenek enjeksiyonu yok); dolu ve git olmayan klasöre indirilmez. Claude erişimi açık ve indirilmiş repolar `~/.claude/settings.json` `permissions.additionalDirectories`'e eklenir; eklediklerimiz `yonetilen_dizinler`'de tutulur, kullanıcının kendi girdilerine dokunulmaz. GLM erişimi `repokurulum-glm-ac.ps1` `repolarim.json`'dan `glm: true` olanları yazar. Talimat şablonları `bilesenler.json` `repo_sablonlari`.
- Repo önerisi: 'Repo Kurulum'a öner' işaretliyse herkese açık GitHub reposu `[repo-oneri] sahip/ad` başlıklı issue olur (kayıtlı `GITHUB_PAT*` ile; yetki yoksa tarayıcıda hazır sayfa). Özel ya da doğrulanamayan reponun adı asla gönderilmez. Katalogdaki amaç, kullanıcının kendi eklediği repolar için kurallar dosyasına yazılır; kullanıcının talimatı her zaman öncedir. Katalog kurulum adımı içermez ve kendiliğinden hiçbir şey kurmaz. Test: `REPOKURULUM_GITHUB_TEST_URL` (yalnız `http://127.0.0.1:<port>`, `tests/github_sahte.py`).
- Yeni bileşen yalnız `bilesenler.json`'a eklenir; iki motor da oradan okur. Her bileşene `kurallar` (ihtiyaç + öncelik) yazılır; sonra `docs/ARAC-SECIMI.md` yeniden üretilir ve `surum` artırılır.
- Adım türleri: winget, ps, calistir, mcp, mcp-http, uvtool, ayar, ortam, dosya-kopyala, hook-ekle, izin-ekle, etkilesimli. Mac'te winget/ps/hook-ekle/izin-ekle yoktur; yalnız bunlardan oluşan bileşen Mac'te görünmez. `etkilesimli` adımı `sor` alanı alabilir: çalışmadan önce o değeri sorar (`acik: true` ise yazılan görünür) ve argümanlardaki `{AD}` yerine koyar; sessiz kurulumda adım atlanır.
- `dosya-kopyala` hedefi yalnız içinde `repokurulum` işareti varsa üzerine yazılır; kopyalanan her dosya bu işareti taşımalı.
- MCP kaydı her zaman önce `claude mcp remove`, sonra `add` (idempotent). Windows'ta stdio sunucusu `cmd /c npx ...` ile eklenir.
- `bilesenler.json` LF, sonunda satır sonu yok; `RepoKurulum.ps1` ASCII + CRLF (PowerShell 5.1).
- `.rka` biçimi (Windows `aktar.ps1` ve Mac `kurulum.py` aynı): PBKDF2-SHA256 (200000 tur) → 32 bayt şifreleme + 32 bayt imza anahtarı; şifreleme HMAC-SHA256 sayaç akışı (`nonce || sayaç(4 bayt, büyük uç)`), imza HMAC-SHA256(`tuz || nonce || şifreli`). Biri değişirse ikisi birlikte değişir; `tests/aktar-ornek.rka` (şifre `ornek-sifre-2026`, sahte değerler) iki platformda da CI'da açılır.
- Google istemcisi `installer/google-istemci.json` (Google Cloud masaüstü istemcisi JSON'u, kullanıcı repoya ekler; bkz. `docs/GOOGLE-KURULUM.md`). Yoksa Google bölümü kapalı görünür, dosya ile aktarma çalışır.
- Google eşitleme: sunucu yok; yedek kullanıcının kendi Drive'ında `appDataFolder/repokurulum-anahtarlar.rka`, kendi şifresiyle şifreli. Yerelde yenileme anahtarı ve şifre: Windows `%LOCALAPPDATA%\RepoKurulum\google.json` (DPAPI), Mac `~/.repokurulum/google.json` (izin 600). Eşitleme: uzak dosya son eşitlemeden beri değiştiyse farklı değerler alınır, sonra yerel ∪ uzak farklıysa gönderilir. Kapsamlar yalnız `openid email drive.appdata` (hassas değil, Google incelemesi gerekmez); yeni kapsam eklemek kullanıcıları yeniden izne zorlar.
- Test: `REPOKURULUM_GOOGLE_TEST_URL` (sahte sunucu `tests/google_sahte.py`), `REPOKURULUM_GOOGLE_ISTEMCI`, `REPOKURULUM_GOOGLE_TARAYICI=yok` (adresi yazdırır), `REPOKURULUM_AKTAR_SIFRE`.
- Güvenlik (denetimden): içe alınan/eşitlenen anahtarlar yalnız izin listesindeki adlara yazılır (`Test-IzinliAd` / `ad_izinli`: bileşen `gizli` adları, `GLM_MODEL`, `GOOGLE_API_KEY`, `PIPER_SESLER`, `GITHUB_(PAT|GIRIS|MCP)_*`); `PATH`, `NODE_OPTIONS`, `REPOKURULUM_*` gibi adlar reddedilir. Değerde `\r \n \0` olamaz; `GITHUB_PAT_*` token biçiminde, `GITHUB_GIRIS_*` GitHub kullanıcı adı biçiminde olmalı (token `cmd` satırına girdiği için şart). `tur` 100000–2000000 dışındaysa dosya reddedilir; yazarken hep 200000. Şifre en az 8 karakter (`New-Zarf`/`zarf_olustur` içinde). Test değişkeni `REPOKURULUM_GOOGLE_TEST_URL` yalnız `http://127.0.0.1|localhost:<port>` kabul eder; `REPOKURULUM_GOOGLE_ISTEMCI` yalnız test adresiyle birlikte geçerli. Giriş dinleyicisi `state` tutmayan isteği yok sayar, sabit HTML döner, 5 sn zaman aşımı; girilen Gmail ile gelen hesap farklıysa bağlantı kaydedilmez.
- Aktarılan adlar: bileşenlerin `gizli` adları + `GITHUB_(PAT|GIRIS|MCP)_*` + `GLM_MODEL`, `GOOGLE_API_KEY`.
- CI (`.github/workflows/derle-test.yml`) gerçek Windows ve Mac'te sessiz kurulum yapar; yeni bileşen için orada test adımı eklenir.

## Bağlantılar
- Kullanan: `bootstrap.ps1`, `RepoKurulum.bat`, `RepoKurulumMac.command`
- Kullandığı: `claude/` (kopyalanan dosyalar)
