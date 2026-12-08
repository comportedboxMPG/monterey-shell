#!/usr/bin/env bash
# Install the Monterey shell on an attached headset over ADB (non-destructive):
# copies the binary and montereyrc to /data/local/tmp/monterey/.
# Picks the right build for the headset: arm64-v8a (Quest 1/2/Pro/3/3S) or
# armeabi-v7a (Oculus Go). Nothing on /system is modified.
# For the in-headset app instead:  adb install monterey-terminal-<version>.apk
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$ROOT/montereyrc" ] || ROOT="$(cd "$ROOT/.." && pwd)"   # running from the repo's scripts/
DEV_DIR=/data/local/tmp/monterey
adb get-state >/dev/null || { echo "No ADB device attached." >&2; exit 1; }

device="$(adb shell getprop ro.product.device | tr -d '\r')"
abilist="$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
[ -n "$abilist" ] || abilist="$(adb shell getprop ro.product.cpu.abi | tr -d '\r')"
case "$device" in
  pacific) name="Oculus Go" ;; monterey) name="Oculus Quest" ;; hollywood) name="Meta Quest 2" ;;
  seacliff) name="Meta Quest Pro" ;; eureka) name="Meta Quest 3" ;; panther) name="Meta Quest 3S" ;;
  *) name="unrecognised device '$device'" ;;
esac

bin=""
for abi in arm64-v8a armeabi-v7a; do
  [[ ",$abilist," == *",$abi,"* ]] || continue
  for c in "$ROOT/monterey" "$ROOT/$abi/monterey" "$ROOT/dist/$abi/monterey"; do
    if [ -f "$c" ] && { [ "$c" != "$ROOT/monterey" ] || [ "$(cat "$ROOT/ABI" 2>/dev/null)" = "$abi" ]; }; then
      bin="$c"; break 2
    fi
  done
done
[ -n "$bin" ] || { echo "No Monterey build here matches this headset's ABIs ($abilist)." >&2; exit 1; }

echo "Installing Monterey for $name ($abi) ..."
adb shell mkdir -p "$DEV_DIR"
adb push "$bin" "$DEV_DIR/monterey" >/dev/null
adb push "$ROOT/config/montereyrc" "$DEV_DIR/" >/dev/null 2>&1 || adb push "$ROOT/montereyrc" "$DEV_DIR/" >/dev/null
adb shell chmod 755 "$DEV_DIR/monterey"
adb shell "$DEV_DIR/monterey" --version | head -1
echo
echo "Installed. Start it with:"
echo "  adb shell -t $DEV_DIR/monterey"
echo "or, from an existing root session on the headset:"
echo "  $DEV_DIR/monterey"
