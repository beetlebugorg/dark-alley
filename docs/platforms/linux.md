# Linux

On Linux, the source `procfs` reads the numbers of the machine from `/proc` and `/sys` with the capabilities `file` and `channels`. It needs no new API of ztcl, and `--source auto` picks it. This page gives each number, its interface, the right that it needs, and what the app reads with ztcl 1.0.0-beta.8.

## The numbers

| Number | Interface | Right | Field of the record | Today |
|---|---|---|---|---|
| CPU total and per core | `/proc/stat` | none | `cpu.total`, `cpu.cores` | yes |
| Hybrid cores (P and E) | `/sys/devices/cpu_core/cpus`, `/sys/devices/cpu_atom/cpus` | none | `cpu.kinds` | yes |
| Frequency | `/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq` | none | `cpu.freq` | yes |
| Load average, uptime | `/proc/loadavg`, `/proc/uptime` | none | `cpu.load`, `uptime` | yes |
| Memory, swap | `/proc/meminfo` | none | `mem` | yes |
| Processes: state, CPU time, memory, threads, nice, start | `/proc/PID/stat` | none | `procs` | yes |
| Process user, command line | `/proc/PID/status`, `/proc/PID/cmdline`, `/etc/passwd` | none | `procs` columns `user` and `cmd` | yes |
| Open files of a process | `/proc/PID/fd` | same user, or root | none | no: the source does not read them in version 1 |
| Disk I/O | `/proc/diskstats` | none | `disks` | yes |
| Disk space and mounts | `statvfs`, `/proc/self/mountinfo` | none | `fs` | no: no ztcl command for `statvfs` (G1) |
| Network per interface | `/proc/net/dev` | none | `net` | yes |
| Pressure (PSI) | `/proc/pressure/cpu`, `memory`, `io` | none | `os_extra.linux.psi` | yes |
| cgroups | `/sys/fs/cgroup/**/cpu.stat`, `memory.current`, `io.stat`, `/proc/PID/cgroup` | none | `os_extra.linux.cgroups` | yes |
| Containers | the cgroup path: `docker-ID.scope`, `libpod-ID.scope` | none for the id. The name needs the socket of the engine, and access to that socket is equal to root. | `container` of a cgroup | the id only |
| systemd units: CPU and memory of a running unit | `/sys/fs/cgroup/system.slice/UNIT/` | none | `os_extra.linux.units` | yes |
| systemd units: the state of each unit | D-Bus `org.freedesktop.systemd1` `ListUnits` | none for a read | `units.state` | no (G5) |
| Temperatures, fans | `/sys/class/hwmon/*/temp*_input`, `fan*_input`, `/sys/class/thermal/` | none | `sensors` | yes |
| Battery | `/sys/class/power_supply/`, the first supply of the type `Battery` that is not of the scope `Device` (a mouse or a pad) | none | `power.battery` | yes |
| CPU package energy (RAPL) | `/sys/class/powercap/intel-rapl:*/energy_uj` | root since Linux 5.10. A udev rule can give a group read access. | `power.energy` | with the rule |
| AMD GPU: busy, memory, temperature, power | `/sys/class/drm/card*/device/gpu_busy_percent`, `mem_info_vram_used`, hwmon | none | `gpus` | yes |
| Intel and AMD GPU per process | DRM fdinfo: `/proc/PID/fdinfo/FD`, keys `drm-engine-*` | same user, or root | `gpus.ID.procs` | yes, own processes |
| NVIDIA GPU | NVML (`libnvidia-ml.so.1`) | none | `gpus.nvidia` | the card and its name, with the reason in `reason`. The numbers need G4. |
| Signal, renice | `kill(2)`, `setpriority(2)` | own processes, or root for others | none | no (G6) |

The kernel counts CPU time in clock ticks. The source uses a `CLK_TCK` of 100, so one tick is 10,000,000 ns. It uses a page size of 4096 bytes, as on x86-64 and on most arm64 kernels.

## What this machine gives

`fields` lists the fields that the source reads on this machine, and the reason of each missing field. On a VM with no sensors, no battery, no RAPL, and no GPU:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl fields --source procfs
```

```text
Fields of the source procfs:
  t         ms     the time of the sample since the start of the source
  os        name   linux, macos, or windows
  host      text   the name, the kernel, the count of cores, the model, and the user of the app
  uptime    s      seconds since the boot
  cpu       ns     CPU time counters, the total and each core; freq in MHz
  mem       bytes  memory and swap
  procs     table  one row for each process; cpu_ns in ns, rss and vsz in bytes
  disks     bytes  bytes and operations of each disk; busy_ns in ns
  net       bytes  bytes and packets of each interface
  os_extra  mixed  the numbers that only one OS has

Missing, and why:
  fs               disk space needs statvfs: ztcl#1413 (G1)
  gpus.nvidia      NVML needs ztcl#1416 (G4)
  cpu.freq         no cpufreq in /sys/devices/system/cpu
  sensors          no hwmon chip or thermal zone in /sys/class
  power.battery    no battery in /sys/class/power_supply
  power.energy     no RAPL counter in /sys/class/powercap
  power            no battery and no RAPL counter in /sys/class
  gpus             no card in /sys/class/drm
  units.state      the state of a unit needs D-Bus: ztcl#1417 (G5)
```

## RAPL energy

The RAPL counters give the energy of the CPU package in µJ. Since Linux 5.10, only root can read `energy_uj`. When a counter exists and the read fails, `fields` gives the reason `energy_uj needs read access: a udev rule (docs/platforms/linux.md)`.

A udev rule can give a group read access to each counter at each boot. The rule below uses a group `power`. Run these commands as root:

```sh
groupadd --system power
usermod -aG power "$USER"
cat > /etc/udev/rules.d/60-dark-alley-rapl.rules <<'EOF'
# Read access to the RAPL energy counters for the group power.
ACTION=="add", SUBSYSTEM=="powercap", KERNEL=="intel-rapl:*", RUN+="/bin/chgrp power /sys%p/energy_uj", RUN+="/bin/chmod g+r /sys%p/energy_uj"
EOF
udevadm control --reload
udevadm trigger --subsystem-match=powercap --action=add
```

Log in again, so the session has the group `power`. Then `ls -l /sys/class/powercap/intel-rapl:0/energy_uj` shows the group `power` with read access, and `dark-alley fields` lists `power` with no reason for `power.energy`.

Linux 5.10 made the counters root only because a fine reading of the energy of a CPU can leak data of other processes. Give the group only to the users who need it. The rule is not checked yet on a machine with RAPL: ticket 46 checks it.

## Rights of the processes of other users

The app reads `/proc/PID/stat` of each process. The DRM fdinfo of a process of another user needs root, so the GPU use per process shows only your own processes. The app never requests root. [Safety](../guides/safety.md) has the table of the rights.

## Build, run, and bundle

```sh
ztcl run --allow clock,channels,file,event,thread --once
ztk --allow thread,event main.tcl
ztcl build
```

`ztcl build` makes `build/dark-alley`, the CLI with the capabilities of `ztcl.project`. `tools/bundle.sh` makes the archives of a release for x86-64 and for arm64 (ticket 49). `dark-alley-VERSION-x86_64-linux.tar.gz` has `dark-alley`, the CLI, and `dark-alley-gui`, the GUI with its `.desktop` file and icon. Neither needs ztcl or ztk on the machine.
