# Monterey

A native ARM64 shell for the original 2019 **Oculus Quest** (codename `monterey`,
Snapdragon 835, Android 10 / API 29).

```
monterey:/ # cd /sdcard
monterey:/sdcard # ls
Alarms      DCIM       Movies         Pictures    Ringtones
Android     Documents  Music          Podcasts
Audiobooks  Download   Notifications  Recordings
monterey:/sdcard # cd /data/local/tmp
monterey:/data/local/tmp # pwd
/data/local/tmp
monterey:/data/local/tmp # cd /
monterey:/ # whoami
root
monterey:/ #
```

*(Captured from a real session on an Android ARM64 emulator with root. On a
non-rooted Quest 1 the same session shows `$` and `whoami` prints `shell`.)*

Monterey is a standalone compiled executable. Its parser, execution engine, job
control and line editor come from **GNU Bash 5.2.37** (with Readline),
cross-compiled for Android with the NDK. It does not wrap or launch
`/system/bin/sh` or `mksh`. Android's own utilities (`ls`, `getprop`, `logcat`,
`toybox`, …) run as normal external commands.

## Features

- Interactive, `-c "command"` and script execution, with Bash-compatible scripting
  (functions, aliases, arrays, `[[ ]]`, loops, `case`, arithmetic, here-docs,
  process substitution).
- Pipes, redirection, background jobs, job control (`Ctrl+Z`, `fg`, `bg`, `jobs`),
  and accurate exit codes (`127` command not found, `128+N` for signals).
- Readline line editing: arrow keys, `Ctrl+R` reverse search, tab completion,
  plus persistent history in `~/.monterey_history`. If `HOME` is `/` or
  read-only, as on Android, history goes to `/data/local/tmp/.monterey_history`.
- `Ctrl+C`, `Ctrl+D`, `Ctrl+Z`, terminal resize (`SIGWINCH` → `$COLUMNS`),
  UTF-8 and ANSI escape sequences.
- Prompt `monterey:<cwd> #` when the effective UID is 0, `monterey:<cwd> $`
  otherwise. The marker comes from `geteuid()`. The full path is always shown,
  never abbreviated to `~`.
- No banner, no background services, no network, no telemetry.
- `montereyinfo` builtin: device codename, Android version, SDK, CPU
  architecture, kernel, effective UID, memory and shell version. It only reads
  system properties and never changes them.

```
monterey:/ # montereyinfo
Device codename:  monterey (Oculus Quest, 2019)
Device model:     Quest
Android version:  10
SDK version:      29
CPU architecture: aarch64 (ABI arm64-v8a)
Kernel version:   Linux 4.4.205-perf+
Effective UID:    2000 (shell)
Memory:           1077 MiB available / 3808 MiB total
Shell version:    Monterey 1.0.0 (GNU bash 5.2.37(1)-release)
```

(Real output from a non-rooted Oculus Quest 1. With authorized root the UID line reads `0 (root) [root]`.)

### Root

Monterey never tries to obtain root. It runs with whatever privileges its parent
process gives it. Launched from an authorized root session (for example
`adb root` on a debuggable build, or an existing `su` you already have), it
shows `#`. Otherwise it is a normal unprivileged shell showing `$`. It contains
no exploits, privilege escalation or security bypasses, and it does not modify
the system.

## Install on a headset

Prebuilt binary: [`dist/arm64-v8a/monterey`](dist/arm64-v8a/monterey). A
release ZIP is in `dist/`.

```bash
scripts/install.sh                         # adb push to /data/local/tmp/monterey/
adb shell -t /data/local/tmp/monterey/monterey
```

From a root shell already on the device:

```
/data/local/tmp/monterey/monterey
```

Nothing is written to `/system`. Startup files:
`/data/local/tmp/monterey/montereyrc` (system-wide, optional) and then
`~/.montereyrc`.

## Command line

```
monterey                 interactive shell
monterey -c "command"    run a command
monterey script.sh       run a script
monterey --version       version information
monterey --help          options
```

All other GNU Bash options work too (`-i`, `-l`, `-x`, `--norc`, `--rcfile FILE`,
`-o pipefail`, …).

## Building (macOS Apple Silicon)

Requirements: the Android NDK (r23 or newer; tested with r29), `make`, `patch`,
and `clang` from the Xcode Command Line Tools. CMake + Ninja are optional.

```bash
scripts/build.sh            # -> dist/arm64-v8a/monterey  (aarch64-linux-android29)
scripts/build.sh host       # -> build/host/monterey (macOS build of the same sources, for tests)
scripts/package.sh          # -> dist/monterey-1.0.0-arm64-v8a.zip
```

Or with CMake:

```bash
cmake -S . -B build/cmake -G Ninja
cmake --build build/cmake                   # Android arm64 binary
cmake --build build/cmake --target monterey-release
ctest --test-dir build/cmake --output-on-failure
```

