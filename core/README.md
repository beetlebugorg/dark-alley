# core

The records, the sources, the rates, the ring, and the filter. This folder has no UI. The CLI and the view models use it, so one rule has one implementation.

## Files

| File | Ticket | What it holds |
|---|---|---|
| `record.tcl` | 3 | The record format, its checks, and its JSON form. |
| `units.tcl` | 3 | The fixed units of the record and their text: ns, bytes, mC, mW, uJ, MHz. |
| `rates.tcl` | 4 | Rates from two records of raw counters, with no clock. |
| `ring.tcl` | 5 | The ring of samples for pause and the timeline, under a cap of 16 MiB. |
| `trace.tcl` | 7 | Trace files: one record on each line, in JSON. |
| `filter.tcl` | 13 | The query language of the filter: words, `key:value`, and comparisons. |
| `proctree.tcl` | 13 | The process tree from the parent PIDs, with sort and a filter. |
| `sampler.tcl` | 14 | The sampler: a thread with a memory limit of 32 MiB that sends records with `thread::send -async`, or a loop with no thread. |
| `actions.tcl` | 15 | Actions on a process behind `--actions`, and the text of the confirm. |

## Folders

| Folder | What it holds |
|---|---|
| `source/` | The sources. Each is a namespace with `open`, `fields`, `sample`, and `close`, and each gives the same record. |
| `procfs/` | The parsers of `/proc` and `/sys`: pure procs on text, with no file access. |

The files of `source/`:

| File | Ticket | What it holds |
|---|---|---|
| `fake.tcl` | 6 | A made-up Linux, macOS, or Windows machine from a seed. |
| `replay.tcl` | 7 | A source that replays a trace file. |
| `procfs.tcl` | 9 to 12 | The records of `/proc` and `/sys` on Linux, with channels that stay open between samples. |
| `sysinfo.tcl` | 48 | The records of the module `ztcl::sysinfo`. It is a stub until ztcl#1413 (G1) ships: `open` gives an error that names the gap. |

The files of `procfs/`:

| File | Ticket | What it parses |
|---|---|---|
| `stat.tcl` | 8 | `/proc/stat`, `/proc/PID/stat`, `status`, `cmdline`, `/proc/uptime`, `/proc/loadavg`, `/etc/passwd`, and the CPU lists of `/sys`. |
| `meminfo.tcl` | 8 | `/proc/meminfo`. |
| `diskstats.tcl` | 8 | `/proc/diskstats` and `/proc/self/mountinfo`. |
| `netdev.tcl` | 8 | `/proc/net/dev`. |
| `psi.tcl` | 8 | `/proc/pressure/cpu`, `memory`, and `io`. |
| `hwmon.tcl` | 10 | `/sys/class/hwmon`, `thermal`, `power_supply`, and `powercap`. |
| `drm.tcl` | 10 | A card of `/sys/class/drm`. |
| `cgroup.tcl` | 11 | The cgroup v2 tree, with containers and systemd units. |
| `fdinfo.tcl` | 12 | The DRM keys of `/proc/PID/fdinfo/FD`. |

## Rules

- No file of this folder calls a Tk command or uses random.
- Only `sampler.tcl` reads the clock. It gives the time `t` of each record.
- Only `source/procfs.tcl` and `trace.tcl` open a file. `procfs/` parses the text that a caller gives.
- A counter stays raw in a record. `rates.tcl` turns two records into rates.
- A field that a source cannot read is absent, and `missing` gives the reason in one line.
- Each file that shows an API starts with the header `What this shows`, `APIs`, `Platforms`, and the SPDX line for MIT.
- A test of each file is in `tests/core/` and runs with `ztcl test`. A test of `procfs/` reads the fixtures of `tests/data/proc/`.
