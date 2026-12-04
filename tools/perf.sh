#!/bin/sh
# What this shows: the performance check of Linux: 2,000 sleepers, then a measure of the sampler and of the frames of the GUI.
# APIs: sleep, kill, ztcl --allow, tests/perf/perf.tcl, ztk --headless, ZTK_FRAME_STATS.
# Platforms: Linux.
# SPDX-License-Identifier: MIT
#
# Usage: tools/perf.sh [--sample] [--procs N] [--seconds S] [--max-cpu PCT]
#
# Starts N sleepers (default 2,000), samples the procfs source each second
# for S seconds (default 60), and prints the time of a sample, the CPU and
# the memory of the sampler, and the size of the ring. When ztk is on the
# PATH, it then runs the GUI headless on the processes view for 600
# frames, with the frame stats of ztk, and prints the frame times. The
# clock of the headless backend runs faster than the wall clock, so the
# table updates more than once each second of real time. --sample runs
# for 10 s and prints the time of a sample only. The exit code is 3 when
# the own CPU is over --max-cpu (default 2, the check of CI; the release
# check is 1) or the frame p99 is over 16.7 ms. CI gives a warning for 3,
# and fails for another error.
set -eu
cd "$(dirname "$0")/.."
procs=2000
seconds=60
max_cpu=2
only_sample=0
while [ $# -gt 0 ]; do
    case "$1" in
        --sample) only_sample=1; seconds=10 ;;
        --procs) procs=$2; shift ;;
        --seconds) seconds=$2; shift ;;
        --max-cpu) max_cpu=$2; shift ;;
        *) echo "perf.sh: unknown flag $1" >&2; exit 2 ;;
    esac
    shift
done

pids=""
cleanup() { [ -z "$pids" ] || kill $pids 2>/dev/null || true; }
trap cleanup EXIT INT TERM
i=0
while [ "$i" -lt "$procs" ]; do
    sleep 600 &
    pids="$pids $!"
    i=$((i + 1))
done

out=$(ztcl --allow file,channels,clock,event --tclsh tests/perf/perf.tcl "$seconds" 1000)
if [ "$only_sample" -eq 1 ]; then
    echo "$out" | grep -E "^(processes|sample_ms)"
    exit 0
fi
echo "$out"
over=0
cpu=$(echo "$out" | awk '$1 == "own_cpu_pct" { print $2 }')
if awk -v c="$cpu" -v m="$max_cpu" 'BEGIN { exit !(c > m) }'; then
    echo "perf.sh: the own CPU $cpu% is over $max_cpu%"
    over=1
fi

# The frames of the GUI: 1280 x 800, the table of the processes. ztk
# prints the line "frame: p50 N us, p99 N us, max N us" at the exit.
if command -v ztk >/dev/null 2>&1; then
    stats=$(ZTK_FRAME_STATS=1 ztk --headless --scale 1 --exit-after-frames 600 main.tcl --view procs 2>&1)
    line=$(echo "$stats" | grep "^frame: ") || { echo "$stats"; echo "perf.sh: no frame stats from ztk"; exit 1; }
    echo "$line" | awk '{ gsub(/,/, ""); printf "frame_ms p50 %.1f p99 %.1f max %.1f\n", $3 / 1000, $6 / 1000, $9 / 1000 }'
    p99=$(echo "$line" | awk '{ gsub(/,/, ""); print $6 }')
    if [ "$p99" -gt 16700 ]; then
        echo "perf.sh: the frame p99 $p99 us is over 16,700 us"
        over=1
    fi
fi
[ "$over" -eq 0 ] || exit 3
