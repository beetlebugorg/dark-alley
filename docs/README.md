# Dark Alley

**A system monitor in the style of `top`, and a sample app of ztk.** Dark Alley shows the processors, the memory, the processes, the disks, the network, the graphics cards, and the sensors of a machine. Each OS has a tab of its own for the things that only that OS has. Each file of the app shows one API of ztk or ztcl, and [the API map](api-map.md) lists them.

The app shows only numbers that it reads. A number that it cannot read shows a dash and the reason, such as "NVML needs ztcl#1416 (G4)". The app is read-only by default: it ends a process only when it starts with `--actions` and the user confirms the action.

## The OS tabs

Key 9 opens the tab of the OS of the source. The made-up source `fake` acts as each OS, so these pictures come from one Linux runner at the docs build.

![The Linux tab: PSI, the cgroup tree, systemd units, containers, and GPU use per process.](images/linux-os-light.png)

![The macOS tab: thermal pressure, the P and E clusters, and energy impact per process.](images/macos-os-light.png)

![The Windows tab: services, GPU engines per process, and handles.](images/windows-os-light.png)

## What works on each OS

With ztcl 1.0.0-beta.8:

| OS | What works | What waits on a gap |
|---|---|---|
| Linux | Each view and the Linux tab, from `/proc` and `/sys`. | Disk space (G1), NVIDIA (G4), the state of a systemd unit (G5), and a signal (G6). |
| macOS | The fake source and traces. | Each number of the machine (G2). |
| Windows | The fake source and traces. | Each number of the machine (G3). |
| Web | The fake source, in [Try it](try.md). | No gap. A page has no host to read. |

The platform pages give each number and its interface: [Linux](platforms/linux.md), [macOS](platforms/macos.md), and [Windows](platforms/windows.md).

## Start here

- [Install](install.md): get ztcl and ztk, clone, and run the GUI and the CLI.
- [Try it](try.md): the app in the page, on the fake source.
- [The tutorial](tutorial/01-record.md): a source and the record, rates and the ring, the CLI, and a view model of an OS tab.
- [The API map](api-map.md): one row for each area of ztk and ztcl, with its file.

## Guides

- [Sources](guides/sources.md): the seam of sources, the record, and record and replay.
- [Sandbox](guides/sandbox.md): each capability, why the app needs it, and its file.
- [Safety](guides/safety.md): read-only by default, `--actions`, the confirm, and the rights of each OS.
- [Performance](guides/performance.md): the budget, the measured numbers, and how to measure.

## Reference

- [The CLI](reference/cli/dark-alley.md): `dark-alley`, [`fields`](reference/cli/fields.md), and [`signal`](reference/cli/signal.md).
- [The record](reference/record.md): each field, its unit, and its source on each OS.
- [The files](reference/files.md): each folder and file, and its layer.

## For the developers of the app

`docs/dev/` holds the development documents. [The spec](dev/spec.md) is the approved design, and section 12 lists the 52 tickets. [The release checks](dev/release-checks.md) are the hand checks of each release.

The pages of this folder are the site. Flight Manual builds it from `site.fm` with `flight-manual build -strict`. The docs build makes `api-map.md` and the pictures of `images/`, and they stay out of git. Each command on a page is one that ran, with its real output.
