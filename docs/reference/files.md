# The files

Each folder of Dark Alley has one purpose and a `README.md` that states it. Each file has one purpose, and its name gives what it holds. A file that shows an API starts with a header: `What this shows`, `APIs`, `Platforms`, and the SPDX line for MIT. [The API map](../api-map.md) lists the files by the area of ztk or ztcl that they show.

## The layers

| Layer | Folders | Rule |
|---|---|---|
| Parsers | `core/procfs/` | Pure procs on text that a caller gives. No file, no clock, no Tk. |
| Sources | `core/source/` | Each gives the same record. Only `procfs.tcl` opens a file. |
| Core | `core/` | Records, rates, the ring, the filter, the tree, traces, the sampler, and the actions. No Tk. Only `sampler.tcl` reads the clock, and only `trace.tcl` opens a file. |
| CLI | `cli/` | Calls `core/` and `ui/model/procs.tcl`. No Tk. |
| View models | `ui/model/` | The data of each view. No Tk, no clock. |
| Renderer | `ui/tk/`, `ui/tk/views/` | Calls `ui/model/`. A view file does not call another view file. |
| Start | `main.tcl`, `ui/app.tcl` | Sources the layers and starts the GUI or the CLI. |

## The root

| File | What it holds |
|---|---|
| `main.tcl` | The start: the GUI when Tk is present, else the CLI. It sources the files of `core/` in the order of their needs. |
| `ztcl.project` | The project: the name `dark-alley`, the version, the folders of the app, the allow list, and the folder of the tests. |
| `site.fm` | The site file of Flight Manual. |
| `README.md`, `LICENSE`, `AGENTS.md`, `WRITING.md`, `PROCESS.md`, `CONTRIBUTING.md`, `DISCUSSIONS.md`, `SECURITY.md`, `CHANGELOG.md` | The repo front. |
| `.github/` | The workflows `ci.yml`, `docs.yml`, and `release.yml`, the discussion forms, and the issue config. |

## core/

| File | Layer | What it holds |
|---|---|---|
| `record.tcl` | core | The record format, its checks, and its JSON form. |
| `units.tcl` | core | The fixed units and their text. |
| `rates.tcl` | core | Rates from two records, with no clock. |
| `ring.tcl` | core | The ring of samples for pause and the timeline. |
| `filter.tcl` | core | The query language of the filter. |
| `proctree.tcl` | core | The process tree, with sort and a filter. |
| `trace.tcl` | core, host edge | Trace files of JSON lines. |
| `sampler.tcl` | core, host edge | The sampler thread, the interval, and the time `t`. |
| `actions.tcl` | core | Actions behind `--actions`, and the text of the confirm. |
| `source/fake.tcl` | source | A made-up machine of each OS. |
| `source/replay.tcl` | source | A trace, record by record. |
| `source/procfs.tcl` | source, host edge | `/proc` and `/sys` of Linux. |
| `source/sysinfo.tcl` | source | `ztcl::sysinfo`. A stub until ztcl#1413 (G1). |
| `procfs/stat.tcl` | parser | `/proc/stat`, `/proc/PID/stat`, `status`, `cmdline`, `uptime`, `loadavg`, `/etc/passwd`, and the CPU lists. |
| `procfs/meminfo.tcl` | parser | `/proc/meminfo`. |
| `procfs/diskstats.tcl` | parser | `/proc/diskstats` and `mountinfo`. |
| `procfs/netdev.tcl` | parser | `/proc/net/dev`. |
| `procfs/psi.tcl` | parser | `/proc/pressure/*`. |
| `procfs/hwmon.tcl` | parser | Sensors, the battery, and RAPL of `/sys/class`. |
| `procfs/drm.tcl` | parser | A card of `/sys/class/drm`. |
| `procfs/cgroup.tcl` | parser | The cgroup v2 tree, containers, and units. |
| `procfs/fdinfo.tcl` | parser | The DRM keys of `/proc/PID/fdinfo/FD`. |

## cli/

| File | Layer | What it holds |
|---|---|---|
| `cli.tcl` | CLI | The flags, the help text, the commands, and the table of a sample. |

## ui/

| File | Layer | What it holds |
|---|---|---|
| `app.tcl` | start | The flags of the GUI, the sampler, the ring, the session, and the render. |
| `model/session.tcl` | view model | The route, the history, pause, and step. |
| `model/history.tcl` | view model | The series of the charts, and the cell of a number or a dash with its reason. |
| `model/overview.tcl` | view model | The tiles, the top processes, and the toolbar. |
| `model/procs.tcl` | view model | The rows of the process table. The CLI uses it too. |
| `model/cpu.tcl`, `memory.tcl`, `disks.tcl`, `network.tcl`, `gpu.tcl`, `sensors.tcl` | view model | One view each. |
| `model/linux.tcl`, `macos.tcl`, `windows.tcl` | view model | One OS tab each. |
| `model/palette.tcl` | view model | The items of the palette. |
| `tk/window.tcl` | renderer | The window: the toolbar, the tiles, the body with a panedwindow, and the timeline. |
| `tk/theme.tcl` | renderer | Light, dark, and Auto from the tokens of `assets/app.css`. |
| `tk/charts.tcl` | renderer | Sparklines, meters, stacked bars, and line charts on a canvas. |
| `tk/tiles.tcl`, `nav.tcl`, `timeline.tcl`, `detail.tcl` | renderer | The parts of the window. |
| `tk/palette.tcl`, `keys.tcl` | renderer | The palette and the keys. |
| `tk/confirm.tcl` | renderer | The confirm dialog of an action. |
| `tk/states.tcl` | renderer | The designed states: waiting, paused, and source lost. |
| `tk/views/*.tcl` | renderer | One file for each view and each OS tab: `overview`, `procs`, `cpu`, `memory`, `disks`, `network`, `gpu`, `sensors`, `linux`, `macos`, and `windows`. |

## The other folders

| Folder | What it holds |
|---|---|
| `assets/` | `app.css`: the tokens and the flex layout. |
| `brand/` | `mark.svg`: the source mark. |
| `tests/` | `core/`, `model/`, `cli/`, `tk/`, `perf/`, and `data/`, and `run.tcl`. [tests/README.md](https://github.com/beetlebugorg/dark-alley/blob/main/tests/README.md) has the runners. |
| `tools/` | The scripts of the tests, the docs, and the release. |
| `docs/` | The pages of this site, and `docs/dev/` with the spec and the release checks. |

No binary file and no generated file is in git. The build makes the icons, the screenshots, the API map page, the traces, and the bundles in `build/` or `_site/`.
