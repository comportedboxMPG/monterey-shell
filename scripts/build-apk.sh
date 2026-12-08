#!/usr/bin/env bash
# Build the Monterey Terminal app (Oculus Go, Quest 1/2/Pro/3/3S):
#   scripts/build-apk.sh            # stable  -> dist/monterey-terminal-<version>.apk
#   scripts/build-apk.sh nightly    # nightly -> dist/monterey-terminal-nightly.apk
# Requires the Android SDK (platform 34 + build-tools) and JDK 17. Builds the
# arm64-v8a and armeabi-v7a shells first if they are missing.
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
die() { printf '[monterey] error: %s\n' "$*" >&2; exit 1; }

CHANNEL="${1:-stable}"
case "$CHANNEL" in stable|nightly) ;; *) die "channel must be stable or nightly" ;; esac
[ -f "$ROOT/dist/arm64-v8a/monterey" ] || "$ROOT/scripts/build.sh" android
[ -f "$ROOT/dist/armeabi-v7a/monterey" ] || "$ROOT/scripts/build.sh" go

if [ -z "${ANDROID_HOME:-}" ]; then
  for c in "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk" "$HOME/Android/Sdk"; do
    [ -n "$c" ] && [ -d "$c/platforms" ] && { export ANDROID_HOME="$c"; break; }
  done
fi
[ -n "${ANDROID_HOME:-}" ] || die "Android SDK not found; set ANDROID_HOME (install via Android Studio > SDK Manager)."

if [ -z "${JAVA_HOME:-}" ] || ! "$JAVA_HOME/bin/java" -version 2>&1 | grep -q '"17\.'; then
  JAVA_HOME="$(/usr/libexec/java_home -v 17 2>/dev/null || true)"
  [ -n "$JAVA_HOME" ] || die "JDK 17 not found (brew install --cask temurin@17)."
  export JAVA_HOME
fi

VER="$(sed -n 's/.*MONTEREY_VERSION *"\(.*\)".*/\1/p' "$ROOT/include/monterey.h")"
TASK="assemble$(tr '[:lower:]' '[:upper:]' <<<"${CHANNEL:0:1}")${CHANNEL:1}Release"
echo "[monterey] building Monterey Terminal $VER ($CHANNEL) (SDK: $ANDROID_HOME, JDK: $JAVA_HOME)"
(cd "$ROOT/android" && ./gradlew --no-daemon -q "$TASK")
if [ "$CHANNEL" = stable ]; then OUT="$ROOT/dist/monterey-terminal-$VER.apk"; else OUT="$ROOT/dist/monterey-terminal-nightly.apk"; fi
cp "$ROOT/android/app/build/outputs/apk/$CHANNEL/release/app-$CHANNEL-release.apk" "$OUT"
echo "[monterey] built ${OUT#$ROOT/}"
