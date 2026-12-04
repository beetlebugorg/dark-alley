# dark-alley

Print samples of the machine as text or JSON, as `top -b` does. This is the default command of the program: a run with no command name. The other commands are [`fields`](fields.md) and [`signal`](signal.md).

```text
usage: dark-alley [--source S] [--interval MS] [--once | --count N]
                  [--json] [--sort cpu|mem|pid|name] [--rows N]
                  [--filter QUERY] [--record FILE] [--actions]
       dark-alley fields [--source S] [--json]
       dark-alley signal PID [TERM|KILL|INT|HUP] [--source S] --actions
       dark-alley --help | -h | --version
```

The program is `build/dark-alley` after `ztcl build`. From a clone, `ztcl --allow file,channels,clock,event --tclsh main.tcl` runs the same CLI, and the examples of this page use that form.

## Flags

| Flag | Default | What it does |
|---|---|---|
| `--source S` | `auto` | Where the numbers come from: `auto`, `procfs`, `sysinfo`, `fake`, `fake:linux`, `fake:macos`, `fake:windows`, or `replay:FILE`. [Sources](../../guides/sources.md) gives each one. |
| `--interval MS` | 1000 | The time between two samples, from 250 to 60,000 ms. The sources `fake` and `replay` have their own time, so the CLI does not wait between their samples. |
| `--once` | on | Prints one sample and exits. |
| `--count N` | | Prints N samples, one each interval. `--once` and `--count` together are an error. |
| `--json` | | Prints one line of JSON for each sample, with the record and the rates. |
| `--sort KEY` | `cpu` | The order of the processes: `cpu`, `mem`, `pid`, or `name`. |
| `--rows N` | 15 | The count of processes to print. |
| `--filter QUERY` | | Prints only the processes that match the query. |
| `--record FILE` | | Also writes each record to a trace file, one JSON line for each record. |
| `--actions` | | Allows the command `signal`. |
| `--help`, `-h` | | Prints the usage and exits with 0. |
| `--version` | | Prints `dark-alley 0.1.0` and exits with 0. |

A rate needs two records, so a run of N samples reads N + 1 records. The first record gives the counters before the first rates.

## The table

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --rows 5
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
    567 kit        S    5.1   181 MiB    1    1:00.72  browser-tab
    876 kit        S    2.8    91 MiB    2    1:20.57  indexer
160 of 160 processes
```

The first line has the host, the OS, the kernel, the uptime, and the load average. The next lines give the CPU, the memory, the disks, the network, the GPUs, and up to three temperatures. Disk and Net are the sums of all disks and of all interfaces but the loopback. `CPU%` of a process is a percent of one core, as `top` shows it, so a process with four busy threads can show 400.0. `TIME+` is the CPU time of the process.

A line that the source cannot read shows a dash and the reason:

```text
GPU   -  no AMD or Intel card in /sys/class/drm
Temp  -  no hwmon chip or thermal zone in /sys/class
```

## The filter

A query is a list of terms separated by white space, and each term must match:

| Term | Matches |
|---|---|
| `word` | A part of the name, the command line, or the user, in any case. |
| `key:value` | A field: `user:me`, `user:root`, `state:R`, `unit:NAME`, `cgroup:PART`, `container:ID`, `name:PART`, `pid:N`. |
| `key>number` | A comparison with `>`, `>=`, `<`, `<=`, `=`, or `!=`: `cpu>5`, `mem>100M`, `threads>=8`, `nice<0`, `pid=1`, `gpu>10`. A size can end with K, M, G, or T, in powers of 1024. |
| `gpu` | The process uses a GPU. |
| `-term` | The term does not match. |

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --filter "browser cpu>2"
```

The table of this run ends with:

```text
    PID USER       S   CPU%       MEM  THR      TIME+  NAME
    553 kit        S   10.9   421 MiB    6    1:20.95  browser
    567 kit        S    5.1   181 MiB    1    1:00.72  browser-tab
    561 kit        S    2.3   210 MiB    3    0:56.45  browser
3 of 160 processes
```

A bad query stops the run: `--filter "foo>3"` prints `dark-alley: "foo" has no comparison: use foo:TEXT` and exits with 2.

## JSON

`--json` prints one line for each sample: an object with the keys `record` and `rates`. The record has the fields of [the record](../record.md), and the rates have the keys `dt_ms`, `cpu`, `procs`, `new`, `gone`, `disks`, `net`, `energy`, `gpus`, `cgroups`, and `units`.

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --json > sample.json
```

The line of `fake:linux` has 84,735 bytes, and it starts with:

```text
{"record":{"t":2000,"os":"linux","host":{"name":"lantern","kernel":"6.12.4-fake","cores":12,
```

## Record and replay

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --count 3 --record trace.jsonl
ztcl --allow file,channels,clock,event --tclsh main.tcl --source replay:trace.jsonl --count 3
```

The first run writes four records to `trace.jsonl`, and the second run prints the same three samples. A replay past the end of the trace prints the samples that it has, then `dark-alley: the source is lost: the trace ended after 4 records`, and exits with 1.

## Exit status

| Status | When |
|---|---|
| 0 | A good run, `--help`, `-h`, and `--version`. |
| 1 | An error of a run: a source that cannot open, a lost source, a bad filter, or an unknown source. |
| 2 | A bad flag or a bad value of a flag. An unknown flag prints `dark-alley: unknown flag X`. Another bad value also prints `Try dark-alley --help.` |

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --interval 100
```

```text
dark-alley: bad --interval "100": use 250 to 60,000 ms
Try dark-alley --help.
```
