#!/bin/sh
# What this shows: a check of the help text of a CLI: the exit codes, the width, and each flag.
# APIs: the program of `ztcl build`, or main.tcl through ztcl.
# Platforms: each with a POSIX shell (Git Bash on Windows).
# SPDX-License-Identifier: MIT
#
# Usage: tools/help.sh [PROGRAM]
#
# PROGRAM is build/dark-alley by default. The check:
# - --help and -h exit 0 and print the usage, each line under 80 columns.
# - --version prints "dark-alley VERSION" with the version of ztcl.project.
# - Each flag that the usage names is a flag of the parser: with a bad
#   value or none, it gives no "unknown flag" message.
# - A flag that is not in the usage exits 2 with "unknown flag".
set -eu
cd "$(dirname "$0")/.."
prog=${1:-build/dark-alley}
if [ ! -x "$prog" ]; then
    echo "help.sh: no program $prog; run ztcl build first" >&2
    exit 1
fi
fail=0
bad() { echo "FAIL  $*"; fail=1; }

usage=$("$prog" --help) || bad "--help exits $?"
"$prog" -h >/dev/null || bad "-h exits $?"
case "$usage" in "usage: dark-alley"*) ;; *) bad "--help does not start with the usage" ;; esac
echo "$usage" | awk 'length($0) >= 80 { print "FAIL  a line of 80 columns or more: " $0; bad = 1 } END { exit bad }' || fail=1

version=$(awk '$1 == "version" { print $2 }' ztcl.project)
[ "$("$prog" --version)" = "dark-alley $version" ] || bad "--version is not dark-alley $version"

for flag in $(echo "$usage" | grep -o -- '--[a-z][a-z-]*' | sort -u); do
    case "$flag" in --help|--version) continue ;; esac
    out=$("$prog" "$flag" 2>&1 </dev/null || true)
    case "$out" in *"unknown flag"*) bad "the usage names $flag, and the parser does not know it" ;; esac
done

set +e
"$prog" --no-such-flag >/dev/null 2>&1
code=$?
set -e
[ "$code" -eq 2 ] || bad "an unknown flag exits $code. The rule is 2."

if [ "$fail" -ne 0 ]; then exit 1; fi
echo "help.sh: the help of $prog is good"
