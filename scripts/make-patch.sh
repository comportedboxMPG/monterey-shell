#!/usr/bin/env bash
# Regenerate patches/0001-monterey.patch from a modified Bash tree.
#   scripts/make-patch.sh path/to/modified-bash
# The modified tree must NOT contain the Monterey-owned files
# (monterey.h, monterey.c, builtins/montereyinfo.def), which live in include/ and src/.
# If parse.y changed, regenerate y.tab.c/y.tab.h first with GNU Bison 3.8.2:
#   (cd path/to/modified-bash && bison -y -d parse.y)
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOD="$(cd "${1:?usage: make-patch.sh modified-bash-dir}" && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ln -s "$ROOT/upstream/bash" "$TMP/a"; ln -s "$MOD" "$TMP/b"
(cd "$TMP" && diff -ruN -x '*.o' -x '*.orig' a/ b/ || true) \
  | perl -pe 's/^((?:\+\+\+|---) \S+)\t.*$/$1/; s/^diff -ruN.*$//' | grep -v '^$' \
  > "$ROOT/patches/0001-monterey.patch"
grep '^+++' "$ROOT/patches/0001-monterey.patch"
