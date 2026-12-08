# Third-party notices

## Licensing at a glance

| Part of this repository | License |
|---|---|
| Monterey's own files: `src/`, `include/`, `config/`, `scripts/`, `tests/`, `android/`, `.github/`, `CMakeLists.txt`, docs | MIT (see [`LICENSE`](LICENSE)), © 2026 BoxyGT (aka comportedboxMPG) |
| `upstream/bash/` (GNU Bash 5.2.37, unmodified) | GPL-3.0-or-later (see [`upstream/bash/COPYING`](upstream/bash/COPYING)) |
| `patches/0001-monterey.patch` (modifications to GNU Bash) | GPL-3.0-or-later, like the files it modifies |
| The compiled executables `dist/*/monterey`, the APKs and the release archives | GPL-3.0-or-later, because they contain a modified build of GNU Bash |
| Termux `terminal-view` / `terminal-emulator` v0.118.0, bundled in the APK | Apache-2.0 |

The MIT-licensed Monterey files are compatible with the GPL and are combined
into the GPL-licensed executable. Anyone redistributing the `monterey` binary
must follow the GNU GPL v3, including offering the complete corresponding
source. This repository is that source: `upstream/bash`, `patches/`, `src/`,
`include/` and `scripts/build.sh` rebuild the exact binary.

## GNU Bash 5.2.37

- Project: https://www.gnu.org/software/bash/
- Source: https://ftp.gnu.org/gnu/bash/bash-5.2.37.tar.gz
- SHA-256: `9599b22ecd1d5787ad7d3b7bf0c59f312b3396d1e281175dd1f8a4014da621ff`
- Signature: `bash-5.2.37.tar.gz.sig` verified as a good signature from
  Chet Ramey's key `7C0135FB088AAF6C66C650B9BB5869F064EA74AB`.
- Copyright (C) 1987-2022 Free Software Foundation, Inc.
- License: GNU General Public License version 3 or later.

GNU Bash includes GNU Readline and History (GPL-3.0-or-later) and the GNU
termcap library (GPL-2.0-or-later) under `upstream/bash/lib/`. These are linked
statically into `monterey`.

### Modifications made by Monterey (`patches/0001-monterey.patch`)

- `config-top.h`: default prompt `monterey:\P \$ `, `~/.montereyrc`, a
  system rc at `/data/local/tmp/monterey/montereyrc`, Android default `PATH`.
- `parse.y` (and the regenerated `y.tab.c`/`y.tab.h`, GNU Bison 3.8.2): new
  `\P` prompt escape giving the full working directory without `~`.
- `version.c`, `shell.c`: Monterey version and `--help` header.
- `variables.c`: default `HISTFILE` chosen by `monterey_default_histfile()`.
- `locale.c`: on Android, default to `LANG=C.UTF-8` when no locale is set.
- `lib/sh/tmpfile.c`: on Android, use `/data/local/tmp` for temporary files.
- (in `src/monterey.c`, not the patch) `mblen()` and `getgrent()` shims for
  Android API levels below 26 (Oculus Go).
- `lib/termcap/termcap.c`: compiled-in ANSI/xterm entry, since Android has no
  termcap/terminfo database.
- `Makefile.in`, `builtins/Makefile.in`: build `monterey.c` and the
  `montereyinfo` builtin.

## Termux terminal libraries (in the Monterey app)

- Project: https://github.com/termux/termux-app (modules `terminal-view` and
  `terminal-emulator`, version v0.118.0, fetched from JitPack at build time)
- License: Apache License 2.0, https://www.apache.org/licenses/LICENSE-2.0
- Copyright the Termux developers. The terminal emulator is derived from Jack
  Palevich's Android Terminal Emulator (Apache-2.0).
- Used unmodified for terminal emulation, rendering and the pseudo-terminal
  (`libtermux.so`). Apache-2.0 is compatible with GPLv3.

## Android NDK

The executable is compiled with the Android NDK's Clang/LLVM toolchain and
dynamically links to Android's system `libc.so` and `libdl.so` (bionic). No NDK
runtime libraries are redistributed.
