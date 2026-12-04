# tests

The tests of the app. The layout follows the layers, and each kind of test has its runner.

## Folders

| Path | Tickets | Runner | What it holds |
|---|---|---|---|
| `core/*.test` | 3 to 15 | `ztcl test` | The record, the units, the rates, the ring, the filter, the tree, the sources, the parsers, traces, the sampler, and the actions. |
| `model/*.test` | 18 to 24 | `ztcl test` | The view models. |
| `cli/*.test` | 16 | `ztcl test` | The commands, the flags, and the exit codes, with `--source fake:OS` and `--source replay:FILE`. |
| `tk/run.tcl` | 38 | `ztk --headless` | The flows of the GUI: sort, filter, tree, drill-down, palette, pause and step, theme, the confirm, and each OS tab. |
| `perf/` | 39 | `tools/perf.sh` | The performance checks of section 5 of the spec. |
| `data/proc/` | 8 to 12 | the tests that need it | A small tree of `proc/`, `sys/`, and `etc/` that a person writes, for the parsers and the procfs source. |
| `data/powercap/` | 10 | `hwmon.test` | The RAPL folders of the tree. Linux names them `intel-rapl:0`, and a path of Windows has no `:`, so git has them as `intel-rapl_0`. A test copies them into a temporary tree with the names of Linux. |
| `run.tcl` | 16 | `ztcl --allow file,channels,clock,event --tclsh tests/run.tcl FILE` | Runs one `.test` file with capabilities, so the tests that skip under `ztcl test` run too. |

`tools/test.sh` runs each test that the host can run: `ztcl test` with no capability, `run.tcl` with capabilities, and `tk/run.tcl` when `ztk` is on the PATH.

## Rules

- A test with no capability uses no clock, no file, and no random. A test that needs a capability skips under `ztcl test`, and `run.tcl` runs it.
- A test of `core/procfs/` gives the parser the text of a fixture. A test of `core/source/procfs.tcl` opens the source with `-root tests/data/proc`, then reads the real `/proc` on Linux.
- Each name in a fixture is made up. No fixture is a copy of a real machine, and no trace of a real machine goes into git.
- A fixture has odd names, such as a process name with spaces and parentheses, and text outside ASCII.
- A test of the Tk UI uses the fake source with `--freeze N`, so it has no thread and no clock.
- A test leaves no output in git. Screenshots and build output go to `build/` or `_site/`.
