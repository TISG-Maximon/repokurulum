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
- `repokurulum-hesap.ps1` — çoklu Claude hesabı: `~/.claude-hesaplar/<ad>` profili, ortak klasör bağlantıları, MCP aktarımı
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
- GitHub hesap seçimi kullanıcıya sorulmaz: git için `credential.https://github.com.helper` listesi `''` + `repokurulum-github.ps1 -Kimlik` (+ varsa `manager`) ve `useHttpPath=true`; hesap sırası repo eşlemesi (`%LOCALAPPDATA%\RepoKurulum\github-repo-hesap.json`) → repoya yazabilen → okuyabilen → adı sahiple aynı olan. Yardımcı stdout'a yalnız `username=`/`password=` yazar; başka çıktı git'i bozar. Yalnız `protocol=https host=github.com` için ve yalnız token biçimine (`ghp_|gho_|ghu_|ghs_|github_pat_`) uyan değerlerle çalışır; `-Yenile` token'ı `/user` ile doğrulayıp `GITHUB_GIRIS_*`'ı düzeltir.
- Ek hesap ve GLM profilleri `rules` klasörünü bağlantıyla paylaşır; profil `CLAUDE.md`'si kopyalanmaz, `@~/.claude/CLAUDE.md` içe aktarma satırıyla ana dosyaya bağlanır (`Set-ProfilClaudeMd`); profilde Claude'un eklediği notlar korunur.
- GitHub hesap işlemleri pencerede değil `-Ekle`/`-Sil` alt sürecinde çalışır. `claude mcp` 20 sn cevap vermezse kayıt `~/.claude.json`'a doğrudan yazılır (yedek `.repokurulum.bak`); sonuç çıkış kodundan değil dosyadan doğrulanır. `.claude.json` `JavaScriptSerializer` ile okunur: `ConvertFrom-Json` yalnız harf büyüklüğü farklı anahtarlarda (`C:/` ve `c:/`) hata verir. Dosya okunamıyorsa dokunulmaz. Dış komut çıktısı süresiz beklenmez (alt süreç boruyu açık tutabilir).
- Oturum adı önceliği: kullanıcının verdiği `ad` → Claude `/rename` (`customTitle`; `ad` verildikten sonra değiştiyse öne geçer) → `oto_ad` (ilk listelemede sabitlenen otomatik ad) → otomatik başlık. `Basla` kancası bu alanları korur; `/clear` ile açılan yeni konuşma aynı sürecin `ad`'ını devralır. Adlı sekme `--suppressApplicationTitle` ile açılır, yoksa Claude başlığı değiştirir.
- `REPOKURULUM_GLM=1` olan GLM oturumları Claude'a ait kancaları (oturum kaydı, bağlantı devamı) atlar.

## Bağlantılar
- Kullanan: `../bilesenler.json` (kopyalama ve kanca adımları), `../RepoKurulum.ps1` (düğmeler bu betikleri başlatır), `../../ClaudeAc.bat`
