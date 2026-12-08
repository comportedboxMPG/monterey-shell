# Monterey functional test suite. Run with the shell under test:
#   monterey tests/functional.sh
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
pass=0 fail=0
T="${TMPDIR:-/data/local/tmp}"; [ -d "$T" ] && [ -w "$T" ] || T=/tmp
T="${T%/}"; W="$T/monterey-test.$$"; mkdir -p "$W" || exit 99
trap 'rm -rf "$W"' EXIT

check() { # check NAME EXPECTED ACTUAL
  if [ "$2" == "$3" ]; then pass=$((pass+1)); printf 'PASS  %s\n' "$1"
  else fail=$((fail+1)); printf 'FAIL  %s\n      expected: [%s]\n      actual:   [%s]\n' "$1" "$2" "$3"; fi
}
ME="$BASH"   # path of the running Monterey binary

# --- identity --------------------------------------------------------------
check "shell is monterey"     monterey "${ME##*/}"
check "--version"             "Monterey 1.0.0" "$("$ME" --version | head -1 | cut -d' ' -f1-2)"
check "default PS1"           'monterey:\P \$ ' "$("$ME" --norc -i -c 'printf %s "$PS1"' 2>/dev/null)"
want='$'; [ "$(id -u)" = 0 ] && want='#'
check "prompt uid marker"     "monterey:/ $want " "$(cd / && "$ME" --norc -i -c 'printf %s "${PS1@P}"' 2>/dev/null)"
check "prompt tracks cwd"     "monterey:$W $want " "$(cd "$W" && "$ME" --norc -i -c 'printf %s "${PS1@P}"' 2>/dev/null)"
check "prompt no ~ abbrev"    "monterey:$W $want " "$(cd "$W" && HOME="$W" "$ME" --norc -i -c 'printf %s "${PS1@P}"' 2>/dev/null)"
check "euid matches id -u"    "$(id -u)" "$EUID"
check "montereyinfo builtin"  "builtin" "$(type -t montereyinfo)"
check "montereyinfo uid"      "1" "$(montereyinfo | grep -c "Effective UID:    $(id -u) ")"

# --- execution & exit codes ------------------------------------------------
"$ME" -c 'exit 7';           check "-c exit code" 7 $?
false;                       check "false status" 1 $?
nonexistent_cmd_xyz 2>/dev/null; check "command not found = 127" 127 $?
printf 'echo script-ok\nexit 3\n' > "$W/s.sh"
check "script execution"      script-ok "$("$ME" "$W/s.sh")"
"$ME" "$W/s.sh" >/dev/null;  check "script exit code" 3 $?
check "positional args"       "a b 2" "$("$ME" -c 'echo "$1 $2 $#"' x a b)"

# --- variables, aliases, functions, substitution ---------------------------
export MONTEREY_T=hello
check "env export"            hello "$("$ME" -c 'echo $MONTEREY_T')"
check "alias"                 aliased "$("$ME" -c $'shopt -s expand_aliases\nalias zz="echo aliased"\nzz')"
f() { echo "fn:$1"; return 4; }
check "function"              fn:x "$(f x)"
f x >/dev/null;              check "function return" 4 $?
check "command substitution"  "[$(echo nested $(echo deep))]" "[nested deep]"
check "arithmetic"            42 "$(( (5 + 2) * 6 ))"
arr=(one two three)
check "arrays"                "3 two" "${#arr[@]} ${arr[1]}"
declare -A map=([k]=v)
check "assoc arrays"          v "${map[k]}"
x=file.tar.gz
check "param expansion"       "file.tar FILE.TAR.GZ gz" "${x%.gz} ${x^^} ${x##*.}"

# --- pipes & redirection ---------------------------------------------------
check "pipe"                  3 "$(printf 'a\nb\nc\n' | wc -l | tr -d ' ')"
set -o pipefail; false | true; check "pipefail" 1 $?; set +o pipefail
echo out > "$W/o"; echo more >> "$W/o"
check "> and >>"              "out more" "$(cat "$W/o" | tr '\n' ' ' | sed 's/ $//')"
check "< input"               out "$(head -1 < "$W/o")"
check "2> stderr"             err "$( { echo err >&2; } 2>&1 >/dev/null )"
cat > "$W/h" <<'EOT'
heredoc line
EOT
check "here-document"         "heredoc line" "$(cat "$W/h")"
big=$(for i in $(seq 1 5000); do echo "line $i"; done)
check "large here-doc (temp file)" 5000 "$(cat <<EOT | wc -l | tr -d ' '
$big
EOT
)"
check "here-string"           HS "$(tr a-z A-Z <<< hs)"
check "process substitution"  "x" "$(cat <(echo x))"

