# Dark Alley

**A system monitor in the style of `top`, and a sample app of [ztk](https://github.com/beetlebugorg/ztk).** Dark Alley shows the processors, the memory, the processes, the disks, the network, the graphics cards, and the sensors of a machine, in a GUI and in a command line program. Each OS has a tab of its own for the things that only that OS has, and each file shows one API of ztk or ztcl.

**API map:** <https://beetlebug.org/dark-alley/api-map/> (ticket 44 makes it at the docs build)

**Docs:** <https://beetlebug.org/dark-alley/> (the source of the site is in [docs/](docs/README.md))

## Install

Install [ztcl](https://github.com/beetlebugorg/ztcl) and [ztk](https://github.com/beetlebugorg/ztk) 1.0.0-beta.8 or later, then clone this repository:

```sh
git clone https://github.com/beetlebugorg/dark-alley
cd dark-alley
```

`ztcl` runs the CLI and the tests. `ztk` runs the GUI. [Install](docs/install.md) has the details.

## Example

The CLI prints one sample, as `top -b -n 1` does. The source `fake:linux` makes up a Linux machine, so the output is the same on each computer:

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

With no `--source`, the CLI reads `/proc` and `/sys` on Linux. The GUI draws the same source with no window:

```sh
ztk --headless --scale 1 --exit-after-frames 3 --screenshot procs.png main.tcl --source fake:linux --freeze 8 --view procs
```

## What works today

With ztcl 1.0.0-beta.8, Linux has each view and the Linux tab from `/proc` and `/sys`. Disk space, NVIDIA, the state of a systemd unit, and a signal to a real process wait on new APIs of ztcl. macOS and Windows have the fake source and traces until `ztcl::sysinfo` reads them. Each missing number shows a dash and the reason, and `dark-alley fields` lists them. The macOS app of a release is not notarized yet: [macOS](docs/platforms/macos.md#open-the-app-the-first-time) says how to open it the first time. Section 11 of [the spec](docs/dev/spec.md) gives the gaps and their issues:

| Gap | Issue | What it adds |
|---|---|---|
| G1 | ztcl#1413 | `ztcl::sysinfo` and its Linux backend, with disk space. |
| G2 | ztcl#1414 | `ztcl::sysinfo` on macOS. |
| G3 | ztcl#1415 | `ztcl::sysinfo` on Windows. |
| G4 | ztcl#1416 | NVIDIA GPUs through NVML. |
| G5 | ztcl#1417 | The state of systemd units over D-Bus. |
| G6 | ztcl#1418 | The capability `signal`: end a process. |

## Documentation

- [docs/](docs/README.md): the site: install, the tutorial, the guides, the platform pages, and the reference.
- [docs/dev/spec.md](docs/dev/spec.md): the approved design and the 52 tickets.
- A README in each folder gives its purpose, its files, and its rules.

## Contributing

A contribution starts with an [issue](https://github.com/beetlebugorg/dark-alley/issues/new/choose) of a form: a bug with the steps that show it, or an idea with the use that you have for it. An AI agent of the project does the work of an issue that the owner approves. Do not open a pull request yourself. [CONTRIBUTING.md](CONTRIBUTING.md) has the steps, and [ISSUES.md](ISSUES.md) has what an issue of a bug, an idea, or a question must give.

## Contact

Write to [opensource@beetlebug.org](mailto:opensource@beetlebug.org) about Dark Alley. Open an [issue](https://github.com/beetlebugorg/dark-alley/issues/new/choose) for a bug, a request, or a question, and report a security problem as [SECURITY.md](SECURITY.md) says.

## License

MIT. See [LICENSE](LICENSE).
