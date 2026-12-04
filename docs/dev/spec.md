# Spec: Dark Alley, a system monitor sample app of ztk

State: draft for the owner, 2026-12-03. Section 13 has the open decisions.

## 1. Goal and the design rules

Dark Alley is a system monitor in the style of `top`, for Linux, macOS, and Windows. It has the look and the interactions of the observe mock-up of ztk (`examples/observe-mock/` in the ztk repository): the toolbar, the summary tiles, the list of views, the drill-down with a breadcrumb, the palette, the filters, the pause and the timeline, and light and dark. It shows the processors, the memory, the processes, the disks, the network, the graphics cards, and the sensors. Each OS has a tab of its own for the things that only that OS has.

The repo is `beetlebugorg/dark-alley`, and the program is `dark-alley`. The license is MIT. The repo has the file set, the docs site, and the CI of the family standard (flight-manual#55), as the first sample app, ztk-cards, has.

The design rules are the rules of ztk-cards:

1. **Each feature shows an API.** A feature that shows nothing new goes out.
2. **The API map leads.** Each file that shows an API is small and starts with a header "What this shows". A reader finds the example of an API in less than one minute through the API map (section 10).
3. **A model of order.** Each folder has one purpose and a `README.md` that states it. Each file has one purpose. A name says what the file holds.
4. **Honest data.** The app shows only numbers that it reads. A number that it cannot read shows a dash and the reason, for example "needs root" or "no API in this version". The app makes up no number.
5. **Read-only by default.** The app changes nothing on the machine unless the user starts it with `--actions` and then confirms each action.

## 2. The data sources of each OS

This section lists each number, the interface of the OS that gives it, and the right that the interface needs. "Today" means: the app can read it with the ztcl release of today and no new API. The gap ids (G1 to G9) are in section 11, with their issue numbers.

### 2.1 What ztcl reaches today

- **`file` and `channels`** read the files of the host in host mode, as `ztk` and `ztcl` run by default. On Linux this reaches `/proc` and `/sys`. On macOS and Windows these files do not exist, so `file` gives no system number there.
- **`exec`** runs programs of the host, such as `ps`, `nvidia-smi`, or `typeperf`. A program of `exec` runs outside the root folder and outside each limit, with the full power of the user. `exec` is not sandboxed. Dark Alley does not use `exec` (decision D3 in section 13).
- **`cext`** loads a C package with the rights of the process. It is not sandboxed. Dark Alley does not use it.
- **`registry`** on Windows reads the keys of an allow list. It gives the name of the processor (`HKLM/HARDWARE/DESCRIPTION/System/CentralProcessor/0`) and nothing that moves.
- No ztcl command today lists the processes on macOS or Windows, reads a performance counter, reads a sensor, or sends a signal to a process. These are gaps G1 to G6.

So, with no new API: Linux has almost each number through `/proc` and `/sys`; macOS and Windows have only the made-up source and the recorded traces.

### 2.2 Linux

| Number | Interface | Right | Today |
|---|---|---|---|
| CPU total and per core | `/proc/stat` | none | yes |
| Hybrid cores (P and E) | `/sys/devices/cpu_core/cpus`, `/sys/devices/cpu_atom/cpus` | none | yes |
| Frequency | `/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq` | none | yes |
| Load average, uptime | `/proc/loadavg`, `/proc/uptime` | none | yes |
| Memory, swap | `/proc/meminfo` | none | yes |
| Processes: state, CPU time, memory, threads, nice, start | `/proc/PID/stat`, `/proc/PID/statm` | none | yes |
| Process user, command line | `/proc/PID/status`, `/proc/PID/cmdline` | none | yes |
| Open files of a process | `/proc/PID/fd` | same user, or root | yes, own processes |
| Disk I/O | `/proc/diskstats` | none | yes |
| Disk space | `statvfs` | none | no: no ztcl command (G1) |
| Mounts | `/proc/self/mountinfo` | none | yes |
| Network per interface | `/proc/net/dev` | none | yes |
| Pressure (PSI) | `/proc/pressure/cpu`, `memory`, `io` | none | yes |
| cgroups | `/sys/fs/cgroup/**/cpu.stat`, `memory.current`, `io.stat`, `/proc/PID/cgroup` | none | yes |
| Containers | the cgroup path: `docker-ID.scope`, `libpod-ID.scope` | none for the id; the name needs the socket of the engine, which is equal to root | the id only |
| systemd units: CPU and memory of a running unit | `/sys/fs/cgroup/system.slice/UNIT/` | none | yes |
| systemd units: the state of each unit (failed, inactive) | D-Bus `org.freedesktop.systemd1` `ListUnits` | none for a read | no (G5) |
| Temperatures, fans | `/sys/class/hwmon/*/temp*_input`, `fan*_input`, `/sys/class/thermal/` | none | yes |
| Battery | `/sys/class/power_supply/` | none | yes |
| CPU package energy (RAPL) | `/sys/class/powercap/intel-rapl:*/energy_uj` | root since Linux 5.10; a udev rule can give a group read access | with the rule |
| AMD GPU: busy, memory, temperature, power | `/sys/class/drm/card*/device/gpu_busy_percent`, `mem_info_vram_used`, hwmon | none | yes |
| Intel GPU: busy per process | DRM fdinfo: `/proc/PID/fdinfo/FD`, keys `drm-engine-*` | same user, or root | yes, own processes |
| AMD GPU per process | DRM fdinfo | same user, or root | yes, own processes |
| NVIDIA GPU: busy, memory, temperature, power, per process | NVML (`libnvidia-ml.so.1`) | none | no (G4) |
| Signal, renice | `kill(2)`, `setpriority(2)` | own processes; root for others | no (G6) |

The pattern of nvtop is the same: NVML for NVIDIA, and DRM fdinfo plus sysfs for AMD and Intel.

### 2.3 macOS

`/proc` does not exist. Each number needs G2.

| Number | Interface | Right |
|---|---|---|
| CPU per core | `host_processor_info` | none |
| E and P cores | `sysctl hw.nperflevels`, `hw.perflevel0.logicalcpu`, `hw.perflevel1.logicalcpu` | none |
| Memory, swap, compression | `host_statistics64` (`HOST_VM_INFO64`), `sysctl vm.swapusage` | none |
| Process list | `proc_listallpids`, `proc_pidinfo` (`PROC_PIDTBSDINFO`, `PROC_PIDTASKINFO`) | none for own processes. For a process of another user, the OS refuses some fields without root. The backend shows a dash for each refused field. A test on the Mac confirms the list of fields. |
| Energy impact, disk I/O of a process | `proc_pid_rusage` (`RUSAGE_INFO_V4`: `ri_billed_energy`, `ri_diskio_bytesread`) | as above |
| Disks | IOKit `IOBlockStorageDriver` "Statistics", `statfs` | none |
| Network per interface | `getifaddrs` with `if_data` | none |
| Thermal pressure | `notify_get_state` of `com.apple.system.thermalpressurelevel` | none |
| Temperatures | Apple silicon: the HID sensors of `IOHIDEventSystemClient`, a private API. Intel: the SMC through IOKit. | none, but a private API can change in each release of macOS. Decision D5. |
| GPU busy and memory | IOKit `IOAccelerator` "PerformanceStatistics" | none |
| Battery | IOKit `IOPSCopyPowerSourcesInfo` | none |
| Power of each part | `powermetrics` | root. The app never runs it. |
| launchd jobs | `launchctl` | no public API for a list. Out of version 1. |
| Signal, renice | `kill(2)`, `setpriority(2)` | own processes |

ztcl already loads CoreFoundation and Security with `dlopen` in `ztcl::mac`. The backend of G2 does the same for IOKit, so a build of ztcl for macOS still needs no SDK.

### 2.4 Windows

`/proc` does not exist. Each number needs G3.

| Number | Interface | Right |
|---|---|---|
| Process list, CPU time, memory, threads, handles | `NtQuerySystemInformation(SystemProcessInformation)`: all processes in one call | none |
| Process user, command line | `OpenProcess` with `PROCESS_QUERY_LIMITED_INFORMATION` | none for own processes; some system processes refuse |
| Process I/O | `GetProcessIoCounters` | as above |
| CPU per core, disks, network | PDH: `\Processor Information(*)\% Processor Utility`, `\PhysicalDisk(*)\*`, `\Network Interface(*)\*` | none |
| Memory | `GlobalMemoryStatusEx`, `GetPerformanceInfo` | none |
| Disk space | `GetDiskFreeSpaceExW` | none |
| GPU busy per engine and per process | PDH `\GPU Engine(*)\Utilization Percentage`, `\GPU Process Memory(*)\*`. Task Manager reads the same counters (D3DKMT below them). | none |
| NVIDIA details | NVML (`nvml.dll`) | none (G4) |
| Services | `OpenSCManagerW`, `EnumServicesStatusExW` | none for a read |
| Temperatures | no public API with no driver. WMI `MSAcpi_ThermalZoneTemperature` needs admin and gives no value on many machines. | out of version 1 |
| ETW traces (network and disk per process) | kernel providers | admin. Out of version 1. |
| End a process, priority | `TerminateProcess`, `SetPriorityClass` | own processes |

### 2.5 BSD

Out of version 1. FreeBSD has `sysctl kern.proc` and `kvm_getprocs`. A FreeBSD backend of G1 later needs no change in the app.

## 3. Architecture

### 3.1 The seam: sources and records

Each source gives the same record. So the made-up source of the observe mock-up, a recorded trace, the `/proc` reader, and the module `ztcl::sysinfo` (G1) are interchangeable. The tests, the screenshots, and the demo on the site use the made-up source and recorded traces.

A source is a namespace with four procs:

| Proc | Gives |
|---|---|
| `open OPTIONS` | A handle. |
| `fields HANDLE` | The fields that it gives, and for each missing field the reason. |
| `sample HANDLE` | One record. |
| `close HANDLE` | Nothing. |

The sources in version 1:

| Source | File | Where |
|---|---|---|
| `fake` | `core/source/fake.tcl` | each OS, the web, the tests. It makes up a machine from a seed, as `data.tcl` of the mock-up. It can act as Linux, macOS, or Windows, so the site and the tests show each OS tab. |
| `replay` | `core/source/replay.tcl` | each OS. It reads a trace file. |
| `procfs` | `core/source/procfs.tcl` | Linux, today, with `file` and `channels`. |
| `sysinfo` | `core/source/sysinfo.tcl` | each OS, when G1 to G3 ship. It replaces `procfs` on Linux by default. |

`--source auto` picks `sysinfo` when the command exists and its backend reads the CPU of this OS, else `procfs` on Linux, else it stops with a message that names the gap.

### 3.2 The record

A record is a Tcl dict. A trace is one record per line, in JSON (`ztcl::json`).

```text
t        the time of the sample, in ms since the start of the source
os       linux, macos, or windows
host     {name kernel cores model}           (static; the first record only)
cpu      {total COUNTERS cores {COUNTERS ...} kinds {p {0 1 ...} e {...}} freq {MHz ...}}
mem      {total used avail cached swap_total swap_used compressed}
procs    {cols {pid ppid name user state cpu_ns rss vsz threads nice start} rows {...}}
disks    {NAME {read_b write_b read_ops write_ops busy_ns} ...}
fs       {MOUNT {size free} ...}
net      {IFACE {rx_b tx_b rx_pk tx_pk} ...}
gpus     {ID {name busy_pct mem_used mem_total temp_mc power_mw engines {...} procs {...}} ...}
sensors  {NAME {kind temp|fan|power value unit} ...}
power    {battery {...} energy_uj {...}}
os_extra {linux {psi {...} cgroups {...} units {...}} | macos {...} | windows {...}}
missing  {FIELD REASON ...}
```

The rules of the record:

1. A counter stays raw and grows: CPU time in ns, bytes, energy in µJ. `core/rates.tcl` turns two records into rates. So a trace replays exactly, and a test checks the rates with no clock.
2. The units are fixed: ns, bytes, milli-degrees C, mW, µJ, MHz. `core/units.tcl` formats them.
3. `procs` is a table: one list of columns and one list for each row. 2,000 rows as dicts cost too much memory.
4. A process has the key `{pid start}`, so a reused PID is a new process.
5. A field that a source cannot read is absent, and `missing` gives the reason in one line.

### 3.3 The sampler

The sampler runs in its own thread (`thread::create`), with a memory limit of 256 MiB. A sample of 2,000 processes needs 20 ms or more (section 5), which is more than a frame of 16.7 ms. In the UI thread it causes late frames. The sampler sends each record to the UI thread with `thread::send -async`. The UI thread computes the rates, keeps the ring, and draws.

The CLI runs the source in its own thread, with no second thread.

The interval is 1 s by default. `--interval MS` sets it, from 250 ms to 60 s. The details of one process (`status`, `cmdline`, `fd` count, cgroup) come only for the rows on the screen and the selected process. The GPU fdinfo scan runs each 2 s, and only when the GPU view or the Linux tab is open.

### 3.4 The ring, pause, and the timeline

The ring keeps 600 samples (10 minutes at 1 s) of the system numbers and of the processes on the screen, and 60 samples of each other process. The cap is 16 MiB. Pause stops the view, and the sampler runs on. The timeline at the bottom has the CPU and memory lines of the ring. `[` and `]` step one sample. "Go live" returns. This is the timeline of the mock-up.

### 3.5 The views

The views are shared by each OS. The keys 1 to 9 select them, as in the mock-up.

| Key | View | Content |
|---|---|---|
| 1 | Overview | Tiles: CPU, memory, disk I/O, network, GPU, temperature. The top 10 processes by CPU. The charts of the last 60 s. |
| 2 | Processes | The table: PID, name, user, state, CPU %, memory, threads, a 60 s trend, GPU %. Sort by a click on a column. Filter with `/`. Tree mode with `t`. Kill with a confirm (section 4). |
| 3 | CPU | Each core with a meter and a trend. On macOS and on hybrid Intel, the P cores and the E cores in two groups. Frequency, load average. |
| 4 | Memory | Used, available, cache, swap, compressed (macOS). The top 10 processes by memory. |
| 5 | Disks | I/O per disk, the space of each mount. |
| 6 | Network | Bytes and packets per interface. |
| 7 | GPU | Each GPU: busy, memory, temperature, power, engines, and the processes that use it. |
| 8 | Sensors and power | Temperatures, fans, battery, energy. |
| 9 | The OS tab | Linux, macOS, or Windows: only the tab of the OS of the source. |

The OS tabs:

| Tab | Content |
|---|---|
| Linux | cgroups as a tree with CPU, memory, and I/O; containers by id; systemd units (from the cgroups today, with the state after G5); PSI for CPU, memory, and I/O with the 10 s, 60 s, and 300 s averages; GPU per process from fdinfo (and NVML after G4). |
| macOS | P and E cores; energy impact per process; thermal pressure (nominal, fair, serious, critical); GPU busy; sensors after decision D5. |
| Windows | Services with state and start mode, and the process of each; GPU engines (3D, copy, video decode, video encode, compute) per process, as Task Manager shows them; handles per process. |

The drill-down follows the mock-up. The route is a list of crumbs: a view, then a process, then a part of it (threads, open files, cgroup, GPU use). The detail pane shows the last crumb. Back and forward walk a history. The palette (Ctrl K) finds a process by name or PID, a view, a cgroup, a unit, a service, or a command (pause, theme, interval, kill). Light, dark, and Auto come from the same tokens as `app.css` of the mock-up. The designed states of the mock-up stay: empty, paused, "source lost", and a field with a reason in place of a number.

### 3.6 A terminal UI

No TUI in version 1. `ztcl::tui` has only `frame`, `label`, and `button` and no terminal backend today (ztcl#1374). A `top` in a terminal needs a table widget (G8). The view models of `ui/model/` have no Tk, so a TUI later is one new renderer. Version 1 has the batch mode of the CLI (`--count N`) for SSH sessions, as `top -b` has.

### 3.7 The CLI

The same core and the same sources. `main.tcl` starts the GUI when Tk is present, else the CLI, as in ztk-cards (until ztcl#1373 closes).

```text
usage: dark-alley [--source auto|procfs|sysinfo|fake|replay:FILE] [--interval MS]
                  [--once | --count N] [--json] [--sort cpu|mem|pid|name]
                  [--rows N] [--filter QUERY] [--record FILE] [--actions]
       dark-alley fields [--source S] [--json]
       dark-alley signal PID [TERM|KILL|INT|HUP] --actions
       dark-alley --help | -h | --version
```

- `--once` prints one sample: a table of the system and the top processes. With `--json` it prints the record and the rates.
- `--count N` prints N samples, one per interval, as `top -b -n N`.
- `fields` lists each field of the source, and the reason for each missing field. A user runs it to see what a right adds.
- `--record FILE` writes a trace. The file is a JSON line for each sample.
- The help follows the standard: exit 0 for `--help` and `-h`; exit 2 and `dark-alley: unknown flag X` for an unknown flag.

### 3.8 The tree

```text
core/              records, sources, rates, the ring, the filter. No Tk.
core/source/       fake.tcl, replay.tcl, procfs.tcl, sysinfo.tcl
core/procfs/       the parsers of /proc and /sys: pure procs on text, no file access.
cli/               cli.tcl
ui/model/          the view models. No Tk.
ui/tk/             the Tk renderer: window, tiles, nav, timeline, palette, confirm, charts, theme.
ui/tk/views/       one file for each view and each OS tab.
ui/app.tcl         the start of the GUI.
assets/app.css     the tokens and the layout, from the mock-up.
brand/mark.svg     the mark (source text).
main.tcl           the GUI or the CLI.
tests/             core/, model/, cli/, tk/, perf/, data/ (small text fixtures).
tools/             test.sh, help.sh, shots.tcl, apimap.tcl, perf.sh, bundle.sh, icon.tcl
docs/              the site.
```

The rules of the layers:

1. `core/` and `ui/model/` call no Tk command and read no clock. The sampler gives the time.
2. `core/procfs/` parses text that a caller gives. Only `core/source/procfs.tcl` opens a file.
3. `ui/tk/` calls `ui/model/`. A view file does not call another view file.
4. Each file that shows an API starts with the header of ztk-cards (`# What this shows:`, `# APIs:`, `# Platforms:`, `# SPDX-License-Identifier: MIT`).
5. No binary file and no generated file in git: no PNG, no trace of a real machine, no API map page. A trace of a real machine has the process names of a person, so it stays out of git. The fixtures in `tests/data/` are small text files that a person writes.

## 4. Safety

- **Read-only by default.** With no `--actions`, the kill and renice buttons are off, with the hint "Start with --actions to end or renice a process". The palette has no such command.
- **A confirm for each action.** The dialog names the PID, the name, the user, the command line, and the signal. TERM is the default and KILL is the second choice. On Windows the dialog says "End process" and explains that Windows has no TERM. The dialog has no "do not ask again".
- **No elevation.** The app never asks for root or admin, and never runs `sudo`, `powermetrics`, or a helper. An action on a process of another user fails with the error of the OS, and the app shows it.
- **No `exec` and no `cext`.** Both give a script the full power of the user.

What runs with no elevated right, and what a user grants for the deep numbers:

| OS | No right | A user can grant | Root or admin only |
|---|---|---|---|
| Linux | each row of 2.2 except the last column | read access to `energy_uj` through a udev rule (the page `platforms/linux.md` has the rule) | fdinfo, `fd`, and I/O of processes of other users; container names |
| macOS | the system numbers, own processes, thermal pressure, GPU | nothing | `powermetrics`; some fields of processes of other users |
| Windows | each row of 2.4 except temperatures and ETW | nothing | ETW kernel traces; temperatures need a driver |

The capabilities of `ztcl.project` and why:

| Capability | Why | Files | Until |
|---|---|---|---|
| `file`, `channels` | `/proc` and `/sys` on Linux; a trace file | `core/source/procfs.tcl`, `core/trace.tcl` | `file` gives write access too. G7 gives a read-only form for `/proc` and `/sys`. |
| `thread` | the sampler thread | `core/sampler.tcl` | |
| `event` | `after` for the interval and the debounce of the filter | `ui/app.tcl` | |
| `clock` | the time of a sample | `core/sampler.tcl` | |
| `sysinfo` | the module of G1 | `core/source/sysinfo.tcl` | after G1 |
| `signal` | kill and renice | `core/actions.tcl` | after G6 |

The program holds `signal` in its list, so the flag `--actions` is a rule of the app, not of ztcl. ztcl#1127 (a script asks for its capabilities, and the program asks the user) is the better form later. Not used, and the sandbox page says why: `exec`, `cext`, `socket`, `env`, `launch`, `interp`, `random`.

## 5. Performance budget

| Item | Budget | How tested |
|---|---|---|
| Own CPU | under 1% of one core, the median over 60 s, at a 1 s interval, with 2,000 processes | `tools/perf.sh`: start 2,000 `sleep` processes, run `dark-alley` headless for 60 s, and read the CPU time of its own row from the source. CI on Linux checks under 2%, because a CI runner is noisy. The 1% check runs by hand at each release on the reference machine. |
| Own memory | GUI under 150 MiB RSS; CLI under 40 MiB | the same run reads its own RSS |
| Ring | 16 MiB cap | a test fills the ring with 2,000 processes for 600 samples |
| Frame | p99 under 16.7 ms on a ReleaseFast build, 1280 x 800, while the table of 2,000 rows updates each second | the frame stats of ztk, as `tests/observe-mock.sh STRICT=1` of the mock-up |
| A sample | under 20 ms for 2,000 processes with `procfs`; under 6 ms with G1 | `tools/perf.sh --sample` |

Measured today, 2026-12-03, ztcl 1.0.0-beta.3 ReleaseFast, Intel Core i7-6700K, about 520 processes:

| Read of `/proc/PID/stat` | Per process |
|---|---|
| `open`, `read`, `close` each time | 11.4 µs |
| A channel that stays open: `seek 0` and `read` | 5.2 µs |
| `stat`, `statm`, and `status`, each opened each time | 45 µs |

So the `procfs` source keeps one channel open for each process, reads only `stat` for each process, and reads `statm` and `status` only for the rows on the screen. With 2,000 processes, the reads alone are about 10 ms each second. The parse of the lines and the loop of the table add about 10 ms in ztcl 1.0.0-beta.8, so the budget of `procfs` is 20 ms. G1 reads in native code, and its goal is 3 µs per process. The table updates only the rows on the screen (G9 measures `ttk::treeview` at this load).

## 6. Tests

| Kind | How | Where |
|---|---|---|
| Core | `ztcl test` with no capability: records, rates, the ring, the filter, the tree, the fake source, replay | CI, each OS |
| Parsers | `ztcl test` on the text of `tests/data/proc/` | CI, each OS |
| `procfs` source | `ztcl --allow file,channels` on a fixture tree, then on the real `/proc` of the runner | CI, Linux |
| `sysinfo` source | `dark-alley fields --json` on the runner: each field of the table of the OS is present, or missing with a reason | CI, each OS, after G1 to G3 |
| View models | `ztcl test` on `tests/model/` | CI, each OS |
| CLI | `tests/cli/*.test` with `--source fake` and `--source replay:`; `tools/help.sh` | CI, each OS |
| Tk UI | `ztk --headless` with the fake source and `ztk::inject`: sort, filter, tree, drill-down, palette, pause and step, theme, kill with a confirm (the fake source records the signal), each OS tab | CI, each OS |
| Performance | `tools/perf.sh` | CI, Linux; by hand at a release |
| Screenshots | `tools/shots.tcl`: each view and each OS tab, light and dark, 1280 x 800, scale 2, from the fake source with a frozen clock | the docs workflow, Linux |
| API map | `tools/apimap.tcl --check` | CI |

## 7. Docs site

Flight Manual with the style `beetlebug` and `site.fm`, as ztk-cards.

| Group | Page | Content |
|---|---|---|
| Start | `docs/README.md` | What the app is, a picture of each OS tab, the API map link. |
| Start | `docs/api-map.md` (made at the docs build) | One row for each area: the area, the APIs, the file. |
| Start | `docs/install.md` | Get ztcl and ztk, clone, `ztk run`, `ztcl run --once`. |
| Start | `docs/try.md` | The app in the page (the wasm build of ztk) with the fake source. |
| Tutorial | `docs/tutorial/01-record.md` to `04-os-tab.md` | 1 a source and the record; 2 rates and the ring; 3 the CLI; 4 a view model and an OS tab. Each step ends with a command that the reader runs. |
| Guides | `docs/guides/sources.md` | The seam of sources, the record, record and replay. |
| Guides | `docs/guides/sandbox.md` | Each capability, why, and the file. Why no `exec`. |
| Guides | `docs/guides/safety.md` | Read-only by default, `--actions`, the confirm, the rights. |
| Guides | `docs/guides/performance.md` | The budget, the numbers, how to measure. |
| Platforms | `docs/platforms/linux.md`, `macos.md`, `windows.md` | The table of section 2 for the OS, the udev rule for RAPL, build, run, bundle. |
| Reference | `docs/reference/cli/*.md` | One entry for each command, in the ztcl format. |
| Reference | `docs/reference/record.md` | Each field, its unit, and its source on each OS. |
| Reference | `docs/reference/files.md` | Each folder and file and its layer. |

## 8. Repo front, CI, and release

- The files of Flight Manual `templates/repo`, as ztk-cards: README, LICENSE, AGENTS.md, WRITING.md, PROCESS.md, CONTRIBUTING.md, DISCUSSIONS.md, SECURITY.md, CHANGELOG.md, the discussion forms, `.github/ISSUE_TEMPLATE/config.yml`, `.gitignore`.
- Repo settings: rebase merge only, delete the branch at merge, no wiki, homepage `https://beetlebug.org/dark-alley/`.
- `ci.yml` "CI": Linux x86-64, Linux arm64, macOS arm64, Windows x86-64. Steps: get the ztcl and ztk releases with the SHA256SUMS check, `ztcl build`, `tools/test.sh`, `tools/help.sh`, the doc examples, the Tk UI tests, `dark-alley --once --json` on the runner. Linux adds `tools/perf.sh`.
- `docs.yml` "Docs", jobs `build` and `deploy`: shots, the wasm build for `try.md`, `tools/apimap.tcl`, `flight-manual build -strict`.
- `release.yml`: at a tag `vX.Y.Z`: `dark-alley-VERSION-ARCH-OS.tar.gz` (a `.zip` on Windows), the macOS `.app` in a `.tar.gz`, and `SHA256SUMS`.

## 9. What works at v0.1.0 on each OS

| OS | With the ztcl of today | After the gaps |
|---|---|---|
| Linux | each view and the Linux tab, except NVIDIA, disk space, unit states, kill, and renice | G1, G4, G5, G6, G7 |
| macOS | the fake source and traces only; a message names G2 | G1, G2, G6 |
| Windows | the fake source and traces only; a message names G3 | G1, G3, G4, G6 |
| Web | the fake source and traces | none |

## 10. The API map

| Area | File | Status |
|---|---|---|
| Files of the host: `/proc`, `/sys`, held channels | `core/source/procfs.tcl` | today |
| Text parsing: `scan`, `split`, `string` | `core/procfs/stat.tcl` | today |
| Threads and `thread::send -async` | `core/sampler.tcl` | today |
| Limits of a thread | `core/sampler.tcl` | today |
| JSON lines | `core/trace.tcl` | today |
| `ztcl::sysinfo` | `core/source/sysinfo.tcl` | G1 to G5 |
| Signals | `core/actions.tcl` | G6 |
| Flex layout and the stylesheet | `assets/app.css`, `ui/tk/window.tcl` | today |
| Dark and light | `ui/tk/theme.tcl` | today |
| Canvas charts | `ui/tk/charts.tcl` | today; the chart widget later (ztk#627) |
| A large table: `ttk::treeview` | `ui/tk/views/procs.tcl` | today; budget G9 |
| `ttk::panedwindow`, the detail pane | `ui/tk/window.tcl` | today |
| Keys and the palette | `ui/tk/palette.tcl` | today |
| A confirm dialog | `ui/tk/confirm.tcl` | today |
| The event loop: `after` | `ui/app.tcl` | today |
| View models | `ui/model/procs.tcl` | today |
| Headless tests | `tests/tk/run.tcl` | today |
| Capabilities | `ztcl.project`, `docs/guides/sandbox.md` | today |

## 11. Gaps: issues in other repos

| Id | Issue | Title | Kind |
|---|---|---|---|
| G1 | ztcl#1413 | `ztcl::sysinfo`: a read-only module of the numbers of the host, with the capability `sysinfo`, the record format, and the Linux backend | core |
| G2 | ztcl#1414 | `ztcl::sysinfo` on macOS: libproc, host statistics, sysctl, IOKit, thermal pressure | core |
| G3 | ztcl#1415 | `ztcl::sysinfo` on Windows: the process list, PDH, GPU engine counters, services | core |
| G4 | ztcl#1416 | `ztcl::sysinfo` GPUs: NVML by `dlopen` on Linux and Windows | core |
| G5 | ztcl#1417 | `ztcl::sysinfo` on Linux: the systemd units over D-Bus, read only | core |
| G6 | ztcl#1418 | The capability `signal`: send a signal to a process, and set its priority | closed task |
| G7 | ztcl#1419 | A read-only form of `file` for a list of host folders | core |
| G8 | ztcl#1420 | `ztcl::tui`: a table widget with columns, sort, a selection, and scroll | closed task |
| G9 | ztk#925 | `ttk::treeview`: a benchmark of 2,000 rows that change each second, and a budget | closed task |

Bugs found during the build of the app. Each one has a workaround, so none blocks the app:

| Issue | Bug | Workaround |
|---|---|---|
| ztcl#1448 (beta.10) | `dict get` on a shared list converts the list to a dict at each call. | `core/rates.tcl` returns a real dict. |
| ztk#752 | `photo data` and `photo write` fail, with the same fault as `photo copy`. | `tools/icon.tcl` saves the PNG of `ztk::snapshot`. |
| ztk#938 (beta.10) | A button keeps the colors of the old theme after a theme switch. | `tools/shots.tcl` starts each theme in its own run. |
| ztk#760 | The release of 1.0.0-beta.8 has no `ztk.wasm` for `ztk bundle --target wasm`. | `docs.yml` skips the web build with a notice. |

Existing issues that the app needs, with a comment: ztk#627 (the chart widget), ztcl#1374 (the terminal backend of `ztcl::tui`), ztcl#1384 (a per-user folder for the settings), ztcl#1127 (a script asks for its capabilities), ztcl#345 (`tcl::process`, near G6).

## 12. Tickets

The tickets are issues of this repo in the milestone v0.1.0, in the order of this table. The number of a ticket is its issue number. "ergo": a low-cost worker can do it from the ticket. "core": needs design judgment. The label `machine: Linux`, `machine: Mac`, or `machine: Windows` marks a ticket that needs that machine.

| # | Kind | Min | Machine | Title | Files | Check | After |
|---|---|---|---|---|---|---|---|
| 1 | ergo | 60 |  | The repo front and the folder READMEs | the files of Flight Manual `templates/repo`; a `README.md` in each top folder of 3.8 | the file lists of 3.8 and 8 |  |
| 2 | ergo | 30 |  | The project and the start | `ztcl.project`, `main.tcl`, `brand/mark.svg` | `ztcl run -- --help` exits 0; `ztk --headless --exit-after-frames 2 main.tcl` exits 0 | 1 |
| 3 | core | 90 |  | The record format and the units | `core/record.tcl`, `core/units.tcl`, `docs/reference/record.md`, tests | `ztcl test`; each field of 3.2 has a unit and a check | 2 |
| 4 | core | 60 |  | Rates from counters | `core/rates.tcl`, tests | `ztcl test`: counter wrap, a reused PID (key `{pid start}`), a lost process, a new process | 3 |
| 5 | ergo | 60 |  | The ring and the history | `core/ring.tcl`, tests | `ztcl test`: 600 samples, 60 for each hidden process, the 16 MiB cap | 3 |
| 6 | core | 90 |  | The made-up source | `core/source/fake.tcl`, tests | `ztcl test`: the same seed gives the same records; `-os linux, macos, windows` each give their OS fields | 3 |
| 7 | ergo | 60 |  | Record and replay of traces | `core/trace.tcl`, `core/source/replay.tcl`, `tests/data/*.jsonl` | `ztcl test`: a fake run, recorded and replayed, gives the same rates | 6 |
| 8 | core | 90 | Linux | The parsers of /proc | `core/procfs/stat.tcl`, `meminfo.tcl`, `diskstats.tcl`, `netdev.tcl`, `psi.tcl`, `tests/data/proc/` | `ztcl test` with no capability: one case for each file kind, and odd process names with spaces and parentheses | 3 |
| 9 | core | 90 | Linux | The procfs source | `core/source/procfs.tcl`, tests | `ztcl --allow file,channels`: the fixture tree, then the real `/proc`; channels stay open; under 20 ms for 2,000 processes | 8 |
| 10 | ergo | 60 | Linux | Sensors, battery, RAPL, and AMD GPUs from /sys | `core/procfs/hwmon.tcl`, `core/procfs/drm.tcl`, tests | fixtures; a missing `energy_uj` right gives the reason, not an error | 9 |
| 11 | core | 90 | Linux | cgroups, containers, and systemd units from the cgroup tree | `core/procfs/cgroup.tcl`, tests | fixtures of a desktop and of a host with containers | 9 |
| 12 | ergo | 90 | Linux | GPU use per process from DRM fdinfo | `core/procfs/fdinfo.tcl`, tests | fixtures of i915, xe, and amdgpu keys; the scan runs each 2 s and only when a view needs it | 9 |
| 13 | core | 60 |  | The process tree and the filter query | `core/proctree.tcl`, `core/filter.tcl`, tests | 30 query cases: words, `user:me`, `cpu>5`, `mem>100M`, `state:R`, `gpu`, `unit:NAME` | 3 |
| 14 | core | 90 |  | The sampler thread | `core/sampler.tcl`, tests | a thread with a 256 MiB limit sends records with `thread::send -async`; interval from 250 ms to 60 s; a source error is a record with `missing`, not a crash | 6 |
| 15 | core | 60 |  | Actions behind a flag | `core/actions.tcl`, tests | no `--actions`: refused; the fake source records the signal; the real path waits on ztcl G6 | 14 |
| 16 | ergo | 90 |  | The CLI | `cli/cli.tcl`, `tests/cli/`, `tools/help.sh`, `tools/test.sh` | `tools/test.sh`; `tools/help.sh build/dark-alley`; `--once --json`, `--count 3`, `fields`, `--record` | 14 |
| 17 | ergo | 45 |  | The CLI reference | `docs/reference/cli/*.md` | the doc examples run with `--source fake` | 16 |
| 18 | core | 90 |  | The session, the routes, and the history | `ui/model/session.tcl`, tests | `ztcl test`: crumbs, back, forward, pause, step, the selection kept across samples | 5 |
| 19 | core | 90 |  | The overview and CPU view models | `ui/model/overview.tcl`, `ui/model/cpu.tcl`, tests | tiles, top 10, P and E groups from the fake source of each OS | 18 |
| 20 | core | 90 |  | The processes view model | `ui/model/procs.tcl`, tests | sort, filter, tree, visible rows only, the kill request | 13, 18 |
| 21 | ergo | 60 |  | The memory, disks, and network view models | `ui/model/memory.tcl`, `disks.tcl`, `network.tcl`, tests | `ztcl test` | 18 |
| 22 | ergo | 60 |  | The GPU and sensors view models | `ui/model/gpu.tcl`, `ui/model/sensors.tcl`, tests | `ztcl test`; a missing field gives a dash and the reason | 18 |
| 23 | ergo | 90 |  | The OS tab view models | `ui/model/linux.tcl`, `macos.tcl`, `windows.tcl`, tests | `ztcl test` with the fake source of each OS | 18 |
| 24 | ergo | 45 |  | The palette model | `ui/model/palette.tcl`, tests | fuzzy find over processes, views, cgroups, units, services, and commands | 18 |
| 25 | ergo | 60 |  | The theme and the tokens | `assets/app.css`, `ui/tk/theme.tcl` | headless: Light, Dark, and Auto change the colors; the tokens match the mock-up | 2 |
| 26 | ergo | 60 |  | The charts | `ui/tk/charts.tcl` | headless: spark, meter, stack, lines from the mock-up draw with the tokens | 25 |
| 27 | core | 120 |  | The window frame | `ui/tk/window.tcl`, `tiles.tcl`, `nav.tcl`, `timeline.tcl` | headless: toolbar, tiles, nav keys 1 to 9, breadcrumb, timeline; screenshot | 19, 26 |
| 28 | core | 120 |  | The processes view | `ui/tk/views/procs.tcl` | headless: 2,000 rows, sort, `/` filter, `t` tree, only visible rows update; frame p99 under 16.7 ms | 20, 27 |
| 29 | ergo | 60 |  | The confirm dialog for actions | `ui/tk/confirm.tcl` | headless: no `--actions` shows the hint; with it, the dialog names PID, name, user, signal; Cancel sends nothing | 15, 28 |
| 30 | ergo | 90 |  | The overview and CPU views | `ui/tk/views/overview.tcl`, `cpu.tcl` | headless test; screenshot | 27 |
| 31 | ergo | 90 |  | The memory, disks, and network views | `ui/tk/views/memory.tcl`, `disks.tcl`, `network.tcl` | headless test | 21, 27 |
| 32 | ergo | 90 |  | The GPU and sensors views | `ui/tk/views/gpu.tcl`, `sensors.tcl` | headless test | 22, 27 |
| 33 | ergo | 90 | Linux | The Linux tab | `ui/tk/views/linux.tcl` | headless with the fake source; on a Linux machine with the procfs source: cgroups, PSI, units, GPU per process | 23, 27 |
| 34 | ergo | 60 | Mac | The macOS tab | `ui/tk/views/macos.tcl` | headless with the fake source; on the Mac: layout, light and dark | 23, 27 |
| 35 | ergo | 60 | Windows | The Windows tab | `ui/tk/views/windows.tcl` | headless with the fake source; on Windows: layout, light and dark | 23, 27 |
| 36 | ergo | 60 |  | The palette, the keys, pause, and the timeline | `ui/tk/palette.tcl`, `ui/tk/keys.tcl` | headless: Ctrl K, P, `[`, `]`, Go live | 24, 27 |
| 37 | ergo | 45 |  | The designed states | `ui/tk/states.tcl` | headless: empty, paused, source lost, a field with a reason | 27 |
| 38 | ergo | 90 |  | The Tk UI test runner | `tests/tk/run.tcl`, `tools/test.sh` | `tools/test.sh` runs each flow of section 6 | 36 |
| 39 | core | 90 | Linux | The performance check | `tools/perf.sh`, `docs/guides/performance.md` | 2,000 sleepers, 60 s: own CPU, RSS, sample time, frame p99 in one line each | 9, 28 |
| 40 | ergo | 60 |  | Screenshots | `tools/shots.tcl` | each view and each OS tab, light and dark; the PNGs stay out of git | 37 |
| 41 | ergo | 30 |  | The icon at build time | `tools/icon.tcl` | a PNG of 1024 x 1024 pixels from `brand/mark.svg` | 2 |
| 42 | ergo | 60 |  | CI | `.github/workflows/ci.yml` | green on a PR on the four runners | 38 |
| 43 | ergo | 45 |  | The docs site frame | `site.fm`, `docs/README.md`, `install.md`, `try.md`, `.github/workflows/docs.yml` | `flight-manual build -strict` | 40 |
| 44 | ergo | 60 |  | The API map | `tools/apimap.tcl`, `tools/api-areas.txt` | `tools/apimap.tcl --check` | 43 |
| 45 | ergo | 90 |  | The guides | `docs/guides/sources.md`, `sandbox.md`, `safety.md` | build; a person reads them | 43 |
| 46 | ergo | 90 |  | The platform pages | `docs/platforms/linux.md`, `macos.md`, `windows.md` | the tables of section 2; the udev rule for RAPL works on a Linux machine | 43 |
| 47 | ergo | 90 |  | The tutorial | `docs/tutorial/01..04` | each command of each step runs | 43 |
| 48 | core | 90 |  | The sysinfo source | `core/source/sysinfo.tcl`, tests | maps the output of `ztcl::sysinfo` to records; `--source auto` picks it; `fields --json` on each runner | 14 |
| 49 | ergo | 60 |  | The bundles | `tools/bundle.sh` | Linux and wasm on Linux; macOS on the Mac; Windows on Windows | 2 |
| 50 | ergo | 60 |  | The release | `.github/workflows/release.yml`, `docs/dev/release-checks.md` | a tag on a fork makes the assets and `SHA256SUMS` | 42 |
| 51 | ergo | 60 | Mac | Hand check on the Mac | none | the lines of `release-checks.md` for macOS | 50 |
| 52 | ergo | 60 | Windows | Hand check on Windows | none | the lines of `release-checks.md` for Windows | 50 |

Total: 52 tickets, 3,780 minutes (about 63 hours). Core: 16 tickets, 1,410 minutes. Ergo: 36 tickets, 2,370 minutes. Linux: 8, 9, 10, 11, 12, 33, 39. Mac: 34, 51. Windows: 35, 52.

Ticket 15 waits on ztcl#1418 for the real signal. Ticket 48 waits on ztcl#1413 and, for macOS and Windows, on ztcl#1414 and ztcl#1415. The gap issues of section 11 are apart from this total.

## 13. Decisions of the owner

| Id | Question | Recommendation |
|---|---|---|
| D1 | The ztcl API: one built-in module `ztcl::sysinfo` with per-OS backends in Zig, or native code in the app? | The module. ztcl projects have no native code, and `cext` is not sandboxed. A read-only capability is a good sample of the sandbox. |
| D2 | v0.1.0 on macOS and Windows waits on G2 and G3. | Yes. Ship v0.1.0 for Linux and the web, and v0.2.0 when G2 and G3 close. |
| D3 | A stopgap with `exec` (`ps`, `vm_stat`, `typeperf`) on macOS and Windows? | No. `exec` gives the full power of the user, and the app is a sample of the sandbox. |
| D4 | A TUI in version 1? | No. After ztcl#1374 and G8. The CLI batch mode covers SSH. |
| D5 | Temperatures on Apple silicon use a private API. | Yes, behind a check that shows a dash when the API fails. |
| D6 | Kill and renice need `--actions` and a confirm. | Yes. |
| D7 | English only in version 1. | Yes. ztk-cards shows msgcat. |
