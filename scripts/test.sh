#!/usr/bin/env bash
# Monterey test runner.
#  1. verifies the Android binaries (arm64-v8a: Quest 1/2/Pro/3/3S, API 29;
#     armeabi-v7a: Oculus Go, API 25) - ELF class, PIE, bionic deps, API level
#  2. runs the functional suite against a host build (same sources)
#  3. if an Android device or emulator is attached via ADB, pushes Monterey to
#     /data/local/tmp/monterey and runs the functional + interactive (pty)
#     suites there for every ABI the headset supports, as the ADB user and,
#     if authorized root is available
#     (adbd running as root or a working `su`), as root too.
# Nothing outside /data/local/tmp/monterey and /data/local/tmp/.monterey_history
# is written on the device.
#
#   scripts/test.sh            # all of the above
#   scripts/test.sh --no-device
#   ANDROID_SERIAL=xxxx scripts/test.sh
#
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEV_DIR=/data/local/tmp/monterey
rc=0
section() { printf '\n=== %s ===\n' "$*"; }
result() { if [ "$1" -eq 0 ]; then echo "--> OK"; else echo "--> FAILED"; rc=1; fi; }

for abi in arm64-v8a armeabi-v7a; do
  section "$abi binary verification"
  if [ -f "$ROOT/dist/$abi/monterey" ]; then
    "$ROOT/scripts/verify.sh" "$ROOT/dist/$abi/monterey" "$abi"; result $?
  else
    echo "dist/$abi/monterey not built (scripts/build.sh all)"; rc=1
  fi
done

section "Host functional suite"
[ -x "$ROOT/build/host/monterey" ] || "$ROOT/scripts/build.sh" host >/dev/null || exit 1
(cd / && "$ROOT/build/host/monterey" "$ROOT/tests/functional.sh" | grep -v '^PASS'); result $?

if [ "$(uname)" != Darwin ] && command -v expect >/dev/null; then
  section "Host interactive suite"
  H="$(mktemp -d)"
  LC_ALL=C.UTF-8 expect "$ROOT/tests/interactive.exp" '$' /usr/bin /usr/lo /usr/local/ -- \
    env -u PS1 LC_ALL=C.UTF-8 HOME="$H" "$ROOT/build/host/monterey" --norc | grep -v '^PASS'; result $?
  rm -rf "$H"
else
  echo; echo "(host interactive suite skipped on macOS: its pty/readline input polling"
  echo " drops keystrokes under expect for stock GNU bash too; run on a device/emulator)"
fi

[ "${1:-}" = --no-device ] && exit $rc
command -v adb >/dev/null || { echo "adb not found; skipping device tests"; exit $rc; }
if ! adb get-state >/dev/null 2>&1; then
  echo; echo "No ADB device attached; skipping on-device tests."; exit $rc
fi

section "Device: $(adb shell getprop ro.product.model | tr -d '\r') ($(adb shell getprop ro.product.device | tr -d '\r'), Android $(adb shell getprop ro.build.version.release | tr -d '\r'), SDK $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
abilist="$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
adb_uid="$(adb shell id -u | tr -d '\r')"
# Run as: the adb user, plus root/non-root counterpart when possible.
runs=("$adb_uid:")
if [ "$adb_uid" = 0 ]; then
  runs+=("2000:su 2000")
elif adb shell 'su 0 id -u' 2>/dev/null | tr -d '\r' | grep -qx 0; then
  runs+=("0:su 0")
elif adb shell 'su -c id -u' 2>/dev/null | tr -d '\r' | grep -qx 0; then
  runs+=("0:su -c")
fi

for abi in arm64-v8a armeabi-v7a; do
  [[ ",$abilist," == *",$abi,"* ]] || { echo; echo "(headset does not run $abi; skipped)"; continue; }
  [ -f "$ROOT/dist/$abi/monterey" ] || continue
  # the 32-bit build is tested in its own directory so an installed copy is untouched
  D="$DEV_DIR"; [ "$abi" = arm64-v8a ] || D="$DEV_DIR-$abi"
  adb shell mkdir -p "$D" >/dev/null
  adb push "$ROOT/dist/$abi/monterey" "$ROOT/config/montereyrc" "$ROOT/tests/functional.sh" "$D/" >/dev/null 2>&1 || exit 1
  adb shell chmod 755 "$D/monterey"
  echo; echo "[$abi] $(adb shell "$D/monterey" --version | head -1 | tr -d '\r')"

  for r in "${runs[@]}"; do
    uid="${r%%:*}"; pre="${r#*:}"
    mk='$'; [ "$uid" = 0 ] && mk='#'
    if [ "$pre" = "su -c" ]; then
      fcmd="su -c 'cd / && $D/monterey $D/functional.sh'"
      icmd=(adb shell -t -t su -c "$D/monterey --norc")
    else
      fcmd="cd / && $pre $D/monterey $D/functional.sh"
      icmd=(adb shell -t -t $pre "$D/monterey" --norc)
    fi
    section "Device functional suite ($abi, uid $uid)"
    adb shell "$fcmd" | tr -d '\r' | grep -v '^PASS'; result ${PIPESTATUS[0]}
    if command -v expect >/dev/null; then
      section "Device interactive suite ($abi, uid $uid, prompt '$mk')"
      adb shell rm -f /data/local/tmp/.monterey_history
      LC_ALL=en_US.UTF-8 expect "$ROOT/tests/interactive.exp" "$mk" /sdcard /sdcard/Downl /sdcard/Download/ -- "${icmd[@]}" \
        | grep -v '^PASS'; result ${PIPESTATUS[0]}
    fi
  done
  adb shell rm -f "$D/functional.sh"
  [ "$D" = "$DEV_DIR" ] || adb shell rm -rf "$D"
done
echo
[ $rc -eq 0 ] && echo "ALL TESTS PASSED" || echo "SOME TESTS FAILED"
exit $rc
