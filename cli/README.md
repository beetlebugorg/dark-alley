# cli

The command line program. It uses `core/` and the processes view model `ui/model/procs.tcl`, and it has no Tk. `main.tcl` starts it when Tk is absent.

## Files

| File | Ticket | What it holds |
|---|---|---|
| `cli.tcl` | 16 | The flags, the help text, the commands `fields` and `signal`, the table of a sample, and `da::cli::main`. |

## Rules

- A command calls `core/`. It holds no rule of the record, the rates, the filter, or the actions.
- The CLI runs the source in the main thread, with no second thread.
- `--help` and `-h` exit with 0. An unknown flag prints `dark-alley: unknown flag X` and exits with 2. An error of a run exits with 1.
- `tools/help.sh` checks the help text and the exit codes.
- The tests are in `tests/cli/` and use `--source fake:OS` and `--source replay:FILE`.
- [The CLI reference](../docs/reference/cli/dark-alley.md) gives each flag with its real output.
