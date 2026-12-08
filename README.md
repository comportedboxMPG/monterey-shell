# Monterey

A native shell for Oculus and Meta headsets. It is named after the original
2019 Oculus Quest (codename `monterey`) and also runs on the Oculus Go,
Quest 2, Quest Pro, Quest 3, Quest 3S and on your PC.

```
monterey:/ # cd /sdcard
monterey:/sdcard # cd /data/local/tmp
monterey:/data/local/tmp # pwd
/data/local/tmp
monterey:/data/local/tmp # cd /
monterey:/ # whoami
root
monterey:/ #
```

Monterey is a standalone compiled executable. Its parser, execution engine, job
control and line editor come from **GNU Bash 5.2.37** (with Readline),
cross-compiled for Android with the NDK. It does not wrap or launch
`/system/bin/sh` or `mksh`. Android's own utilities (`ls`, `getprop`, `logcat`,
`toybox`, …) run as normal external commands.

There are three ways to run it:

| | What | For |
|---|---|---|
| **Monterey app (APK)** | Terminal app that opens as a panel in VR, with a Quest-friendly keys row | Using a shell **inside the headset**, no PC needed |
| **ADB shell build** | The bare `monterey` executable in `/data/local/tmp/monterey` | `adb shell -t /data/local/tmp/monterey/monterey` from a PC, or from a root shell |
| **PC build** | The same shell compiled for macOS or Linux | Using Monterey on your computer |

## Supported headsets

| Headset | Codename | OS | Build |
|---|---|---|---|
| Oculus Go | `pacific` | Android 7.1 (API 25) | armeabi-v7a |
| Oculus Quest (2019) | `monterey` | Android 10 (API 29) | arm64-v8a |
| Meta Quest 2 | `hollywood` | Android 10–14 | arm64-v8a |
| Meta Quest Pro | `seacliff` | Android 10–14 | arm64-v8a |
| Meta Quest 3 | `eureka` | Android 12–14 | arm64-v8a |
| Meta Quest 3S | `panther` | Android 14 | arm64-v8a |

The APK contains both builds, and Android picks the right one automatically.
`montereyinfo` recognizes each headset by codename.

## Releases: stable and nightly

Download from [GitHub Releases](https://github.com/comportedboxMPG/monterey-shell/releases):

- **Stable** (`v*` tags): tested releases. The app is **Monterey**
  (`com.boxygt.monterey`).
- **Nightly** (the rolling `nightly` pre-release): rebuilt by GitHub Actions on
  every push to `main`. The app is **Monterey Nightly**
  (`com.boxygt.monterey.nightly`) and installs next to the stable app.

Each release contains:

| Asset | Contents |
|---|---|
| `monterey-terminal-<v>.apk` | In-headset app, all headsets |
| `monterey-<v>-android-arm64-v8a.zip` | Quest 1/2/Pro/3/3S shell + `install.sh` (ADB, from a PC) |
| `monterey-<v>-android-armeabi-v7a.zip` | Oculus Go shell + `install.sh` (ADB, from a PC) |
| `monterey-<v>-macos-arm64.tar.gz` | PC build for Apple Silicon Macs |
| `monterey-<v>-linux-x86_64.tar.gz` | PC build for Linux (built by CI) |
| `SHA256SUMS` | Checksums |

## Install

**App (in the headset):** enable developer mode on the headset, then from a PC:

```bash
adb install monterey-terminal-1.0.0.apk
```

Open **Monterey** from *Library → Unknown Sources*. Tap the panel to bring up
the keyboard, and allow storage access to use `/sdcard`. The keys row adds
ESC, TAB, CTRL, ALT, arrows, HOME/END, PGUP/PGDN, ^C, common symbols, and
A−/A+ to change the text size. Pinch to zoom also works. Typing `exit` or
pressing Ctrl+D closes the window.

**ADB shell build:** unzip the android ZIP for your headset (or use this repo)
and run:

```bash
./install.sh                                # picks arm64-v8a or armeabi-v7a for the connected headset
adb shell -t /data/local/tmp/monterey/monterey
```

**PC build:** extract the tarball and run `./monterey`. Optionally install it with
`sudo install -m 755 monterey /usr/local/bin/`.

## Features

- Interactive, `-c "command"` and script execution, with Bash-compatible scripting
  (functions, aliases, arrays, `[[ ]]`, loops, `case`, arithmetic, here-docs,
  process substitution).
- Pipes, redirection, background jobs, job control (`Ctrl+Z`, `fg`, `bg`, `jobs`),
  and accurate exit codes.
- Readline editing: arrow keys, `Ctrl+R` reverse search, tab completion, and
  persistent history in `~/.monterey_history`. If `HOME` is `/` or read-only,
  as in an ADB shell, history goes to `/data/local/tmp/.monterey_history`.
- `Ctrl+C`, `Ctrl+D`, `Ctrl+Z`, terminal resize, UTF-8 and ANSI colour.
- Prompt `monterey:<cwd> #` when the effective UID is 0 and `$` otherwise,
  from `geteuid()`. The full path is shown, never abbreviated to `~`.
- No banner, no background services, no network, no telemetry.
- `montereyinfo` builtin. It only reads system properties and never changes them.

```
monterey:/ $ montereyinfo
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

(Real output from a non-rooted Quest 1 over ADB. Inside the app the UID is the
app's own user, for example `10091 (u0_a91)`.)

### Root

Monterey never tries to obtain root. It runs with whatever privileges its parent
gives it: `#` under an authorized root session (`adb root` on a debuggable build,
or an `su` you already have), and `$` otherwise. It contains no exploits,
privilege escalation or security bypasses, and it does not modify the system.
The app always runs as its own unprivileged app user.

