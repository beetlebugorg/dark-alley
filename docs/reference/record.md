# The record

A record is one sample of a source: a Tcl dict with the fields below. `core/record.tcl` defines the fields, checks a record, and gives its JSON form. Each source gives the same record, so each part of the app reads one format. [Sources](../guides/sources.md) explains the seam.

## The rules

1. A counter stays raw and grows: CPU time in ns, bytes, energy in µJ. `core/rates.tcl` turns two records into rates.
2. The units are fixed: ns, bytes, milli-degrees C (mC), mW, µJ, MHz. `core/units.tcl` formats them.
3. `procs` is a table: one list of columns and one list for each row.
4. A process has the key `{pid start}`, so a reused PID is a new process.
5. A field that a source cannot read is absent, and `missing` gives the reason in one line.

`da::record::check RECORD` returns the problems of a record: a key that is not a field, a missing `t` or `os`, a counter that is not a whole number of zero or more, a row of `procs` with the wrong count of values, and a reason of `missing` that is not one line.

## The fields

| Field | Keys | Unit |
|---|---|---|
| `t` | | ms since the start of the source |
| `os` | | `linux`, `macos`, or `windows` |
| `host` | `name`, `kernel`, `cores`, `model`, `user` | text. `user` is the user of the app, for the filter `user:me`. |
| `uptime` | | s since the boot |
| `cpu` | `total`, `cores`, `kinds`, `freq`, `load` | ns for the counters, MHz for `freq`, and the load average as numbers |
| `mem` | `total`, `used`, `avail`, `cached`, `swap_total`, `swap_used`, `compressed` | bytes. On Linux `cached` is the buff/cache of `free`: `Buffers`, `Cached`, and `SReclaimable`. |
| `procs` | `cols`, `rows` | a table, below |
| `disks` | for each disk: `read_b`, `write_b`, `read_ops`, `write_ops`, `busy_ns` | bytes, operations, ns |
| `fs` | for each mount: `size`, `free`, `type`, `dev` | bytes |
| `net` | for each interface: `rx_b`, `tx_b`, `rx_pk`, `tx_pk` | bytes, packets |
| `gpus` | for each GPU: `name`, `vendor`, `busy_pct`, `mem_used`, `mem_total`, `temp_mc`, `power_mw`, `engines`, `procs`, and `reason` for a card with no number | %, bytes, mC, mW |
| `sensors` | for each sensor: `kind` (`temp`, `fan`, or `power`), `value`, `unit`, `label` | mC for a temperature, rpm for a fan, mW for a power |
| `power` | `battery {pct state power_mw}`, `energy {NAME {uj max_uj}}` | %, mW, µJ |
| `os_extra` | `linux {psi cgroups units}`, `macos {thermal}`, or `windows {services}` | see below |
| `missing` | `FIELD REASON` pairs | text, one line for each reason |

`cpu.total` and each item of `cpu.cores` is a dict of CPU time in ns with the keys `user`, `system`, `idle`, `iowait`, and `other` (irq, softirq, steal, and the nice time that is not user time). `cpu.kinds` gives the indexes of the P cores and the E cores, as `{p {0 1 2 3} e {4 5 6 7}}`. A CPU with one kind of core has no `kinds`.

### procs

`cols` starts with the columns that each source gives, in this order:

| Column | Unit |
|---|---|
| `pid`, `ppid` | |
| `name`, `user`, `state` | text. `state` is one letter, such as `R`, `S`, or `I`. |
| `cpu_ns` | ns of CPU time since the start of the process |
| `rss`, `vsz` | bytes |
| `threads`, `nice` | |
| `start` | ns since the boot |

A source adds columns after these. `procfs` and `fake:linux` add `cgroup` and `cmd`. `fake:macos` adds `energy_nj` (nJ) and `cmd`. `fake:windows` adds `handles` and `cmd`.

### gpus

`engines` is a dict of the busy percent of each engine, such as `{gfx 16 compute 2 video 1}` on Linux or `{3D 18 Copy 4 VideoDecode 1 VideoEncode 0 Compute 2}` on Windows. `procs` is a dict of PID to `{busy_ns NS mem BYTES ?engine NAME?}`: the GPU time and the GPU memory of each process.

### os_extra

