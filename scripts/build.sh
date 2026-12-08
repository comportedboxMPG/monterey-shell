#!/usr/bin/env bash
# Monterey build script: cross-compiles the Monterey shell for Oculus/Meta
# headsets, or builds it for the host PC.
#
#   scripts/build.sh            # arm64-v8a, API 29: Quest 1 / 2 / Pro / 3 / 3S
#                               #   -> dist/arm64-v8a/monterey
#   scripts/build.sh go         # armeabi-v7a, API 25: Oculus Go (Android 7.1)
#                               #   -> dist/armeabi-v7a/monterey
#   scripts/build.sh host       # host PC build (macOS / Linux) -> build/host/monterey
#   scripts/build.sh all        # all of the above
#
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-android}"

# select_abi ABI: sets API, TRIPLE (configure host) and CLANG (NDK compiler prefix)
select_abi() {
  ABI="$1"
  case "$ABI" in
    arm64-v8a)   API=29; TRIPLE=aarch64-linux-android;   CLANG=aarch64-linux-android29 ;;
    armeabi-v7a) API=25; TRIPLE=arm-linux-androideabi;   CLANG=armv7a-linux-androideabi25 ;;
    *) die "unsupported ABI $ABI" ;;
  esac
}
JOBS="$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 4)"

log() { printf '[monterey] %s\n' "$*"; }
die() { printf '[monterey] error: %s\n' "$*" >&2; exit 1; }

# GNU make cannot handle spaces in paths, so always build in a space-free
# staging directory.
STAGE_BASE="${MONTEREY_STAGE:-${TMPDIR:-/tmp}}"
STAGE_BASE="${STAGE_BASE%/}/monterey-build-$(id -u)"
case "$STAGE_BASE" in *" "*) STAGE_BASE="/tmp/monterey-build-$(id -u)";; esac
STAGE="$STAGE_BASE/$TARGET"   # refined per ABI in build_android

find_ndk() {
  local c
  for c in "${ANDROID_NDK_HOME:-}" "${ANDROID_NDK_ROOT:-}" "${ANDROID_NDK:-}"; do
    [[ -n "$c" && -d "$c/toolchains/llvm" ]] && { echo "$c"; return; }
  done
  for c in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk"; do
    [[ -n "$c" && -d "$c/ndk" ]] || continue
    local best
    best="$(ls -1 "$c/ndk" 2>/dev/null | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
    [[ -n "$best" && -d "$c/ndk/$best/toolchains/llvm" ]] && { echo "$c/ndk/$best"; return; }
  done
  for c in /opt/homebrew/share/android-ndk /usr/local/share/android-ndk; do
    [[ -d "$c/toolchains/llvm" ]] && { echo "$c"; return; }
  done
  return 1
}

