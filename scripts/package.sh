#!/usr/bin/env bash
# Build the release assets in dist/release/:
#   monterey-<v>-android-arm64-v8a.zip    Quest 1/2/Pro/3/3S shell + ADB installer (from a PC)
#   monterey-<v>-android-armeabi-v7a.zip  Oculus Go shell + ADB installer (from a PC)
#   monterey-<v>-<os>-<arch>.tar.gz       PC build (runs Monterey on macOS / Linux)
#   monterey-terminal-<v>.apk             in-headset app (all headsets)
#   SHA256SUMS
# Only assets whose inputs exist are produced.
#   scripts/package.sh [--channel nightly]
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VER="$(sed -n 's/.*MONTEREY_VERSION *"\(.*\)".*/\1/p' "$ROOT/include/monterey.h")"
CHANNEL=stable; [ "${1:-}" = --channel ] && CHANNEL="${2:-stable}"
TAG="$VER"; [ "$CHANNEL" = nightly ] && TAG="nightly"
OUT="$ROOT/dist/release"; rm -rf "$OUT"; mkdir -p "$OUT"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
STAMP=202612080000

common_files() { # dir
  mkdir -p "$1/licenses"
  cp "$ROOT/README.md" "$ROOT/THIRD_PARTY_NOTICES.md" "$1/"
  cp "$ROOT/LICENSE" "$1/licenses/LICENSE-MIT-Monterey"
  cp "$ROOT/upstream/bash/COPYING" "$1/licenses/COPYING-GPLv3-GNU-Bash"
  cat > "$1/SOURCE.txt" <<TXT
Monterey $VER is built from GNU Bash 5.2.37 plus the Monterey patches.
Complete corresponding source: https://github.com/comportedboxMPG/monterey-shell
(upstream/bash, patches/, src/, include/, scripts/build.sh)
TXT
}

for abi in arm64-v8a armeabi-v7a; do
  [ -f "$ROOT/dist/$abi/monterey" ] || continue
  name="monterey-$TAG-android-$abi"; d="$TMP/$name"; mkdir -p "$d"
  common_files "$d"
  cp "$ROOT/dist/$abi/monterey" "$ROOT/config/montereyrc" "$ROOT/scripts/install.sh" "$d/"
  echo "$abi" > "$d/ABI"
  (cd "$TMP" && find "$name" -exec touch -t $STAMP {} + && zip -qrX "$OUT/$name.zip" "$name")
done

if [ -x "$ROOT/build/host/monterey" ]; then
  os="$(uname -s | tr '[:upper:]' '[:lower:]')"; [ "$os" = darwin ] && os=macos
  arch="$(uname -m)"; [ "$arch" = aarch64 ] && arch=arm64
  name="monterey-$TAG-$os-$arch"; d="$TMP/$name"; mkdir -p "$d"
  common_files "$d"
  cp "$ROOT/build/host/monterey" "$d/monterey"
  cp "$ROOT/config/montereyrc" "$d/montereyrc.example"
  cat > "$d/INSTALL.txt" <<TXT
Monterey $VER for $os ($arch) - the same shell, running on your PC.

  ./monterey                 start it here
  sudo install -m 755 monterey /usr/local/bin/monterey
  cp montereyrc.example ~/.montereyrc    (optional)

To put Monterey on a headset, use the android-*.zip (ADB) or the
monterey-terminal APK from the same release.
TXT
  (cd "$TMP" && find "$name" -exec touch -t $STAMP {} + && tar -czf "$OUT/$name.tar.gz" "$name")
fi

if [ "$CHANNEL" = nightly ]; then apk="$ROOT/dist/monterey-terminal-nightly.apk"; else apk="$ROOT/dist/monterey-terminal-$VER.apk"; fi
[ -f "$apk" ] && cp "$apk" "$OUT/"

(cd "$OUT" && shasum -a 256 * > SHA256SUMS)
echo "release assets ($CHANNEL) in dist/release:"
(cd "$OUT" && ls -l | awk 'NR>1{printf "  %-48s %8d\n", $9, $5}')
