#!/bin/bash
# Opens the built app in the iPhone simulator and takes a picture of each screen.
# Usage: scripts/screenshots.sh <path to Dashwise.app> <output folder> <simulator id> [part of a name]
set -euo pipefail
app="$1"; out="$2"; sim="$3"; only="${4:-}"; id=com.krishnasathvik.dashwise
mkdir -p "$out"
xcrun simctl install "$sim" "$app"
xcrun simctl status_bar "$sim" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName ""

shot() { # name, seconds to wait, launch arguments
  local name="$1" wait="$2"; shift 2
  local file="$name${look:+-$look}"
  if [[ -n "$only" && "$name" != warmup && ! "$file" =~ $only ]]; then return; fi
  xcrun simctl terminate "$sim" $id 2>/dev/null || true
  xcrun simctl launch "$sim" $id -dwReset YES -dwStill YES -AppleLanguages "(en-US)" -AppleLocale en_US "$@" >/dev/null
  sleep "$wait"
  # A slow Mac may not have drawn the screen yet: an empty one makes a very small file.
  local tries=0
  while xcrun simctl io "$sim" screenshot "$out/$file.png" >/dev/null 2>&1; (( tries++ < 4 && $(stat -f %z "$out/$file.png" 2>/dev/null || echo 0) < 60000 )); do sleep 4; done
}
look=""; shot warmup 25
rm -f "$out/warmup.png"
for look in light dark; do
  xcrun simctl ui "$sim" appearance "$look"; sleep 2
  while read -r name wait open rest; do
    [[ -z "$name" || "$name" == \#* ]] && continue
    if [[ "$open" == - ]]; then shot "$name" "$wait" $rest; else shot "$name" "$wait" -dwOpen "${open//_/ }" $rest; fi
  done < scripts/screens.txt
done
