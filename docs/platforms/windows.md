# Windows

Windows has no `/proc`, so the files of the host give no system number there. The capability `registry` of ztcl reads the name of the processor and no number that moves. ztcl 1.0.0-beta.8 has no command that lists the processes or reads a performance counter on Windows. Each number of the machine waits on `ztcl::sysinfo` on Windows: ztcl#1415 (G3), on top of ztcl#1413 (G1). Until then, the app runs on Windows with the made-up source and with traces.

## Run

The GUI and the CLI run on Windows with `--source fake:windows`, `--source fake:linux`, or `--source replay:FILE`:

```sh
ztk --allow thread,event main.tcl --source fake:windows
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:windows --rows 3
```

```text
dark-alley  QUAY  windows 10.0.26100 (fake)  up 4d 02:00  load -  Windows has no load average
CPU    24.8%  user 17.9%  system 5.5%  iowait 0.2%  8 cores
Mem   5.75 GiB used of 16.00 GiB  avail 10.25 GiB  cache 4.61 GiB  swap 287 MiB of 4.00 GiB
Disk  read 349 KiB/s  write 283 KiB/s
Net   in 1.4 MiB/s  out 201 KiB/s
GPU   gpu0 17% busy  1.82 GiB of 12.00 GiB
Temp  -  Windows has no public API for sensors with no driver

    PID USER       S   CPU%       MEM  THR      TIME+  NAME
    582 kit        R   92.1   300 MiB    1   18:44.94  build-worker.exe
    232 kit        S    5.5   421 MiB    6    2:37.68  browser.exe
    553 kit        S    5.5    91 MiB    2    1:00.64  indexer.exe
160 of 160 processes
```

The outputs on this page come from a Linux machine: the fake source gives the same records on each OS. A run on Windows is a hand check of each release (ticket 52).

With `--source auto`, the app finds no source for a Windows machine, and it stops with a message that names the gap and the sources `fake` and `replay:FILE`.

## The Windows tab

The tab shows the services with their state, their start mode, and their process. It shows the GPU engines (3D, Copy, VideoDecode, VideoEncode, and Compute) of each process, as Task Manager shows them, and the handles of each process. The fake source fills it on each OS.

## The numbers, after G3

| Number | Interface | Right |
|---|---|---|
| Process list, CPU time, memory, threads, handles | `NtQuerySystemInformation(SystemProcessInformation)`: all processes in one call | none |
| Process user, command line | `OpenProcess` with `PROCESS_QUERY_LIMITED_INFORMATION` | none for own processes. `OpenProcess` fails on some system processes. |
| Process I/O | `GetProcessIoCounters` | as above |
| CPU per core, disks, network | PDH: `\Processor Information(*)\% Processor Utility`, `\PhysicalDisk(*)\*`, `\Network Interface(*)\*` | none |
| Memory | `GlobalMemoryStatusEx`, `GetPerformanceInfo` | none |
| Disk space | `GetDiskFreeSpaceExW` | none |
| GPU busy per engine and per process | PDH `\GPU Engine(*)\Utilization Percentage`, `\GPU Process Memory(*)\*` | none |
| NVIDIA details | NVML (`nvml.dll`) | none, after ztcl#1416 (G4) |
| Services | `OpenSCManagerW`, `EnumServicesStatusExW` | none for a read |
| Temperatures | No public API with no driver. WMI `MSAcpi_ThermalZoneTemperature` needs admin and gives no value on many machines. | out of version 1 |
| ETW traces (network and disk per process) | kernel providers | admin. Out of version 1. |
| End a process, priority | `TerminateProcess`, `SetPriorityClass` | own processes, after ztcl#1418 (G6) |

The fake source of Windows gives the missing fields of a Windows machine:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl fields --source fake:windows
```

```text
Missing, and why:
  sensors          Windows has no public API for sensors with no driver
  cpu.load         Windows has no load average
  power.energy     no energy counter with no driver
  power.battery    no battery
```

The output above is the last part of the output of `fields`.

## End process

Windows has no TERM signal. The title of the confirm dialog is "End process PID?", a line of the dialog gives the reason, and its one choice is KILL, with the label "End process". [Safety](../guides/safety.md) has the dialog of each OS.

## Bundle

`tools/bundle.sh` makes the archive of Windows on Windows (ticket 49). `dark-alley-VERSION-x86_64-windows.zip` has `dark-alley.exe`, the GUI with no console window, and `dark-alley-cli.exe`, the CLI.
