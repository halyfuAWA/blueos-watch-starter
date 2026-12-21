#!/usr/bin/env bash
# Fetch the BlueOS Studio packaging toolchain (blueos-pack) without installing the IDE.
#
# BlueOS Studio ships its packaging CLI inside the macOS .dmg at
#   BlueOS Studio.app/Contents/Resources/app/extensions/blueos-debugger/node_modules/blueos-pack
# There is no public npm release, so this script downloads the .dmg, extracts only the
# debugger's node_modules, adds the Linux native binaries the mac build lacks, and
# writes a `jax` wrapper you can call from any directory.
#
# Usage:  tools/fetch-toolchain.sh [--dir <toolchain-dir>]
# Then:   <toolchain-dir>/bin/jax build   (from a project root)
#
# Env:
#   BLUEOS_STUDIO_VERSION   BlueOS Studio version to fetch (default 2.2.1)
#   BLUEOS_TOOLCHAIN_HOME   Where to install (default ~/.blueos-toolchain)
set -euo pipefail

STUDIO_VERSION="${BLUEOS_STUDIO_VERSION:-2.2.1}"
TOOLCHAIN_HOME="${BLUEOS_TOOLCHAIN_HOME:-$HOME/.blueos-toolchain}"

while [ $# -gt 0 ]; do
  case "$1" in
    --dir) TOOLCHAIN_HOME="$2"; shift 2 ;;
    -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

DMG_URL="https://ide-extensionstatic.vivo.com.cn/ide-extension/blue-os-studio-m1-${STUDIO_VERSION}.dmg"
# The CDN answers 403 without a browser UA + a vivo referer.
UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
REFERER="https://studio.blueos.com.cn/install"
INNER="BlueOS Studio Installer/BlueOS Studio.app/Contents/Resources/app/extensions/blueos-debugger/node_modules"

log() { printf '\033[1;36m[toolchain]\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m[toolchain]\033[0m %s\n' "$*" >&2; exit 1; }

need() { command -v "$1" >/dev/null 2>&1; }

# --- 7z -------------------------------------------------------------------
find_7z() {
  for c in 7zz 7z 7za 7zr; do
    if command -v "$c" >/dev/null 2>&1; then echo "$c"; return 0; fi
  done
  # Fall back to a static 7zz in our own cache.
  local cached="$TOOLCHAIN_HOME/7zz/7zz"
  if [ -x "$cached" ]; then echo "$cached"; return 0; fi
  log "no 7z on PATH — downloading static 7zz"
  local ver="26.06"
  mkdir -p "$TOOLCHAIN_HOME/7zz"
  curl -fsSL -o "$TOOLCHAIN_HOME/7zz/7z.tar.xz" \
    "https://github.com/ip7z/7zip/releases/download/${ver}/7z2606-linux-x64.tar.xz" \
    || die "could not download 7zz (install p7zip-full and re-run)"
  tar -xJf "$TOOLCHAIN_HOME/7zz/7z.tar.xz" -C "$TOOLCHAIN_HOME/7zz"
  chmod +x "$cached" 2>/dev/null || true
  echo "$cached"
}

SEVENZIP="$(find_7z)"
log "using 7z: $SEVENZIP"

# --- dmg ------------------------------------------------------------------
DMG="$TOOLCHAIN_HOME/blueos-studio-${STUDIO_VERSION}.dmg"
mkdir -p "$TOOLCHAIN_HOME"
if [ ! -s "$DMG" ]; then
  log "downloading BlueOS Studio ${STUDIO_VERSION} dmg (~836 MB)…"
  curl -fL --retry 3 -A "$UA" -e "$REFERER" -o "$DMG.part" "$DMG_URL" \
    || die "dmg download failed: $DMG_URL"
  mv "$DMG.part" "$DMG"
else
  log "dmg already cached: $DMG"
fi

# --- extract only the debugger node_modules -------------------------------
BP_ROOT="$TOOLCHAIN_HOME/bp"
if [ ! -d "$BP_ROOT/$INNER/blueos-pack" ]; then
  log "extracting blueos-pack from dmg…"
  mkdir -p "$BP_ROOT"
  # 7z exits 2 on macOS symlinks it refuses to create; the files we need are still there.
  "$SEVENZIP" x -y -o"$BP_ROOT" "$DMG" "$INNER/*" >/dev/null 2>&1 || true
  [ -d "$BP_ROOT/$INNER/blueos-pack" ] || die "blueos-pack not found in dmg (structure changed?)"
fi

NM="$BP_ROOT/$INNER"
log "blueos-pack $(node -p "require('$NM/blueos-pack/package.json').version" 2>/dev/null || echo '?')"

# --- native binaries for Linux -------------------------------------------
if [ "$(uname -s)" = "Linux" ]; then
  ESBUILD_VER="$(node -p "require('$NM/esbuild/package.json').version" 2>/dev/null || true)"
  ROLLUP_VER="$(node -p "require('$NM/rollup/package.json').version" 2>/dev/null || true)"
  if [ ! -d "$NM/@esbuild/linux-x64" ] || [ ! -d "$NM/@rollup/rollup-linux-x64-gnu" ]; then
    log "adding Linux native packages (esbuild $ESBUILD_VER, rollup $ROLLUP_VER)…"
    TMP="$(mktemp -d)"
    ( cd "$TMP" && npm init -y >/dev/null 2>&1 \
      && npm i --ignore-scripts --no-audit --no-fund \
           "@esbuild/linux-x64@${ESBUILD_VER}" "@rollup/rollup-linux-x64-gnu@${ROLLUP_VER}" >/dev/null ) \
      || die "npm install of native packages failed"
    mkdir -p "$NM/@esbuild" "$NM/@rollup"
    cp -r "$TMP/node_modules/@esbuild/linux-x64" "$NM/@esbuild/"
    cp -r "$TMP/node_modules/@rollup/rollup-linux-x64-gnu" "$NM/@rollup/"
    rm -rf "$TMP"
  else
    log "Linux native packages already present"
  fi
fi

# --- jax wrapper ----------------------------------------------------------
mkdir -p "$TOOLCHAIN_HOME/bin"
cat > "$TOOLCHAIN_HOME/bin/jax" <<EOF
#!/usr/bin/env bash
exec node "$NM/blueos-pack/bin/index.js" "\$@"
EOF
chmod +x "$TOOLCHAIN_HOME/bin/jax"

log "jax -> $TOOLCHAIN_HOME/bin/jax"
"$TOOLCHAIN_HOME/bin/jax" --help 2>&1 | head -20 || true
log "done. add to PATH:  export PATH=\"$TOOLCHAIN_HOME/bin:\$PATH\""
