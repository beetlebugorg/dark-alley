#!/bin/sh
# What this shows: the test run of CI: the sandbox run, the run with
#   capabilities, and the Tk UI tests.
# APIs: ztcl test, ztcl --allow, ztk --headless.
# Platforms: each with a POSIX shell (Git Bash on Windows).
# SPDX-License-Identifier: MIT
#
# Usage: tools/test.sh [--no-tk]
#
# 1. `ztcl test` runs each .test file with no capability. A test that
#    needs one skips there.
# 2. tests/run.tcl runs each .test file again with file, channels, clock,
#    and event, so the skipped tests run too.
# 3. tests/tk/run.tcl runs the flows of the GUI headless, when ztk is on
#    the PATH.
set -eu
cd "$(dirname "$0")/.."

echo "== ztcl test (no capability)"
st=0
out=$(ztcl test 2>&1) || st=$?
echo "$out" | tail -n 1
if [ $st -ne 0 ] || echo "$out" | grep -q "Failed	[1-9]"; then
    echo "$out" | grep -v "Failed	0$"
    echo "ztcl test: exit $st"
    exit 1
fi

echo "== tests with capabilities"
fail=0
log=$(mktemp)
for f in tests/core/*.test tests/model/*.test tests/cli/*.test; do
    [ -e "$f" ] || continue
    if ! ztcl --allow file,channels,clock,event --tclsh tests/run.tcl "$f" >"$log" 2>&1; then
        cat "$log"
        fail=1
    fi
done
rm -f "$log"
[ "$fail" -eq 0 ] || exit 1
echo "all pass"

if [ "${1:-}" != "--no-tk" ] && command -v ztk >/dev/null 2>&1; then
    echo "== Tk UI tests"
    tkfail=0
    for args in "--source fake:linux" "--source fake:windows --actions" "--source fake:macos --actions --theme dark"; do
        echo "-- $args"
        # shellcheck disable=SC2086
        out=$(ztk --headless --exit-after-frames 2000 main.tcl $args --freeze 8 --test tests/tk/run.tcl 2>&1) || tkfail=1
        echo "$out" | grep -v "^ok " || true
        echo "$out" | grep -q "^FAIL" && tkfail=1
        # A script error stops the run with no FAIL line, so a run with
        # no count line fails too.
        echo "$out" | grep -q "^tk: [0-9]* passed, 0 failed" || tkfail=1
    done
    [ "$tkfail" -eq 0 ] || exit 1
fi
