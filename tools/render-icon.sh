#!/bin/sh
# Renders Blinky/Assets.xcassets/AppIcon.appiconset from the mascot's drawing code.
set -e
cd "$(dirname "$0")/.."
OUT=Blinky/Assets.xcassets/AppIcon.appiconset
TMP=$(mktemp -d)
xcrun swiftc -parse-as-library -O Blinky/Theme.swift Blinky/BlinkyView.swift Blinky/PrayerProps.swift tools/render-icon.swift -o "$TMP/render"
"$TMP/render" "$TMP/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon.png" --out "$OUT/icon_${s}@1x.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$TMP/icon.png" --out "$OUT/icon_${s}@2x.png" >/dev/null
done
echo "icons written to $OUT"
