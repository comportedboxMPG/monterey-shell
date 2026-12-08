#!/usr/bin/env bash
# Install Monterey on an attached headset over ADB (non-destructive):
# copies the binary and montereyrc to /data/local/tmp/monterey/.
# Nothing on /system is modified.
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEV_DIR=/data/local/tmp/monterey
adb get-state >/dev/null || { echo "No ADB device attached." >&2; exit 1; }
device="$(adb shell getprop ro.product.device | tr -d '\r')"
[ "$device" = monterey ] || echo "note: device codename is '$device', not 'monterey' (Oculus Quest 1); installing anyway."
adb shell mkdir -p "$DEV_DIR"
adb push "$ROOT/dist/arm64-v8a/monterey" "$ROOT/config/montereyrc" "$DEV_DIR/"
adb shell chmod 755 "$DEV_DIR/monterey"
echo
echo "Installed. Start it with:"
echo "  adb shell -t $DEV_DIR/monterey"
echo "or, from an existing root session on the headset:"
echo "  $DEV_DIR/monterey"
