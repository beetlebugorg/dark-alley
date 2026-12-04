# Performance

A system monitor runs all day, so its own cost is part of its numbers. This page gives the budget of section 5 of [the spec](../dev/spec.md), the numbers measured so far, and how to measure them.

## The budget

| Item | Budget | How tested |
|---|---|---|
| Own CPU | Under 1% of one core, the median over 60 s, at an interval of 1 s, with 2,000 processes. | `tools/perf.sh` starts 2,000 `sleep` processes, runs the app headless for 60 s, and reads the CPU time of its own row. CI on Linux checks under 2%, because a runner of CI is noisy, and gives a warning when the CPU is over: a result over the budget does not fail CI. The 1% check runs by hand at each release. |
| Own memory | GUI under 150 MiB RSS. CLI under 40 MiB. | The same run reads its own RSS. |
| Ring | A cap of 16 MiB. | A test fills the ring with 2,000 processes for 600 samples. |
| Frame | p99 under 16.7 ms on a ReleaseFast build, at 1280 x 800, while the table of 2,000 rows updates each second. | `tools/perf.sh` runs the GUI headless on the processes view for 600 frames with `ZTK_FRAME_STATS=1`, and reads the frame line of ztk. The clock of the headless backend runs faster than the wall clock, so the table updates more often than in a window. |
| A sample | Under 20 ms for 2,000 processes with `procfs`. Under 6 ms with G1. | `tools/perf.sh --sample` |

## Measured

The sample of the `procfs` source, on a Linux VM with 4 vCPUs (an Intel Xeon at 2.10 GHz), with ztcl 1.0.0-beta.8:

| Item | About 80 processes | About 2,080 processes | Budget |
|---|---|---|---|
| Median time of one sample | 1 to 2 ms | 38 to 41 ms | 20 ms |
| Own CPU of the GUI, at an interval of 1 s | | 6 to 7% | 1% |
| RSS of the GUI | | 130 to 176 MiB | 150 MiB |
| Frame time of the GUI, headless, with ztk 1.0.0-beta.8 | | p50 1.4 ms, p99 3.4 to 3.7 ms | p99 16.7 ms |

On a desktop with an Intel i7-6700K (4 cores, 8 threads) and 47 GiB of memory, with ztcl 1.0.0-beta.8 and 2,452 processes, `tools/perf.sh` measured:

| Item | `tools/perf.sh` | `tools/perf.sh --sample` | Budget |
|---|---|---|---|
| Median time of one sample | 78.2 ms (p90 119.8 ms, max 250.3 ms) | 63.2 ms (p90 111.5 ms) | 20 ms |
| Own CPU, at an interval of 1 s | 10.3% | | 1% |
| RSS | 383 MiB | | 150 MiB |

The frames meet the budget. The sample, the CPU, and the memory do not meet it yet on either machine. `tools/perf.sh` measures the numbers. Most of the memory is the values of ztcl: a value costs about 105 bytes, and the `procfs` source alone holds 100 to 120 MiB at 2,000 processes. The ring adds about 50 MiB, more than the cap of 16 MiB, because the cap counts the bytes of the text and a value costs more.

## The floor of a sample

The budget of a `procfs` sample was 10 ms, and it is now 20 ms. A profile of the steady state on the VM, with 2,080 processes and the best of five runs, gives the parts of the table of the processes:

| Part | Time |
|---|---|
| `glob` of `/proc` | 1.2 ms |
| `seek 0` and `gets` of each `stat` | 5.9 ms |
| `catch` around the read | 1.7 ms |
| The parse of the `stat` lines | 3.5 to 4.4 ms |
| The rest of the loop: the marks, the details, the rows | about 3 ms |

That is 15 to 16 ms before the other files of a sample, so 10 ms is out of reach in ztcl 1.0.0-beta.8. A sample in CI on Linux has a median of 24.9 ms. G1 reads the processes in native code, so it keeps the budget of 6 ms.

The `procfs` source keeps the cost down in three ways:

- It keeps one channel open for each process, and reads `/proc/PID/stat` again with `seek 0` and `gets`. Section 5 of the spec measured this at 5.2 µs for each process, against 11.4 µs for an `open`, a `read`, and a `close` each time.
- It reads `status` and `cgroup` of a process once, at the first sample that has the process. It reads `status`, `cgroup`, and `cmdline` at each sample only for the rows on the screen (`-detail`).
- The scan of DRM fdinfo runs at most once in 2 s, and only when a view needs it (`-gpu 1`).

The GUI runs the sampler in a thread of its own, so the UI thread does not wait on a sample. The table of the processes updates only the rows on the screen.

## How to measure a sample by hand

Save this as `sample-time.tcl` in the root of the repository. It reads 21 samples of the `procfs` source and prints the median:

```tcl
foreach f {core/units.tcl core/record.tcl core/source/procfs.tcl} { source $f }

set h [da::source::procfs::open {}]
da::source::procfs::sample $h
set ts {}
for {set i 0} {$i < 21} {incr i} {
    set t0 [clock microseconds]
    set r [da::source::procfs::sample $h]
    lappend ts [expr {[clock microseconds] - $t0}]
}
da::source::procfs::close $h
puts "processes [llength [dict get $r procs rows]], median [lindex [lsort -integer $ts] 10] us"
```

```sh
ztcl --allow file,channels,clock --tclsh sample-time.tcl
```

To measure with 2,000 processes, start 2,000 `sleep` processes first, and end them after the run:

```sh
for i in $(seq 2000); do sleep 300 & done
ztcl --allow file,channels,clock --tclsh sample-time.tcl
kill $(jobs -p)
```

`tools/perf.sh --sample` is the same measure in CI.
