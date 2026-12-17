#!/bin/bash
# repokurulum
set -u
REPO="TISG-Maximon/repokurulum"
DAL="${REPOKURULUM_DAL:-HEAD}"
KOK="$HOME/.repokurulum"
HEDEF="$KOK/app"

echo "Repo Kurulum (Mac) hazirlaniyor..."
mkdir -p "$KOK"

if [ "$(uname)" != "Darwin" ] && [ -z "${REPOKURULUM_MAC_DISI:-}" ]; then
  echo "Bu dosya Mac icindir. Windows'ta RepoKurulumBaslat.bat kullan."
  exit 1
fi

for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  [ -x "$b" ] && eval "$("$b" shellenv)" && break
done
if ! command -v brew >/dev/null 2>&1 && [ "$(uname)" = "Darwin" ]; then
  echo
  echo "Homebrew (Mac paket yoneticisi) kuruluyor. Mac sifren istenebilir; yazarken gorunmez."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/tty || {
    echo "Homebrew kurulamadi. https://brew.sh adresindeki komutla elle kurup tekrar dene."; exit 1; }
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$b" ] && eval "$("$b" shellenv)" && break
  done
fi

export PATH="$HOME/.local/bin:$PATH"
if ! command -v uv >/dev/null 2>&1; then
  echo "uv kuruluyor..."
  curl -LsSf https://astral.sh/uv/install.sh | sh || brew install uv || { echo "uv kurulamadi."; exit 1; }
  export PATH="$HOME/.local/bin:$PATH"
fi

GECICI="$(mktemp -d)"
trap 'rm -rf "$GECICI"' EXIT
ok=0
for i in 1 2 3 4; do
  if curl -fsSL "https://codeload.github.com/$REPO/tar.gz/$DAL" -o "$GECICI/repo.tar.gz"; then ok=1; break; fi
  sleep $((i * 2))
done
if [ "$ok" != 1 ]; then
  if [ -f "$HEDEF/installer/bilesenler.json" ]; then
    echo "Indirilemedi; onceki indirilen surum kullaniliyor."
  else
    echo "Repo indirilemedi. Internet baglantini kontrol et."; exit 1
  fi
else
  mkdir -p "$GECICI/acik"
  tar -xzf "$GECICI/repo.tar.gz" -C "$GECICI/acik" --strip-components 1 || { echo "Arsiv acilamadi."; exit 1; }
  rm -rf "$HEDEF"
  mv "$GECICI/acik" "$HEDEF"
fi

if [ -n "${REPOKURULUM_SESSIZ:-}" ]; then
  uv run --no-project --python 3.12 python "$HEDEF/installer/mac/kurulum.py"
else
  uv run --no-project --python 3.12 python "$HEDEF/installer/mac/kurulum.py" </dev/tty
fi
kod=$?
if [ -z "${REPOKURULUM_SESSIZ:-}" ]; then
  echo
  read -r -p "Kapatmak icin Enter'a bas..." _ </dev/tty
fi
exit $kod
