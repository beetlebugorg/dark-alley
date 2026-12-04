# 3. The CLI

The CLI runs the same sources, rates, and view model of the processes as the GUI, with no Tk. `main.tcl` starts it when Tk is absent, so `ztcl` runs it. In this step you print samples, write a trace, replay it, and list the fields of a source.

The CLI uses four capabilities: `file` and `channels` for `/proc` and the trace, `clock` for the time of a sample, and `event` for the interval.

## One sample

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --rows 3
```

```text
dark-alley  lantern  linux 6.12.4-fake  up 4d 02:00  load 1.49 1.65 1.70
CPU    12.1%  user 8.7%  system 2.7%  iowait 0.2%  12 cores
Mem   5.73 GiB used of 32.00 GiB  avail 26.27 GiB  cache 11.82 GiB  swap 573 MiB of 8.00 GiB
Disk  read 1.5 MiB/s  write 874 KiB/s
Net   in 1.8 MiB/s  out 121 KiB/s
GPU   card0 15% busy  1.40 GiB of 7.98 GiB  50 °C  34.9 W
Temp  CPU package 66 °C  Core 0 64 °C  NVMe composite 39 °C

    PID USER       S   CPU%       MEM  THR      TIME+  NAME
    898 kit        R   74.8   301 MiB    1    1:31.48  build-worker
    553 kit        S   10.9   421 MiB    6    1:20.95  browser
    428 kit        S    6.9   261 MiB   14    0:57.60  compositor
160 of 160 processes
```

On Linux, drop `--source fake:linux` to read your own machine. A line that the source cannot read shows a dash and the reason.

## A filter

The filter of the processes view is the same query language:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --filter "browser cpu>2"
```

The table ends with `3 of 160 processes`. [The CLI reference](../reference/cli/dark-alley.md#the-filter) lists each term.

## Record and replay

`--record FILE` writes each record to a trace, and `--source replay:FILE` reads it back:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --count 3 --record trace.jsonl
ztcl --allow file,channels,clock,event --tclsh main.tcl --source replay:trace.jsonl --count 3
```

Both commands print the same three samples. The trace has four lines: one record for each sample, and the first record before the first rates. A trace of a real machine has the names of your processes, so keep it out of git.

## The fields of a source

`fields` lists what a source reads, and the reason of each missing field. Run it on the made-up Windows machine:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl fields --source fake:windows
```

The output ends with:

```text
Missing, and why:
  sensors          Windows has no public API for sensors with no driver
  cpu.load         Windows has no load average
  power.energy     no energy counter with no driver
  power.battery    no battery
```

On Linux, run `fields --source procfs` to see what your machine gives, and what a right such as the udev rule of [Linux](../platforms/linux.md#rapl-energy) adds.

Next: [4. A view model and an OS tab](04-os-tab.md).
