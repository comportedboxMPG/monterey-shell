#!/usr/bin/env bash
# Build the release ZIP: dist/monterey-<version>-arm64-v8a.zip
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VER="$(sed -n 's/.*MONTEREY_VERSION *"\(.*\)".*/\1/p' "$ROOT/include/monterey.h")"
NAME="monterey-$VER-arm64-v8a"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/$NAME/licenses"
cp "$ROOT/dist/arm64-v8a/monterey" "$ROOT/config/montereyrc" "$ROOT/README.md" \
   "$ROOT/THIRD_PARTY_NOTICES.md" "$ROOT/scripts/install.sh" "$TMP/$NAME/"
cp "$ROOT/LICENSE" "$TMP/$NAME/licenses/LICENSE-MIT-Monterey"
cp "$ROOT/upstream/bash/COPYING" "$TMP/$NAME/licenses/COPYING-GPLv3-GNU-Bash"
(cd "$ROOT/dist/arm64-v8a" && shasum -a 256 monterey) > "$TMP/$NAME/SHA256SUMS"
cat > "$TMP/$NAME/SOURCE.txt" <<TXT
Monterey $VER is built from GNU Bash 5.2.37 plus the Monterey patches.
Complete corresponding source: https://github.com/comportedboxMPG/monterey-shell
(upstream/bash, patches/, src/, include/, scripts/build.sh)
TXT
# install.sh in the zip expects the binary next to it
sed -i.bak 's#"\$ROOT/dist/arm64-v8a/monterey"#"$ROOT/monterey"#; s#"\$ROOT/config/montereyrc"#"$ROOT/montereyrc"#; s#ROOT="\$(cd "\$(dirname "\${BASH_SOURCE\[0\]}")/.." \&\& pwd)"#ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" \&\& pwd)"#' "$TMP/$NAME/install.sh"
rm -f "$TMP/$NAME/install.sh.bak"
rm -f "$ROOT/dist/$NAME.zip"
(cd "$TMP" && find "$NAME" -exec touch -t 202612080000 {} + && zip -qrX "$ROOT/dist/$NAME.zip" "$NAME")
echo "created dist/$NAME.zip"
unzip -l "$ROOT/dist/$NAME.zip"