## Building (macOS Apple Silicon or Linux)

Requirements: Android NDK (r23+, tested r29), `make`, `patch` and `clang`/`gcc`.
For the APK you also need the Android SDK (platform 34) and JDK 17.

```bash
scripts/build.sh            # arm64-v8a, API 29  -> dist/arm64-v8a/monterey   (Quest)
scripts/build.sh go         # armeabi-v7a, API 25 -> dist/armeabi-v7a/monterey (Oculus Go)
scripts/build.sh host       # PC build -> build/host/monterey
scripts/build.sh all        # all three
scripts/build-apk.sh        # stable app  -> dist/monterey-terminal-1.0.0.apk
scripts/build-apk.sh nightly
scripts/package.sh          # release assets -> dist/release/
```

Or with CMake:

```bash
cmake -S . -B build/cmake -G Ninja && cmake --build build/cmake
cmake --build build/cmake --target monterey-release
ctest --test-dir build/cmake --output-on-failure
```

The NDK, SDK and JDK 17 are found automatically (`$ANDROID_NDK_HOME`,
`$ANDROID_HOME`, `~/Library/Android/sdk`, Homebrew). If any is missing, the
scripts explain how to install it.

The build applies `patches/0001-monterey.patch` to the pristine Bash in
`upstream/bash`, adds Monterey's files from `src/` and `include/`, configures
for Android (PIE, `-Os`, stack protector, `_FORTIFY_SOURCE`, full RELRO) and
strips the binary. [`scripts/verify.sh`](scripts/verify.sh) then checks the
ELF class and machine, PIE, the `linker`/`linker64` interpreter, that only
`libc.so`/`libdl.so` are needed, and the API level.

### Android-specific fixes

- Readline gets a compiled-in ANSI/xterm termcap entry, because Android has no
  termcap/terminfo database.
- Here-documents use `/data/local/tmp`, or `$TMPDIR` in the app, because there
  is no `/tmp`.
- `test -w`/`-x` use `access()`/`stat()`, because bionic's
  `faccessat(AT_EACCESS)` returns `EINVAL`.
- Android's default `PATH` is used when none is set, and `LANG` defaults to
  `C.UTF-8`.
- On the Oculus Go (API 25), small shims stand in for `mblen()` and
  `getgrent()`, which bionic only added in API 26.

### The app

`android/` is a Gradle project with one activity. Terminal emulation and the pty
come from Termux's `terminal-view`/`terminal-emulator` libraries (Apache-2.0).
Monterey is packaged as `lib/<abi>/libmonterey.so` and executed from the app's
native-library directory, which is allowed under Android 10+ W^X rules. `$HOME`
is the app's private files directory, and `/sdcard` works once storage access
is allowed.

