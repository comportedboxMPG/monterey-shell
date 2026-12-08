#!/usr/bin/env bash
# Verify a Monterey Android binary: AArch64 ELF, PIE, bionic-only deps,
# API level and no host/desktop library dependencies.
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
BIN="${1:?usage: verify.sh path/to/monterey [arm64-v8a|armeabi-v7a]}"
ABI="${2:-arm64-v8a}"
case "$ABI" in
  arm64-v8a)   CLASS=ELF64; MACH=AArch64; LINKER=/system/bin/linker64; MAXAPI=29 ;;
  armeabi-v7a) CLASS=ELF32; MACH=ARM;     LINKER=/system/bin/linker;   MAXAPI=25 ;;
  *) echo "verify: unknown ABI $ABI" >&2; exit 1 ;;
esac
if [[ -z "${READELF:-}" ]]; then
  # prefer the NDK's llvm-readelf, then any llvm-readelf, then GNU readelf
  for n in "${ANDROID_NDK_HOME:-/nonexistent}"/toolchains/llvm/prebuilt/*/bin/llvm-readelf \
           "${ANDROID_NDK_LATEST_HOME:-/nonexistent}"/toolchains/llvm/prebuilt/*/bin/llvm-readelf \
           "$HOME"/Library/Android/sdk/ndk/*/toolchains/llvm/prebuilt/*/bin/llvm-readelf; do
    [[ -x "$n" ]] && READELF="$n"
  done
  READELF="${READELF:-$(command -v llvm-readelf || command -v readelf || true)}"
fi
[[ -x "$READELF" ]] || { echo "verify: llvm-readelf not found" >&2; exit 1; }

fail=0
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; fail=1; }

echo "Verifying $BIN"
hdr="$("$READELF" -h "$BIN")"
grep -q "Class:.*$CLASS" <<<"$hdr" && ok "$CLASS" || bad "not $CLASS"
grep -qE "Machine:[[:space:]]+$MACH\$" <<<"$hdr" && ok "machine $MACH ($ABI)" || bad "machine is not $MACH"
grep -q 'Type:.*DYN' <<<"$hdr" && ok "position independent executable (PIE)" || bad "not PIE (Android requires PIE)"

interp="$("$READELF" -l "$BIN" | sed -n 's/.*Requesting program interpreter: \(.*\)]/\1/p')"
[[ "$interp" == "$LINKER" ]] && ok "interpreter $interp" || bad "interpreter '$interp' (expected $LINKER)"

needed="$("$READELF" -d "$BIN" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | tr '\n' ' ')"
echo "  NEEDED: $needed"
for lib in $needed; do
  case "$lib" in
    libc.so|libm.so|libdl.so|liblog.so) ok "system library $lib" ;;
    *) bad "unexpected shared library dependency $lib" ;;
  esac
done

note="$("$READELF" -n "$BIN" 2>/dev/null | grep -A2 'Android' || true)"
api="$(sed -n 's/.*Android API level \([0-9]*\).*/\1/p; s/.*description data: \([0-9a-f][0-9a-f]\) 00 00 00.*/0x\1/p' <<<"$note" | head -1)"
[[ "$api" == 0x* ]] && api=$((api))
if [[ -n "$api" ]]; then
  (( api <= MAXAPI )) && ok "built for Android API $api (runs on API $MAXAPI and newer)" || bad "API level $api > $MAXAPI"
fi

syms="$("$READELF" --dyn-syms -W "$BIN" | awk '$7=="UND"{print $8}' | sed 's/@.*//')"
for s in getpwent __system_property_get tcsetpgrp; do
  grep -qx "$s" <<<"$syms" && ok "imports $s from bionic"
done
size=$(wc -c <"$BIN" | tr -d ' ')
echo "  size: $size bytes"
exit $fail
