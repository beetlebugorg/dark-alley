# ui

The graphical app. This folder holds the start of the GUI, the view models, and the Tk renderer. A view model gives the data of a view with no Tk, and the renderer draws it.

## Files and folders

| Path | Ticket | What it holds |
|---|---|---|
| `app.tcl` | 27 | The start of the GUI: the flags, the sampler thread, the ring, the session, and a render with `after idle`. |
| `model/` | 18 to 24 | The view models: pure Tcl, with no Tk and no clock. |
| `tk/` | 25 to 37 | The Tk renderer: the window, the tiles, the nav, the timeline, the palette, the confirm, the charts, the theme, and one file for each view in `tk/views/`. |

The files of `model/`:

| File | Ticket | What it holds |
|---|---|---|
| `session.tcl` | 18 | The session as a value: the route of crumbs, back and forward, pause, and step. |
| `history.tcl` | 19 | The series of the charts from the ring, and the cell of a number or a dash with its reason. |
| `overview.tcl` | 19 | The six summary tiles, the top processes, and the toolbar. |
| `cpu.tcl` | 19 | Each core, the P and E groups, the frequency, and the load. |
| `procs.tcl` | 20 | The rows of the process table: sort, filter, tree, and the window of rows on the screen. |
| `memory.tcl` | 21 | The parts of the memory and the top users. |
| `disks.tcl` | 21 | The I/O of each disk and the space of each mount. |
| `network.tcl` | 21 | The bytes and the packets of each interface. |
| `gpu.tcl` | 22 | Each GPU, its engines, and its processes. |
| `sensors.tcl` | 22 | Temperatures, fans, power, the battery, and energy. |
| `linux.tcl` | 23 | The Linux tab: PSI, cgroups, containers, units, and GPU use per process. |
| `macos.tcl` | 23 | The macOS tab: thermal pressure, the P and E clusters, and energy impact. |
| `windows.tcl` | 23 | The Windows tab: services, GPU engines per process, and handles. |
| `palette.tcl` | 24 | The palette as a model: a fuzzy find over processes, views, groups, units, services, and commands. |

The files of `tk/`: `theme.tcl` (25), `charts.tcl` (26), `window.tcl`, `tiles.tcl`, `nav.tcl`, `timeline.tcl` (27), `detail.tcl` (27), `confirm.tcl` (29), `palette.tcl` and `keys.tcl` (36), and `states.tcl` (37). `tk/views/` has `overview.tcl`, `procs.tcl`, `cpu.tcl`, `memory.tcl`, `disks.tcl`, `network.tcl`, `gpu.tcl`, `sensors.tcl`, `linux.tcl`, `macos.tcl`, and `windows.tcl` (28 to 35).

## The layers

The rules of section 3.8 of the spec:

1. `model/` calls no Tk command and reads no clock. The sampler gives the time.
2. `tk/` calls `model/`. A view file does not call another view file.
3. The colors come from `assets/app.css` through `tk/theme.tcl`.
4. Each file that shows an API starts with the header `What this shows`, `APIs`, `Platforms`, and the SPDX line for MIT.

## Rules

- A number that the source cannot read shows a dash and the reason of `missing`.
- With no `--actions`, the buttons of the actions are off and show the hint of `core/actions.tcl`. The palette has no command that ends a process.
- The tests of `model/` are in `tests/model/` and run with `ztcl test`. The tests of `tk/` run headless with `ztk --headless` through `tests/tk/run.tcl`.
- The header of `app.tcl` lists the flags of the GUI.
