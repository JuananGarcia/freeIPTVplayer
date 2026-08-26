#!/usr/bin/env bash
# Builds the 320x180 Android TV launcher banner from the brand mark.
#
# The launcher requires this exact size and renders a broken tile without it.
# Regenerate after changing assets/brand/app_mark.png.
set -euo pipefail

cd "$(dirname "$0")/.."

out=android/app/src/main/res/drawable-xhdpi/tv_banner.png
mkdir -p "$(dirname "$out")"

# The mark is centred on the app's near-black canvas rather than scaled to
# fill, so the logo keeps its proportions.
magick -size 320x180 'xc:#08080A' \
  \( assets/brand/app_mark.png -resize 132x132 \) \
  -gravity center -composite \
  "$out"

echo "wrote $out"
