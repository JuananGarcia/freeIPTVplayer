#!/bin/bash
# Regenerates every platform's app icon from tool/make_icon.swift.
#
# Run from the project root:  ./tool/generate_icons.sh
#
# There is no image dependency: the icon is drawn with CoreGraphics, and the
# Windows .ico is packed by a short Python script (Windows reads PNG-in-ICO).
set -euo pipefail

cd "$(dirname "$0")/.."
ICON="tool/make_icon.swift"

render() { swift "$ICON" "$1" "$2" ${3:-}; }

echo "▸ macOS"
# macOS icons are drawn inside a ~10% margin so they sit on Apple's icon grid
# instead of butting against neighbouring Dock icons.
MAC_DIR="macos/Runner/Assets.xcassets/AppIcon.appiconset"
for size in 16 32 64 128 256 512 1024; do
  render "$size" "$MAC_DIR/app_icon_$size.png" "--inset 0.098"
done

echo "▸ iOS"
IOS_DIR="ios/Runner/Assets.xcassets/AppIcon.appiconset"
# iOS masks the corners itself, so these are full-bleed.
declare -a IOS=(
  "40:Icon-App-20x20@2x.png"    "60:Icon-App-20x20@3x.png"
  "20:Icon-App-20x20@1x.png"    "29:Icon-App-29x29@1x.png"
  "58:Icon-App-29x29@2x.png"    "87:Icon-App-29x29@3x.png"
  "40:Icon-App-40x40@1x.png"    "80:Icon-App-40x40@2x.png"
  "120:Icon-App-40x40@3x.png"   "120:Icon-App-60x60@2x.png"
  "180:Icon-App-60x60@3x.png"   "76:Icon-App-76x76@1x.png"
  "152:Icon-App-76x76@2x.png"   "167:Icon-App-83.5x83.5@2x.png"
  "1024:Icon-App-1024x1024@1x.png"
)
for entry in "${IOS[@]}"; do
  render "${entry%%:*}" "$IOS_DIR/${entry##*:}"
done

echo "▸ Android"
declare -a ANDROID=(
  "48:mdpi" "72:hdpi" "96:xhdpi" "144:xxhdpi" "192:xxxhdpi"
)
for entry in "${ANDROID[@]}"; do
  size="${entry%%:*}"
  bucket="${entry##*:}"
  render "$size" "android/app/src/main/res/mipmap-$bucket/ic_launcher.png"
done

echo "▸ Windows"
TMP="$(mktemp -d)"
for size in 16 24 32 48 64 128 256; do
  render "$size" "$TMP/icon_$size.png"
done
python3 tool/pack_ico.py "windows/runner/resources/app_icon.ico" \
  "$TMP"/icon_16.png "$TMP"/icon_24.png "$TMP"/icon_32.png \
  "$TMP"/icon_48.png "$TMP"/icon_64.png "$TMP"/icon_128.png "$TMP"/icon_256.png
rm -rf "$TMP"

echo "▸ In-app mark"
mkdir -p assets/brand
render 512 "assets/brand/app_mark.png"

echo "✓ icons regenerated"
