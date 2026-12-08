#!/usr/bin/env bash
# Monterey test runner.
#  1. verifies the ARM64 release binary (ELF / PIE / bionic deps / API 29)
#  2. runs the functional suite against a host build (same sources)
#  3. if an Android device or emulator is attached via ADB, pushes Monterey to
#     /data/local/tmp/monterey and runs the functional + interactive (pty)
#     suites there, as the ADB user and, if authorized root is available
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
BIN="$ROOT/dist/arm64-v8a/monterey"
DEV_DIR=/data/local/tmp/monterey
rc=0
section() { printf '\n=== %s ===\n' "$*"; }
result() { if [ "$1" -eq 0 ]; then echo "--> OK"; else echo "--> FAILED"; rc=1; fi; }

section "ARM64 binary verification"
[ -f "$BIN" ] || "$ROOT/scripts/build.sh" android || exit 1
"$ROOT/scripts/verify.sh" "$BIN"; result $?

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
adb shell mkdir -p "$DEV_DIR" >/dev/null
adb push "$BIN" "$ROOT/config/montereyrc" "$ROOT/tests/functional.sh" "$DEV_DIR/" >/dev/null || exit 1
adb shell chmod 755 "$DEV_DIR/monterey"
adb shell "$DEV_DIR/monterey" --version | head -1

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

for r in "${runs[@]}"; do
  uid="${r%%:*}"; pre="${r#*:}"
  mk='$'; [ "$uid" = 0 ] && mk='#'
  if [ "$pre" = "su -c" ]; then
    fcmd="su -c 'cd / && $DEV_DIR/monterey $DEV_DIR/functional.sh'"
    icmd=(adb shell -t -t su -c "$DEV_DIR/monterey --norc")
  else
    fcmd="cd / && $pre $DEV_DIR/monterey $DEV_DIR/functional.sh"
    icmd=(adb shell -t -t $pre "$DEV_DIR/monterey" --norc)
  fi
  section "Device functional suite (uid $uid)"
  adb shell "$fcmd" | tr -d '\r' | grep -v '^PASS'; result ${PIPESTATUS[0]}
  if command -v expect >/dev/null; then
    section "Device interactive suite (uid $uid, prompt '$mk')"
    adb shell rm -f /data/local/tmp/.monterey_history
    LC_ALL=en_US.UTF-8 expect "$ROOT/tests/interactive.exp" "$mk" /sdcard /sdcard/Downl /sdcard/Download/ -- "${icmd[@]}" \
      | grep -v '^PASS'; result ${PIPESTATUS[0]}
  fi
done
adb shell rm -f "$DEV_DIR/functional.sh"
echo
[ $rc -eq 0 ] && echo "ALL TESTS PASSED" || echo "SOME TESTS FAILED"
exit $rc
