#!/bin/sh
# Renders the prayer card previews into out/prayer. Cards are laid out in points, so scale 2 is Retina size.
# Run scripts/setup.sh once first, for the fonts.
set -e
cd "$(dirname "$0")/.."
B=out/prayer-bundle O=out/prayer NONE='{}'
npx remotion bundle src/index.tsx --out-dir $B
mkdir -p $O/scenes $O/reduce-motion $O/ideas
video() { npx remotion render $B "$1" "$2" --scale "$3" --props "${4:-$NONE}" --codec h264 --pixel-format yuv420p --color-space bt709 --crf 16 --log error; }
still() { npx remotion still $B "$1" "$2" --scale "$3" --props "${4:-$NONE}" --frame "${5:-60}" --log error; }
n=0
for s in adhan checkIn lastCall prayed notYet; do
  n=$((n + 1))
  for l in en ar; do for m in light dark; do
    p="\"scene\":\"$s\",\"ar\":$([ $l = ar ] && echo true || echo false),\"dark\":$([ $m = dark ] && echo true || echo false)"
    video Prayer-$s $O/scenes/$n-$s-$l-$m.mp4 2 "{$p}"
    still Prayer-$s $O/reduce-motion/$n-$s-$l-$m.png 2 "{$p,\"still\":true}"
  done; done
done
video Prayer-Overview $O/overview.mp4 1.5
still Prayer-ReduceMotion $O/reduce-motion-overview.png 2
still Prayer-Props $O/props.png 2 "$NONE" 0
still Prayer-ActualSize $O/actual-size-en-light@2x.png 2 "$NONE" 0
still Prayer-ActualSize $O/actual-size-ar-dark@2x.png 2 '{"dark":true,"ar":true}' 0
video Prayer-Skies $O/ideas/skies-birds-lanterns.mp4 1.5
still Prayer-Skies $O/ideas/skies-birds-lanterns.png 2 "$NONE" 170
video Prayer-Ideas $O/ideas/jumuah-door-ramadan.mp4 2
video Prayer-CapBounce $O/ideas/cap-bounce.mp4 2
video Prayer-SettingsCap $O/ideas/settings-cap-en.mp4 3
video Prayer-SettingsCap $O/ideas/settings-cap-ar-dark.mp4 3 '{"dark":true,"ar":true}'
rm -rf $B
echo "done: $O"