The NDK is found automatically from `$ANDROID_NDK_HOME`, `$ANDROID_NDK_ROOT`,
`$ANDROID_HOME/ndk/*`, `~/Library/Android/sdk/ndk/*` (newest version wins) or
Homebrew's `android-ndk` cask. If none is found, the script explains how to
install one (Android Studio → SDK Manager → *NDK (Side by side)*, or
`brew install --cask android-ndk`).

The build stages the sources in a temporary directory with no spaces in its
path, applies `patches/0001-monterey.patch` to the pristine Bash in
`upstream/bash`, adds Monterey's files from `src/` and `include/`, configures
for `aarch64-linux-android29` (PIE, `-Os`, stack protector, `_FORTIFY_SOURCE`,
full RELRO), strips the binary and runs [`scripts/verify.sh`](scripts/verify.sh),
which checks:

- ELF64 AArch64 PIE
- interpreter `/system/bin/linker64`
- only `libc.so` and `libdl.so` as dependencies
- API level 29

### Android-specific fixes in the patch

- Android ships no termcap/terminfo database, so a compiled-in ANSI/xterm
  entry keeps Readline editing working.
- `/tmp` doesn't exist on Android, so here-documents use `/data/local/tmp`.
- bionic's `faccessat(AT_EACCESS)` returns `EINVAL`, so `test -w` and `test -x`
  use Bash's `access()`/`stat()` fallback (`ac_cv_func_faccessat=no`).
- Android's default `PATH` is used when `PATH` is unset.
- `LANG` defaults to `C.UTF-8` when no locale is set, so multibyte editing works.

To change the Bash sources: edit a copy of `upstream/bash` and run
`scripts/make-patch.sh <copy>`. If you changed `parse.y`, regenerate the parser
with Bison 3.8.2 first.

## Tests

```bash
scripts/test.sh
```

1. **Binary verification** of `dist/arm64-v8a/monterey`.
2. **Functional suite** ([`tests/functional.sh`](tests/functional.sh)), run by
   Monterey itself. It covers prompt format and root/non-root marker, cwd
   tracking, exit codes, scripts, variables, aliases, functions, substitution,
   pipes and redirection, here-docs, globbing, loops, jobs, signals, UTF-8 and
   history. On Android it also checks `toybox`, `ls`, `getprop`, `id`,
   `whoami`, `uname`, `ps`, `top`, `df`, `du`, `grep`, `find`, `logcat` and
   `montereyinfo`.
3. **Interactive pty suite** ([`tests/interactive.exp`](tests/interactive.exp),
   `expect`). It covers the prompt with no banner, `cd` updating the prompt,
   up-arrow history, `Ctrl+R`, tab completion, `Ctrl+C` (status 130), `Ctrl+Z`
   with `jobs`, background jobs, terminal resize, UTF-8, `Ctrl+D`, and history
   persisting across sessions.

If an ADB device is attached, the suites run on it as the ADB user and also as
root or uid 2000 where authorized, using only `/data/local/tmp/monterey`.

### Test status for 1.0.0

| Environment | Result |
|---|---|
| ARM64 binary verification | passed |
| Host build (macOS arm64), functional | 49/49 passed |
| Android 14 ARM64 emulator (google_apis), root: functional + interactive | 65/65 + 22/22 passed |
| Same emulator, uid 2000 (`shell`): functional + interactive | 65/65 + 22/22 passed |
| **Physical Oculus Quest 1** (`monterey`, Android 10 / SDK 29, kernel 4.4.205, user build, not rooted), uid 2000: functional + interactive | 65/65 + 22/22 passed |
| Physical Oculus Quest 1 as root | not tested: no rooted headset available |

On macOS the interactive suite is skipped for the host build. Under `expect`,
macOS ptys drop keystrokes typed at a fresh Readline prompt, and stock GNU
Bash 5.2 behaves the same way. The suite passes on Android.

Measured on a Quest 1: about 27 ms startup (`monterey -c :`) and 1.4 MB RSS
for an interactive shell (Android's `mksh` in the same session: 1.8 MB). Binary
size: about 1.1 MB.

## Project layout

```
Monterey/
├── CMakeLists.txt          CMake front-end (drives scripts/build.sh)
├── LICENSE                 MIT (Monterey's own code)
├── THIRD_PARTY_NOTICES.md  GNU Bash GPLv3 notice and list of modifications
├── upstream/bash/          pristine GNU Bash 5.2.37 (GPLv3+)
├── patches/                Monterey's modifications to Bash
├── src/                    monterey.c, montereyinfo.def (builtin)
├── include/                monterey.h (name, version)
├── config/montereyrc       system-wide interactive startup file
├── scripts/                build, verify, test, package, install, make-patch
├── tests/                  functional.sh, interactive.exp
└── dist/arm64-v8a/monterey release executable
```

## License

Monterey's own code is MIT-licensed, © 2026 BoxyGT (aka comportedboxMPG). See
[`LICENSE`](LICENSE).

The `monterey` executable is a modified build of GNU Bash, so the binary as a
whole, and the Bash sources and patches, are under the **GNU GPL v3 or later**.
See [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) and
[`upstream/bash/COPYING`](upstream/bash/COPYING).
