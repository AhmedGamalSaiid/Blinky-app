#!/bin/sh
# Copies the inputs the videos need: real app screenshots, the app's chimes, SF Pro Rounded and thmanyah sans (local only, not committed).
set -e
cd "$(dirname "$0")/.."
mkdir -p public/shots public/fonts public/sfx
cp ../screenshots/*.png public/shots/
cp ../Blinky/ChimeStart.wav ../Blinky/ChimeEnd.wav public/sfx/
cp /System/Library/Fonts/SFNSRounded.ttf public/fonts/ 2>/dev/null || echo "SF Pro Rounded not found; falling back to the system font"
cp ../Blinky/Fonts/*.otf public/fonts/ 2>/dev/null || echo "thmanyah sans not found; Arabic falls back to the system font"
echo "inputs ready"
