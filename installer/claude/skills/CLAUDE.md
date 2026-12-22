# skills
Amaç: kurulumun `~/.claude/skills/<ad>/` altına kopyaladığı skill'ler.

## İçerik
- `video-seslendirme/` — senaryodan dikey hikaye videosu (görsel, ses, altyazı, kalite kontrolü)
- `dal-notlari/` — kodu yorumsuz tutan, klasör notlarını yöneten skill ve `dal.py`

## Kurallar
- Her skill klasöründe `SKILL.md` (YAML frontmatter: name, description) bulunur; description hangi istekte devreye gireceğini söyler.
- Python araçları `# /// script` bloklu, `uv run --script` ile çalışır; Windows ve Mac'te aynı komut kullanılır (`~/.claude/skills/...`).
- Skill klasörüne eklenen her dosya `bilesenler.json`'daki bileşenin `dosya-kopyala` listesine de eklenir; klasör toptan kopyalanmaz, bu yüzden bu `CLAUDE.md` notları kullanıcıya gitmez.
