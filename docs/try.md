# Try it

This page runs Dark Alley in the browser, with the web build of ztk and the made-up source `fake`. A page has no `/proc` to read, so each number on this page comes from the seed of the fake source. The docs build makes the web build with `tools/bundle.sh wasm`, from the `ztk.wasm` of ztk. The release of ztk 1.0.0-beta.8 has no `ztk.wasm` ([ztk#760](https://github.com/beetlebugorg/ztk/issues/760)), so until a release has one, this page has no app and the commands below run the same app on your computer.

## The keys

| Key | What it does |
|---|---|
| 1 to 9 | Opens a view: overview, processes, CPU, memory, disks, network, GPU, sensors, and the OS tab. |
| Ctrl K (⌘K on macOS) | Opens the palette. It finds a process by name or PID, a view, a cgroup, a unit, a service, or a command. |
| P, space | Pauses or resumes the view. The sampler runs on. |
| `[` and `]` | Moves the view one sample older or newer in the timeline. |
| `/` | Puts the focus in the filter of the processes, such as `cpu>5` or `user:kit`. |
| `t` | Turns the tree mode of the processes on or off. |
| T | Selects the next theme: Auto, Light, or Dark. |
| Up, Down, Return | Moves the selection and opens the selected process. |
| Esc, Backspace | Goes up one level, or back in the history. |
| `k` | Ends the selected process after a confirm. With no `--actions`, the app shows a hint next to the filter and sends no signal. |

## The same app on your computer

The GUI with the same source, in a window:

```sh
ztk --allow thread,event main.tcl --source fake:linux
```

`fake:macos` and `fake:windows` show the tab of macOS and of Windows. The CLI prints the same machine as text:

```sh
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

[Install](install.md) has the steps to get ztcl and ztk.