# --- control flow, globbing -------------------------------------------------
s=0; for i in 1 2 3; do s=$((s+i)); done; check "for loop" 6 $s
n=0; while [ $n -lt 5 ]; do n=$((n+1)); done; check "while loop" 5 $n
if [[ abc == a* ]]; then r=yes; else r=no; fi; check "[[ pattern ]]" yes $r
case foo in f*) r=matched;; *) r=no;; esac; check "case" matched $r
touch "$W/g1.txt" "$W/g2.txt" "$W/g.log"
check "glob"                  "g1.txt g2.txt" "$(cd "$W" && echo g?.txt)"
check "brace expansion"       "a1 a2 a3" "$(echo a{1..3})"

# --- background jobs, job control, signals ----------------------------------
sleep 0.2 & bp=$!; wait $bp; check "background + wait" 0 $?
check "job control (set -m)"  "Running" "$("$ME" -c 'set -m; sleep 2 & jobs | grep -o Running; kill %1')"
check "trap INT"              trapped "$("$ME" -c 'trap "echo trapped; exit 0" INT; kill -INT $$; sleep 1')"
check "killed by SIGTERM = 143" 143 "$(exec 2>/dev/null; "$ME" -c 'kill -TERM $$'; echo $?)"
check "subshell isolation"    outer "$(v=outer; (v=inner); echo $v)"

# --- UTF-8 -----------------------------------------------------------------
u='héllo→世界'
check "UTF-8 length"          8 "$(LC_ALL=C.UTF-8 "$ME" -c 'u="héllo→世界"; echo ${#u}')"
check "UTF-8 passthrough"     "$u" "$(echo "$u")"
check "ANSI escapes"          $'\e[1mB\e[0m' "$(printf '\e[1mB\e[0m')"

# --- history (non-interactive API) ------------------------------------------
check "history file default"  ".monterey_history" "$("$ME" --norc -i -c 'basename "$HISTFILE"' 2>/dev/null)"
check "history builtin"       "1" "$("$ME" --norc -c 'set -o history; history -s "echo hi"; history | grep -c "echo hi"')"

# --- Android utilities (only on Android) ------------------------------------
if [ -x /system/bin/toybox ]; then
  check "toybox"              0 "$(toybox true; echo $?)"
  check "ls /system"          0 "$(ls /system >/dev/null; echo $?)"
  check "getprop sdk"         1 "$( [ -n "$(getprop ro.build.version.sdk)" ] && echo 1)"
  check "id"                  "$(id -u)" "$(id | sed 's/uid=\([0-9]*\).*/\1/')"
  check "whoami"              0 "$(whoami >/dev/null; echo $?)"
  case "$(uname -m)" in aarch64|armv7l|armv8l) m=arm ;; *) m="$(uname -m)" ;; esac
  check "uname -m is ARM"     arm "$m"
  check "ps"                  0 "$(ps -A >/dev/null; echo $?)"
  check "top -n 1"            0 "$(top -b -n 1 >/dev/null 2>&1; echo $?)"
  check "df"                  0 "$(df >/dev/null 2>&1; echo $?)"
  check "du"                  0 "$(du -s "$W" >/dev/null; echo $?)"
  check "grep"                found "$(echo found | grep fo)"
  check "find"                "$W/g.log" "$(find "$W" -name 'g.log')"
  check "cat /proc/version"   0 "$(cat /proc/version >/dev/null; echo $?)"
  check "logcat -d"           0 "$(logcat -d -t 1 >/dev/null 2>&1; echo $?)"
  check "default PATH (env -i)" "/system/bin/getprop" "$(env -i "$ME" -c 'type -P getprop')"
  check "montereyinfo sdk"    "$(getprop ro.build.version.sdk)" "$(montereyinfo | sed -n 's/^SDK version: *//p')"
fi

echo "----"
echo "functional: $pass passed, $fail failed"
[ $fail -eq 0 ]
