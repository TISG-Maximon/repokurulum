# claude
Amaç: kurulumun kullanıcının `~/.claude` (ve `~/.local/bin`) klasörüne kopyaladığı çalışma dosyaları.

## İçerik
- `agents/` — alt ajan tanımları (hizli-isci, derin-analist, dogrulayici, arastirmaci, glm-kodcu)
- `skills/` — kurulumun dağıttığı skill'ler
- `repokurulum-statusline.ps1` — durum satırı: model, efor, repo/dal, bağlam, 5 saatlik ve haftalık limit; limit bilgisini `limit-durum.json`'a yazar
- `repokurulum-limit-devam.ps1` — StopFailure (rate_limit) kancası: limit sıfırlanınca Claude'u kaldığı yerden uyandırır
- `repokurulum-baglanti-devam.ps1` — bağlantı hatasından sonra Claude'u "kaldığın yerden devam et" ile uyandırır (kesinti koruması)
- `repokurulum-kayit.ps1` — web sonuçlarını `~/ClaudeProjeler/.kayit`'e yazan ve aynı istekte oradan veren yerel kayıt (kesinti koruması)
- `repokurulum-hafiza.ps1` — oturum özetini NotebookLM "Claude Hafiza" notebook'una ekleyen SessionEnd/PreCompact kancası
- `repokurulum-notebooklm-tazele.vbs` — NotebookLM oturumunu 2 saatte bir gizli tazeleyen zamanlanmış görev
- `notebooklm-giris.cmd` — NotebookLM kalıcı girişi: sistemdeki Chrome/Edge ile açar (aracın kendi Chromium'u yoksa giriş 2 sn'de kapanıyordu), sonra bağlantıyı dener; hatada pencere açık kalır
- `repokurulum-hesap.ps1` — çoklu Claude hesabı: `~/.claude-hesaplar/<ad>` profili, ortak klasör bağlantıları, MCP aktarımı
- `repokurulum-gecis.ps1` — hesap geçişi: `Not` (eşzamanlı Stop kancası: devir notu ister), `Dur` (async Stop/StopFailure/UserPromptExpansion kancası: notu kaydeder, menü için Claude'u kapatır), `Kapat`, `Sonra` (terminal menüsü ve aynı konuşmayı seçilen hesapla açma), `Ayar`
- `gecis.md` — `/gecis` komutu; kanca yakalar, modele gitmez
- `repokurulum-hesaplar.ps1` — 'Claude hesaplari' penceresi: hesapları ve giriş durumunu listeler, `claude auth login` ile hesap bağlar (`-Giris <ad> -Eposta <adres>` ayrı pencerede), çıkış yapar; aynı e-posta iki adda bağlıysa uyarır. İşlevleri `repokurulum-gecis.ps1`'den yükler
- `claude-hesap.cmd` — `claude-hesap <ad>` komutu (hesap seçip Claude'u açar)
- `repokurulum-terminal.ps1` — Windows Terminal profillerini (Claude, hesaplar, GLM) yazar
- `repokurulum-oturum.ps1` — son pencereleri hatırla: oturum kaydı, liste penceresi, `wt` ile geri açma, açılışta soru
- `repokurulum-oturum.vbs` — açılış sorusunu pencere göstermeden başlatır
- `claude-geri.cmd` — `claude-geri` komutu (`-Liste`, `-Ac son`)
- `repokurulum-github.ps1` — çoklu GitHub hesabı: pencere, token doğrulama, `github-<ad>` MCP kayıtları; `-Kimlik` git kimlik yardımcısı (repoya göre hesabı kendisi seçer), `-GitKur` git ayarı, `-Yenile` ortam değişkenlerindeki hesapları MCP olarak yeniden bağlar (anahtar aktarımından sonra)
- `github-hesap.cmd` — `github-hesap` komutu
- `glm-kod.cmd` — GLM ile tek seferlik Claude Code (cmd)
- `glm-kod` — aynısı, Git Bash/Mac için
- `repokurulum-glm-ac.ps1` — ayrı GLM penceresi: model listesi, efor, klasör ve konuşma seçimi, `.claude-glm` profili; Repolarım'da GLM erişimi açık repoları izinli klasörlere yazar
- `repokurulum-glm-ayar.json` — GLM oturumlarına verilen `--settings` (WebSearch kapalı)

## Kurallar
- `.ps1`, `.cmd`, `.vbs`: ASCII + CRLF; `.cmd` içinde `claude`/`npm`/`npx` `call` ile çağrılır. `glm-kod` LF.
- Her dosyanın ilk satırlarında `repokurulum` işareti bulunur; yoksa kurulum güncelleyemez.
- Yeni dosya `bilesenler.json`'da bir bileşenin `dosya-kopyala` adımına eklenmeden kullanıcıya gitmez.
- Kancalar `hook-ekle` ile `settings.json`'a yazılır; SessionEnd varsayılan süresi kısa olduğundan `timeout` verilir.
- Devir notu: eşik geçilince `Not` kancası `additionalContext` ile Claude'a araç kullanmadan not yazdırır (`[[REPOKURULUM-DEVIR]]` işaretli düz cevap; dosya izni gerekmez, konuşmayla taşınır); `Dur` notu `gecis/devir-<oturum>.md`'ye yedekler. İstek limit penceresi başına bir kezdir (`istendi-*.json`, 30 dk tolerans, 10 dk en az ara, `stop_hook_active` iken asla): kayıt yazılmadan istek yapılmaz, yoksa döngü olur. %98 ve üstünde not istenmez.
- Eşik: bağlam ≤400 bin token ise %90, üstünde %85 (`Get-Esik`); kullanıcı `claude-hesap gecis sor 80` ile sabitleyebilir. Bağlamı ve özetleme penceresini durum satırı `gecis/baglam-<oturum>.json`'a yazar. `used_percentage` 2.1.336'dan beri özetleme penceresine (varsayılan ~400K) göredir, modele göre değil; token için `total_input_tokens` kullanılır. Pencere ≥450K ise geçişte `--autocompact` verilir, yoksa yeni hesap açılışta erken özetler.
- Hesap değişince yeni oturum ilk kullanıcı istemiyle (`--append-system-prompt` ile DEĞİL: sürdürülen konuşmada sistem istemi anlık kaydından gelir, yeni metin yok sayılır) yalnız özet verip kullanıcının `devam` yazmasını bekler. Aynı hesap limit yenilenince onaysız sürer. İstem metinleri çift tırnak, `%`, `&`, satır sonu içermemeli (PS 5.1 → yerel komut).
- `Test-Bosta`: kapatmadan önce transkriptteki son ana kayıt araçsız `assistant` olmalı; `user` ya da `tool_use` ise yeni tur çalışıyordur. Workflow limitte duraklayınca yalnız `agent_id`'li StopFailure gelir; ana oturum boşsa menü yine açılır.
- Remote Control açıksa (`CLAUDE_CODE_BRIDGE_SESSION_ID`) eşikte menü açılmaz, notun sonunda `/gecis <ad>` önerilir; limitte de Claude kapatılmaz (uzaktaki kullanıcı `/gecis <ad>` yazabilsin). `--remote-control [ad]` ardından gelen istemi ad sanar; argümanların başına konur.
- Arka planda iş varken `/gecis` engellenir, `/gecis [ad] zorla` geçer. Ultracode oturum ayarıdır; transkriptten anlaşılıp `--settings` dosyasıyla taşınır. 429 metninde `not your usage limit` geçiyorsa geçici sunucu sınırıdır, menü açılmaz.
- Hesap geçişi: Claude'u açan her betik (`ClaudeAc.bat`, `claude-hesap.cmd`, `repokurulum-oturum.ps1 -Devam`) `REPOKURULUM_GECIS=<sayı>` verir ve Claude kapanınca `gecis/istek-<sayı>.json` varsa `-Mod Sonra`'yı çağırır; bu değişken yoksa geçiş sorulmaz. Kanca yalnız güvenli anda (tur bitti, arka plan işi yok, transkript 2 sn değişmedi) Claude'u kapatır; hemen kapatılırsa konuşma kaydı yazılmamış olabilir. Durum satırı yüzdeyi turdan sonra yazdığı için kanca 3 sn bekleyip okur; durum satırı ortak limit dosyasına yalnız kendi oturumunun değeri değişince yazar (boştaki pencere eski değerle ezmesin). İç içe Claude ve `-p` çalışmalarına dokunulmaz.
- Geçiş aynı oturum kimliğiyle `--resume` yapar; kopya (branch) açılmaması için `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1` verilir. Giriş dosyaları (`.credentials.json`) okunmaz, kopyalanmaz; yalnız varlığına bakılır. Sormadan geçiş (`otomatik`) varsayılan değildir: Anthropic'in metinleri buna açıkça izin vermiyor. Sunucu 403 verirse aşmaya çalışılmaz.
- Geçişte `birak-<oturum>-<hesap>.txt` yazılır; `limit-devam` bunu görünce beklemeyi bırakır (iki süreç aynı konuşmaya yazmasın).
- Ek hesap profilleri `tasks`, `file-history`, `plans` dahil klasörleri bağlantıyla paylaşır; bağlanmadan önce profildeki dosyalar `Merge-Klasor` ile birleştirilir, taşınamayan dosya silinmez.
- GitHub hesap seçimi kullanıcıya sorulmaz: git için `credential.https://github.com.helper` listesi `''` + `repokurulum-github.ps1 -Kimlik` (+ varsa `manager`) ve `useHttpPath=true`; hesap sırası repo eşlemesi (`%LOCALAPPDATA%\RepoKurulum\github-repo-hesap.json`) → repoya yazabilen → okuyabilen → adı sahiple aynı olan. Yardımcı stdout'a yalnız `username=`/`password=` yazar; başka çıktı git'i bozar. Yalnız `protocol=https host=github.com` için ve yalnız token biçimine (`ghp_|gho_|ghu_|ghs_|github_pat_`) uyan değerlerle çalışır; `-Yenile` token'ı `/user` ile doğrulayıp `GITHUB_GIRIS_*`'ı düzeltir.
- Ek hesap ve GLM profilleri `rules` klasörünü bağlantıyla paylaşır; profil `CLAUDE.md`'si kopyalanmaz, `@~/.claude/CLAUDE.md` içe aktarma satırıyla ana dosyaya bağlanır (`Set-ProfilClaudeMd`); profilde Claude'un eklediği notlar korunur.
- GitHub hesap işlemleri pencerede değil `-Ekle`/`-Sil` alt sürecinde çalışır. `claude mcp` 20 sn cevap vermezse kayıt `~/.claude.json`'a doğrudan yazılır (yedek `.repokurulum.bak`); sonuç çıkış kodundan değil dosyadan doğrulanır. `.claude.json` `JavaScriptSerializer` ile okunur: `ConvertFrom-Json` yalnız harf büyüklüğü farklı anahtarlarda (`C:/` ve `c:/`) hata verir. Dosya okunamıyorsa dokunulmaz. Dış komut çıktısı süresiz beklenmez (alt süreç boruyu açık tutabilir).
- Oturum adı önceliği: kullanıcının verdiği `ad` → Claude `/rename` (`customTitle`; `ad` verildikten sonra değiştiyse öne geçer) → `oto_ad` (ilk listelemede sabitlenen otomatik ad) → otomatik başlık. `Basla` kancası bu alanları korur; `/clear` ile açılan yeni konuşma aynı sürecin `ad`'ını devralır. Adlı sekme `--suppressApplicationTitle` ile açılır, yoksa Claude başlığı değiştirir.
- `REPOKURULUM_GLM=1` olan GLM oturumları Claude'a ait kancaları (oturum kaydı, bağlantı devamı) atlar.

## Bağlantılar
- Kullanan: `../bilesenler.json` (kopyalama ve kanca adımları), `../RepoKurulum.ps1` (düğmeler bu betikleri başlatır), `../../ClaudeAc.bat`