| OS | Key | What it holds |
|---|---|---|
| Linux | `psi` | For `cpu`, `memory`, and `io`: `some10`, `some60`, `some300`, `full10`, `full60`, `full300`, in %. A kernel before 5.13 has no `full` for the CPU. |
| Linux | `cgroups` | For each path of the cgroup v2 tree: `cpu_ns`, `mem` (bytes), `io_r`, `io_w` (bytes), `procs`, and `unit` or `container` when the path is one. |
| Linux | `units` | For each systemd unit with a cgroup: `cpu_ns`, `mem`, and `procs`. The state needs G5. |
| macOS | `thermal` | `nominal`, `fair`, `serious`, or `critical`. |
| Windows | `services` | For each service: `display`, `state`, `start`, and `pid`. |

## The source of each field on each OS

Linux is the `procfs` source of ztcl 1.0.0-beta.8. macOS and Windows have no source of the machine until G2 and G3, so their columns give the interface of [macOS](../platforms/macos.md) and [Windows](../platforms/windows.md) that `ztcl::sysinfo` is to read. The fake source gives each field of each OS but the missing fields of the last column.

| Field | Linux (`procfs`) | macOS (after G2) | Windows (after G3) | Missing in `fake:OS` |
|---|---|---|---|---|
| `t` | the sampler | the sampler | the sampler | |
| `host` | `/proc/sys/kernel/hostname`, `osrelease`, `/proc/cpuinfo`, `/proc/self/status`, `/etc/passwd` | | `registry` for the model | |
| `uptime` | `/proc/uptime` | | | |
| `cpu.total`, `cpu.cores` | `/proc/stat` | `host_processor_info` | PDH `\Processor Information(*)` | |
| `cpu.kinds` | `/sys/devices/cpu_core/cpus`, `cpu_atom/cpus` | `sysctl hw.perflevel*` | | |
| `cpu.freq` | `scaling_cur_freq` of `/sys/devices/system/cpu` | | | |
| `cpu.load` | `/proc/loadavg` | | no load average | Windows |
| `mem` | `/proc/meminfo` | `host_statistics64`, `sysctl vm.swapusage` | `GlobalMemoryStatusEx`, `GetPerformanceInfo` | |
| `procs` | `/proc/PID/stat`, `status`, `cmdline`, `cgroup` | `proc_listallpids`, `proc_pidinfo`, `proc_pid_rusage` | `NtQuerySystemInformation`, `OpenProcess` | |
| `disks` | `/proc/diskstats` | IOKit `IOBlockStorageDriver` | PDH `\PhysicalDisk(*)` | |
| `fs` | missing: `statvfs` needs G1 | `statfs` | `GetDiskFreeSpaceExW` | |
| `net` | `/proc/net/dev` | `getifaddrs` | PDH `\Network Interface(*)` | |
| `gpus` | `/sys/class/drm` for AMD, and DRM fdinfo for the processes | IOKit `IOAccelerator` | PDH `\GPU Engine(*)`, `\GPU Process Memory(*)` | |
| `gpus.nvidia` | missing: NVML needs G4 | | NVML, after G4 | Linux |
| `sensors` | `/sys/class/hwmon`, `/sys/class/thermal` | HID sensors or the SMC (decision D5) | no public API | Windows |
| `power.battery` | `/sys/class/power_supply` | `IOPSCopyPowerSourcesInfo` | | Linux, Windows |
| `power.energy` | RAPL `energy_uj` of `/sys/class/powercap` | needs `powermetrics` and root | no counter with no driver | macOS, Windows |
| `os_extra.linux` | `/proc/pressure`, `/sys/fs/cgroup` | | | |
| `units.state` | missing: D-Bus needs G5 | | | Linux |
| `os_extra.macos` | | `notify_get_state` of the thermal pressure | | |
| `os_extra.launchd` | | no public API | | macOS |
| `os_extra.windows` | | | `EnumServicesStatusExW` | |

A cell with no text has no interface in section 2 of [the spec](../dev/spec.md) yet.

## The JSON form

A trace and `--json` write a record as one line of JSON. `da::record::to_json` encodes a record by the schema of `core/record.tcl`: a text column of `procs` is a string, a number is a JSON number, and an empty number is a string. `da::record::from_json` parses one line back into a dict.
