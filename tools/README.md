# tools

The scripts of the build, the tests, the docs, and the release. A script runs from the root of the repository and writes its output to `build/` or `_site/`, which git ignores.

## Files

| File | Ticket | What it does |
|---|---|---|
| `test.sh` | 16, 38 | Runs each test that the host can run: `ztcl test` with no capability, each `.test` file again with capabilities through `tests/run.tcl`, and the Tk UI tests when `ztk` is on the PATH. |
| `help.sh` | 16 | Checks `--help`, `-h`, `--version`, and the unknown flag of the built program: `tools/help.sh build/dark-alley`. |
| `shots.tcl` | 40 | Makes the screenshots of the docs: each view and the OS tab, light and dark, in `build/shots/OS-VIEW-THEME.png`. `ui/app.tcl` sources it through `--test`. |
| `perf.sh` | 39 | Starts 2,000 `sleep` processes, runs the app, and prints its own CPU, its RSS, the time of a sample, and the frame p99. `--sample` times a sample only. |
| `apimap.tcl` | 44 | Makes `docs/api-map.md` from the headers of the files at the docs build. `--check` checks that each area of `api-areas.txt` has a file. |
| `api-areas.txt` | 44 | Lists the API areas of section 10 of the spec that must have a file. |
| `bundle.sh` | 49 | Makes the release archives of one target in `dist/`: the CLI and the GUI for Linux and Windows, the CLI and the `.app` for macOS. `bundle.sh wasm` makes the web build, with the `ztk.wasm` of `ZTK_WASM`. |
| `icon.tcl` | 41 | Makes `build/icon.png`, the icon of 1024 x 1024 pixels, from `brand/mark.svg`. `icon.tcl 256` makes `build/icon-256.png` for Windows. |

## Rules

- A script uses `ztcl` and `ztk` from the PATH.
- No script writes into git. The icons, the screenshots, the API map page, the traces, and the bundles are build output.
- A script that needs a Mac or Windows stops on another host with a message that names the OS.
- A shell script starts with `#!/bin/sh` and `set -eu`, and runs in Git Bash on Windows.
- A script that shows an API starts with the header `What this shows`, `APIs`, `Platforms`, and the SPDX line for MIT.
