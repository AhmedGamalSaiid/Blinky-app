#!/bin/sh
# Renders all the videos and copies the in-app loops into the app bundle sources.
set -e
cd "$(dirname "$0")/.."
sh scripts/setup.sh
npx remotion render Onboarding out/onboarding.mp4 --codec h264 --pixel-format yuv420p --color-space bt709 --crf 20
npx remotion render StillThere out/still-there.mp4 --codec h264 --pixel-format yuv420p --color-space bt709 --crf 20
npx remotion render Promo out/blinky-promo-16x9.mp4 --codec h264 --pixel-format yuv420p --color-space bt709 --crf 18
npx remotion render PromoVertical out/blinky-promo-9x16.mp4 --codec h264 --pixel-format yuv420p --color-space bt709 --crf 18
cp out/onboarding.mp4 ../Blinky/onboarding.mp4
cp out/still-there.mp4 ../Blinky/still-there.mp4
echo "done: out/, Blinky/onboarding.mp4 and Blinky/still-there.mp4"