### Signing

Local builds are signed with your machine's debug key. For CI releases that can
update in place, add these repository secrets: `MONTEREY_KEYSTORE_B64` (base64
of a `.jks`), `MONTEREY_KEYSTORE_PASSWORD`, `MONTEREY_KEY_ALIAS` and
`MONTEREY_KEY_PASSWORD`. Without them, CI signs with a throwaway key, and
switching between builds signed with different keys requires uninstalling first.

## Tests

```bash
scripts/test.sh          # binaries, PC build, and any ADB device or emulator attached
```

- **Binary verification** for both Android ABIs.
- **Functional suite** ([`tests/functional.sh`](tests/functional.sh), 65 checks
  on Android). It covers the prompt and root/non-root marker, cwd tracking,
  exit codes, scripts, variables, aliases, functions, substitution, pipes,
  redirection, here-docs, globbing, loops, jobs, signals, UTF-8, history,
  Android tools (`toybox`, `ls`, `getprop`, `ps`, `top`, `df`, `du`, `grep`,
  `find`, `logcat`, …) and `montereyinfo`.
- **Interactive pty suite** ([`tests/interactive.exp`](tests/interactive.exp),
  22 checks). It covers prompt with no banner, `cd`, history, `Ctrl+R`, tab
  completion, `Ctrl+C`/`Ctrl+Z`/`Ctrl+D`, background jobs, resize, UTF-8,
  and persistent history.

On a device, the suites run for each ABI the device supports, as the ADB user
and as root or uid 2000 where authorized. They touch only `/data/local/tmp`.

### Test status for 1.0.0

| Environment | Result |
|---|---|
| **Oculus Quest 1** (physical, Android 10, not rooted): arm64 shell over ADB, uid 2000 | functional 65/65, interactive 22/22 |
| **Oculus Quest 1** running the **Oculus Go build** (armeabi-v7a, 32-bit mode) | functional 65/65, interactive 22/22 |
| **Oculus Quest 1**: Monterey app in VR | runs as a panel; prompt, `cd`, `montereyinfo` and keyboard checked |
| Android 14 arm64 emulator: shell as root and as uid 2000 | 65/65 + 22/22 each |
| Android 14 arm64 emulator: app (stable + nightly side by side) | storage prompt, `/sdcard`, keys row (↑, CTRL+L), history, `exit` checked |
| macOS arm64 PC build | functional 49/49 |
| Oculus Go, Quest 2, Quest Pro, Quest 3, Quest 3S hardware | **not tested**: no such device was available |

The Oculus Go build targets API 25 and was exercised on Quest 1 hardware in
32-bit mode, but not on a real Go. On macOS the interactive suite is skipped
for the PC build: under `expect`, macOS ptys drop keystrokes typed at a fresh
Readline prompt, and stock GNU Bash behaves the same way.

## Project layout

```
Monterey/
├── CMakeLists.txt          CMake front-end
├── LICENSE                 MIT (Monterey's own code)
├── THIRD_PARTY_NOTICES.md  GNU Bash (GPLv3), Termux terminal libs (Apache-2.0)
├── upstream/bash/          pristine GNU Bash 5.2.37
├── patches/                Monterey's modifications to Bash
├── src/, include/          monterey.c, montereyinfo builtin, monterey.h
├── config/montereyrc       default interactive startup file
├── android/                the Monterey app (Gradle)
├── scripts/                build, build-apk, verify, test, package, install, make-patch
├── tests/                  functional.sh, interactive.exp
├── .github/workflows/      release channel (nightly + stable)
└── dist/<abi>/monterey     prebuilt shells (arm64-v8a, armeabi-v7a)
```

## License

Monterey's own code, including the app, is MIT-licensed, © 2026 BoxyGT (aka
comportedboxMPG). See [`LICENSE`](LICENSE).

The `monterey` executables, the APK and the release archives contain a modified
GNU Bash, so as distributed they are under the **GNU GPL v3 or later**. See
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
