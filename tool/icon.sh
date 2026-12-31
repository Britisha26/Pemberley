#!/bin/sh
# Makes the phone app's icons from site/icon-512.png.
set -e
cd "$(dirname "$0")/.."
res=android/app/src/main/res
for d in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  sips -z "${d#*:}" "${d#*:}" site/icon-512.png --out "$res/mipmap-${d%:*}/ic_launcher.png" >/dev/null
done
mkdir -p $res/drawable-nodpi
cp site/icon-512.png $res/drawable-nodpi/icon.png
for f in ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png; do
  n=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
  sips -z "$n" "$n" site/icon-512.png --out "$f" >/dev/null
done
