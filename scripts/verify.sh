#!/usr/bin/env bash
# Verify a Monterey Android binary: AArch64 ELF, PIE, bionic-only deps,
# API level and no host/desktop library dependencies.
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
BIN="${1:?usage: verify.sh path/to/monterey}"
READELF="${READELF:-$(command -v llvm-readelf || command -v readelf || true)}"
if [[ -z "$READELF" ]]; then
  for n in "$HOME"/Library/Android/sdk/ndk/*/toolchains/llvm/prebuilt/*/bin/llvm-readelf; do READELF="$n"; done
fi
[[ -x "$READELF" ]] || { echo "verify: llvm-readelf not found" >&2; exit 1; }

fail=0
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; fail=1; }

echo "Verifying $BIN"
hdr="$("$READELF" -h "$BIN")"
grep -q 'Class:.*ELF64' <<<"$hdr" && ok "ELF64" || bad "not ELF64"
grep -q 'Machine:.*AArch64' <<<"$hdr" && ok "machine AArch64 (arm64-v8a)" || bad "machine is not AArch64"
grep -q 'Type:.*DYN' <<<"$hdr" && ok "position independent executable (PIE)" || bad "not PIE (Android requires PIE)"

interp="$("$READELF" -l "$BIN" | sed -n 's/.*Requesting program interpreter: \(.*\)]/\1/p')"
[[ "$interp" == "/system/bin/linker64" ]] && ok "interpreter $interp" || bad "interpreter '$interp' (expected /system/bin/linker64)"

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
  (( api <= 29 )) && ok "built for Android API $api (runs on Android 10 / API 29)" || bad "API level $api > 29"
fi

syms="$("$READELF" --dyn-syms -W "$BIN" | awk '$7=="UND"{print $8}' | sed 's/@.*//')"
for s in getpwent __system_property_get tcsetpgrp; do
  grep -qx "$s" <<<"$syms" && ok "imports $s from bionic"
done
size=$(wc -c <"$BIN" | tr -d ' ')
echo "  size: $size bytes"
exit $fail
