# macOS

macOS has no `/proc`, so the files of the host give no system number there. ztcl 1.0.0-beta.8 has no command that lists the processes, reads a counter, or reads a sensor on macOS. Each number of the machine waits on `ztcl::sysinfo` on macOS: ztcl#1414 (G2), on top of ztcl#1413 (G1). Until then, the app runs on macOS with the made-up source and with traces.

## Run

The GUI and the CLI run on macOS with `--source fake:macos`, `--source fake:linux`, or `--source replay:FILE`:

```sh
ztk --allow thread,event main.tcl --source fake:macos
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:macos --rows 3
```

```text
dark-alley  harbor  macos Darwin 24.1.0 (fake)  up 4d 02:00  load 2.76 2.78 2.71
CPU    25.6%  user 18.4%  system 5.6%  iowait 0.2%  10 cores
Mem   5.79 GiB used of 16.00 GiB  avail 10.21 GiB  cache 4.59 GiB  swap 143 MiB of 2.00 GiB  compressed 711 MiB
Disk  read 5.0 MiB/s  write 557 KiB/s
Net   in 1.4 MiB/s  out 245 KiB/s
GPU   gpu0 11% busy  964 MiB
Temp  P cluster 87 °C  E cluster 81 °C  Battery 32 °C

    PID USER       S   CPU%       MEM  THR      TIME+  NAME
    248 kit        R   81.2   421 MiB    6    3:10.73  browser
    629 kit        R   62.7   301 MiB    1   15:09.66  build-worker
    280 kit        R   62.3   210 MiB    3    0:49.29  browser
160 of 160 processes
```

The outputs on this page come from a Linux machine: the fake source gives the same records on each OS. A run on a Mac is a hand check of each release (ticket 51).

With `--source auto`, the app finds no source for a Mac, and it stops with a message that names the gap and the sources `fake` and `replay:FILE`.

## The macOS tab

The tab shows the P and E cores, the energy impact of each process, thermal pressure (nominal, fair, serious, or critical), and the GPU busy. The fake source fills it on each OS.

## The numbers, after G2

| Number | Interface | Right |
|---|---|---|
| CPU per core | `host_processor_info` | none |
| E and P cores | `sysctl hw.nperflevels`, `hw.perflevel0.logicalcpu`, `hw.perflevel1.logicalcpu` | none |
| Memory, swap, compression | `host_statistics64` (`HOST_VM_INFO64`), `sysctl vm.swapusage` | none |
| Process list | `proc_listallpids`, `proc_pidinfo` (`PROC_PIDTBSDINFO`, `PROC_PIDTASKINFO`) | none for own processes. Some fields of a process of another user need root. |
| Energy impact, disk I/O of a process | `proc_pid_rusage` (`RUSAGE_INFO_V4`: `ri_billed_energy`, `ri_diskio_bytesread`) | as above |
| Disks | IOKit `IOBlockStorageDriver` "Statistics", `statfs` | none |
| Network per interface | `getifaddrs` with `if_data` | none |
| Thermal pressure | `notify_get_state` of `com.apple.system.thermalpressurelevel` | none |
| Temperatures | Apple silicon: the HID sensors of `IOHIDEventSystemClient`, a private API. Intel: the SMC through IOKit. | none, but a private API can change in each release of macOS (decision D5) |
| GPU busy and memory | IOKit `IOAccelerator` "PerformanceStatistics" | none |
| Battery | IOKit `IOPSCopyPowerSourcesInfo` | none |
| Power of each part | `powermetrics` | root. The app never runs it. |
| launchd jobs | `launchctl` | no public API for a list. Out of version 1. |
| Signal, renice | `kill(2)`, `setpriority(2)` | own processes, after ztcl#1418 (G6) |

The fake source of macOS gives the missing fields of a Mac:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl fields --source fake:macos
```

```text
Missing, and why:
  os_extra.launchd no public API lists the launchd jobs
  power.energy     the power of each part needs powermetrics, which needs root
```

The output above is the last part of the output of `fields`.

## Why no stopgap with exec

`ps`, `vm_stat`, and `top` of macOS give most of these numbers today through `exec`. A program of `exec` runs with the full power of the user, outside each limit of ztcl, and the app is a sample of the sandbox. So the app waits on G2 (decision D3 of the spec). [Sandbox](../guides/sandbox.md) has the reasons.

## Bundle

`tools/bundle.sh` makes the archives of macOS on a Mac (ticket 49). `dark-alley-VERSION-aarch64-macos-app.tar.gz` has `Dark Alley.app`, and `dark-alley-VERSION-aarch64-macos.tar.gz` has `dark-alley`, the CLI. With no source for macOS yet, the `.app` opens with a card that names the gap.

## Open the app the first time

The `.app` has an ad hoc signature and is not notarized yet (ztk#954). A copy that a browser downloads gets the quarantine mark, and the Finder then refuses to open it, with a dialog about a developer that it cannot verify. To open it:

- Open the app one time, then click **Open Anyway** in **System Settings**, **Privacy & Security**.
- Or remove the quarantine mark in Terminal:

```sh
xattr -d com.apple.quarantine "Dark Alley.app"
```