stage_sources() {
  log "staging sources in $STAGE"
  rm -rf "$STAGE"
  mkdir -p "$STAGE"
  cp -R "$ROOT/upstream/bash" "$STAGE/src"
  for p in "$ROOT"/patches/*.patch; do
    log "applying $(basename "$p")"
    patch -s -p1 -d "$STAGE/src" < "$p"
  done
  cp "$ROOT/include/monterey.h" "$ROOT/src/monterey.c" "$STAGE/src/"
  cp "$ROOT/src/montereyinfo.def" "$STAGE/src/builtins/"
  # Patch touched configure inputs only; keep generated files newer so make
  # never tries to re-run autoconf.
  find "$STAGE/src" \( -name configure -o -name config.h.in \) -exec touch {} +
  touch "$STAGE/src/y.tab.c" "$STAGE/src/y.tab.h"
}

# Cache answers configure cannot determine while cross-compiling.  All are
# true for Android 10 bionic on arm64.
CROSS_CACHE=(
  bash_cv_termcap_lib=gnutermcap
  bash_cv_job_control_missing=present
  bash_cv_sys_named_pipes=present
  bash_cv_func_sigsetjmp=present
  bash_cv_must_reinstall_sighandlers=no
  bash_cv_unusable_rtsigs=no
  bash_cv_getcwd_malloc=yes
  bash_cv_dev_fd=standard
  bash_cv_dev_stdin=present
  bash_cv_printf_a_format=yes
  bash_cv_func_ctype_nonascii=no
  bash_cv_wcwidth_broken=no
  bash_cv_opendir_not_robust=no
  bash_cv_ulimit_maxfds=yes
  bash_cv_sys_siglist=no
  bash_cv_under_sys_siglist=no
  bash_cv_have_mbstate_t=yes
  bash_cv_func_snprintf=yes
  bash_cv_func_vsnprintf=yes
  bash_cv_wexitstatus_offset=8
  # bionic's faccessat() rejects AT_EACCESS with EINVAL, which breaks
  # `test -w` / `[ -x ]`; make Bash use its access()/stat() fallback.
  ac_cv_func_faccessat=no
  ac_cv_rl_version=8.2
)

COMMON_CONFIGURE=(
  --without-bash-malloc
  --disable-nls
  --enable-readline
  --enable-history
  --enable-bang-history
  --enable-job-control
  --enable-progcomp
  --enable-multibyte
  --enable-alias
  --enable-prompt-string-decoding
  --enable-directory-stack
  --enable-select
  --enable-process-substitution
  --enable-command-timing
  --disable-mem-scramble
)

# Parallel make, with a serial retry: Bash's makefiles can race under -j with
# older GNU make (e.g. Apple's make 3.81).
run_make() {
  if ! make -j"$JOBS" bash > "$STAGE/make.log" 2>&1; then
    log "parallel make failed; retrying serially"
    make bash >> "$STAGE/make.log" 2>&1 \
      || { tail -60 "$STAGE/make.log"; die "make failed (log: $STAGE/make.log)"; }
  fi
}

build_android() {
  select_abi "${1:-arm64-v8a}"
  STAGE="$STAGE_BASE/android-$ABI"
  local cache=("${CROSS_CACHE[@]}")
  # getpwent() exists in bionic only from API 26.
  if (( API >= 26 )); then cache+=(ac_cv_func_getpwent=yes); else cache+=(ac_cv_func_getpwent=no); fi
  local ndk tc
  ndk="$(find_ndk)" || die "Android NDK not found.
  Install it with Android Studio (SDK Manager > SDK Tools > NDK (Side by side)),
  or:  brew install --cask android-ndk
  or set ANDROID_NDK_HOME=/path/to/android-ndk"
  tc="$ndk/toolchains/llvm/prebuilt/darwin-x86_64"
  [[ -d "$tc" ]] || tc="$(ls -d "$ndk"/toolchains/llvm/prebuilt/* | head -1)"
  [[ -x "$tc/bin/${CLANG}-clang" ]] || die "NDK at $ndk has no ${CLANG}-clang"
  log "NDK: $ndk"

  stage_sources
  cd "$STAGE/src"
  local cflags="-std=gnu17 -Os -fPIE -fstack-protector-strong -D_FORTIFY_SOURCE=2 -ffunction-sections -fdata-sections -Wno-implicit-function-declaration -Wno-deprecated-non-prototype -Wno-parentheses -Wno-int-conversion -Wno-incompatible-function-pointer-types"
  log "configuring for ${CLANG} ($ABI)"
  env "${cache[@]}" \
    CC="$tc/bin/${CLANG}-clang" \
    AR="$tc/bin/llvm-ar" RANLIB="$tc/bin/llvm-ranlib" \
    CC_FOR_BUILD="$(command -v clang || command -v cc)" \
    CFLAGS="$cflags" CFLAGS_FOR_BUILD="-std=gnu17 -O2" \
    LDFLAGS="-pie -Wl,--gc-sections -Wl,-z,relro -Wl,-z,now -Wl,--hash-style=both" \
    ./configure --host="$TRIPLE" --build="$(sh ./support/config.guess)" \
      --prefix=/data/local/tmp/monterey "${COMMON_CONFIGURE[@]}" > "$STAGE/configure.log" 2>&1 \
    || { tail -30 "$STAGE/configure.log"; die "configure failed (log: $STAGE/configure.log)"; }

  log "compiling ($JOBS jobs)"
  run_make

  mkdir -p "$ROOT/dist/$ABI"
  "$tc/bin/llvm-strip" --strip-all -o "$ROOT/dist/$ABI/monterey" bash
  chmod 755 "$ROOT/dist/$ABI/monterey"
  log "built $ROOT/dist/$ABI/monterey"
  READELF="$tc/bin/llvm-readelf" "$ROOT/scripts/verify.sh" "$ROOT/dist/$ABI/monterey" "$ABI"
}

build_host() {
  stage_sources
  cd "$STAGE/src"
  log "configuring host build"
  # The bundled GNU termcap is what Android needs; on macOS link the system
  # ncurses like a normal Bash build (the SDK's <termcap.h> hides readline's
  # BC/UP definitions, which breaks linking against the bundled termcap).
  local termcap_cache=(bash_cv_termcap_lib=gnutermcap)
  [ "$(uname -s)" = Darwin ] && termcap_cache=()
  env ${termcap_cache[@]+"${termcap_cache[@]}"} CFLAGS_FOR_BUILD="-std=gnu17" CFLAGS="-std=gnu17 -O2 -Wno-implicit-function-declaration -Wno-deprecated-non-prototype -Wno-parentheses -Wno-int-conversion -Wno-incompatible-function-pointer-types -Wno-incompatible-pointer-types" \
    ./configure "${COMMON_CONFIGURE[@]}" > "$STAGE/configure.log" 2>&1 \
    || { tail -30 "$STAGE/configure.log"; die "configure failed"; }
  log "compiling ($JOBS jobs)"
  run_make
  mkdir -p "$ROOT/build/host"
  cp bash "$ROOT/build/host/monterey"
  log "built $ROOT/build/host/monterey"
}

case "$TARGET" in
  android|arm64|arm64-v8a|quest) build_android arm64-v8a ;;
  go|armv7|armeabi-v7a) build_android armeabi-v7a ;;
  all) build_android arm64-v8a; build_android armeabi-v7a; build_host ;;
  host) build_host ;;
  *) die "unknown target '$TARGET' (use: android | go | host | all)" ;;
esac
