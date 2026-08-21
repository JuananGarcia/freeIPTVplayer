#!/bin/bash
# Builds Free IPTV Player for macOS and installs it into /Applications.
#
#   ./tool/install_macos.sh            release (default)
#   ./tool/install_macos.sh --debug    debug build, for development
#
# Two things this script exists to get right:
#
# 1. It builds in a staging copy under /tmp. The project lives in ~/Documents,
#    which iCloud Drive re-decorates with extended attributes mid-build, and
#    codesign then refuses the bundle with "resource fork, Finder information,
#    or similar detritus not allowed".
#
# 2. It installs with `ditto` and does NOT re-sign. Xcode already ad-hoc signs
#    the bundle; running `codesign --deep` over a Flutter app afterwards
#    invalidates the nested framework signatures and the app launches to a
#    black window with no error at all.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
STAGING="/tmp/free-iptv-player-build"
APP_NAME="Free IPTV Player.app"
TARGET="/Applications/$APP_NAME"

MODE="release"
[ "${1:-}" = "--debug" ] && MODE="debug"
BUILD_DIR="$([ "$MODE" = "release" ] && echo Release || echo Debug)"

echo "▸ Preparando copia de trabajo fuera de iCloud"
mkdir -p "$STAGING"
rsync -a --delete \
  --exclude build --exclude .git --exclude .dart_tool \
  "$PROJECT_DIR/" "$STAGING/"
xattr -cr "$STAGING" 2>/dev/null || true

echo "▸ Resolviendo dependencias"
(cd "$STAGING" && flutter pub get >/dev/null)

echo "▸ Compilando ($MODE) — esto tarda unos minutos"
(cd "$STAGING" && flutter build macos "--$MODE")

BUILT="$STAGING/build/macos/Build/Products/$BUILD_DIR/Free IPTV Player.app"
[ -d "$BUILT" ] || { echo "✗ No se generó $BUILT"; exit 1; }

echo "▸ Instalando en $TARGET"
# Quit any running copy so it does not keep the database open.
pkill -f "$TARGET/Contents/MacOS" 2>/dev/null || true
sleep 1
rm -rf "$TARGET"
ditto "$BUILT" "$TARGET"

echo "▸ Comprobando la firma"
codesign --verify --strict "$TARGET" \
  && echo "  firma correcta" \
  || echo "  aviso: la firma no verifica, la app puede no abrir"

echo
echo "✓ Instalada: $TARGET"
echo "  Ábrela desde Launchpad, Spotlight o con: open -a \"Free IPTV Player\""
echo "  Tus listas viven en:"
echo "  ~/Library/Containers/io.github.juanangarcia.freeiptvplayer/Data/Documents/free_iptv_player.sqlite"
