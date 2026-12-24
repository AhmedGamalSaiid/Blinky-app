#!/bin/sh
# Launches the Debug build in each state and captures only Blinky's own windows into screenshots/.
# Usage: tools/screenshots.sh [scene ...]   scenes: onboarding1-3 settings break done stretch warning question prayer-card snooze menubar menu
set -e
cd "$(dirname "$0")/.."
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
APP=build/Build/Products/Debug/Blinky.app
OUT=screenshots; mkdir -p "$OUT"
[ -x build/windows ] || xcrun swiftc -O tools/windows.swift -o build/windows

# Largest on-screen Blinky window, or the one on the given layer.
win() { build/windows | awk -v L="$1" '$5==1 && (L=="" || $3==L) {a=$8*$9; if (a>m) {m=a; id=$1}} END {print id}'; }

launch() { pkill -x Blinky 2>/dev/null || true; sleep 0.5; open "$APP" --args -onboarded YES "$@"; }

shot() { # name wait layer [launch args...]
  name=$1 wait=$2 layer=$3; shift 3
  launch "$@"; sleep "$wait"
  id=$(win "$layer"); [ -n "$id" ] || { echo "no window for $name"; return 1; }
  screencapture -x -l "$id" "$OUT/$name.png" && echo "$OUT/$name.png"
}

scenes=${*:-"onboarding1 onboarding2 onboarding3 settings break done stretch warning question prayer-card snooze menubar"}
for s in $scenes; do case $s in
  onboarding1) shot $s 3 0 -onboarded NO -demoPage 0 ;;
  onboarding2) shot $s 3 0 -onboarded NO -demoPage 1 ;;
  onboarding3) shot $s 3 0 -onboarded NO -demoPage 2 ;;
  settings)    shot $s 3 0 -demo settings ;;
  break)       shot $s 4 "" -demo break -breakLength 20 ;;
  done)        shot $s 10.5 "" -demo break -breakLength 8 ;;
  stretch)     shot $s 4 "" -demo stretch ;;
  warning)     shot $s 2.5 "" -demo warning ;;
  question)    shot $s 3.5 "" -demo question ;;
  prayer-card) shot $s 5 "" -prayers NO -demo prayer -demoScene checkIn -demoSeconds 30 ;;
  snooze)      shot $s 2.5 "" -demo snooze ;;
  menu)        shot $s 1.8 101 -demo menu ;;  # the menu only stays open for a moment
  menubar)     launch -workInterval 1200; sleep 2; screencapture -x -R 1110,0,80,33 "$OUT/menubar.png"; echo "$OUT/menubar.png  (crop: adjust -R to where your menu bar puts Blinky)" ;;
esac; done
pkill -x Blinky || true
