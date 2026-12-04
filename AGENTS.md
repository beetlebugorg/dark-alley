# Agent instructions

Dark Alley is a system monitor sample app of ztk, in the style of `top`. One Tcl code base gives a GUI and a command line program, and each file shows one API of ztk or ztcl. The program is `dark-alley`. The approved design is [docs/dev/spec.md](docs/dev/spec.md). Read the section of your ticket before you change code.

Read [WRITING.md](WRITING.md) before you write comments, commits, or PRs. Read [PROCESS.md](PROCESS.md) for the work model. An agent that reports a bug or asks for a feature in a GitHub Discussion follows [DISCUSSIONS.md](DISCUSSIONS.md).

## Commands

Use ztcl 1.0.0-beta.8 and ztk 1.0.0-beta.8, or later.

| Command | What it does |
|---|---|
| `ztcl test` | Runs the tests of `tests/` with no capability. A test that needs a capability skips. |
| `tools/test.sh` | Runs each test that the host can run: `ztcl test`, the tests again with capabilities, and the Tk UI tests when `ztk` is on the PATH. |
| `ztcl build` | Builds `build/dark-alley` from `ztcl.project`. The folder is not in git. |
| `tools/help.sh build/dark-alley` | Checks the help text and the exit codes of the built program. |
| `ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --once` | Runs the CLI on the made-up source. |
| `ztk --headless --scale 1 --exit-after-frames 3 --screenshot OUT.png main.tcl --source fake:linux --freeze 8 --view procs` | Draws the GUI with no window and writes one PNG. |

## Rules

1. Run the tests of the files that you change while you work, and `ztcl test` before each commit. The tests must pass.
2. `core/` and `ui/model/` call no Tk command and use no random. Only `core/sampler.tcl` reads the clock. Only `core/source/procfs.tcl` and `core/trace.tcl` open a file.
3. `core/procfs/` parses text that a caller gives. It opens no file.
4. A capability enters `allow` of `ztcl.project` only with the feature that needs it. Section 4 of the spec gives the reason for each capability. The app uses no `exec` and no `cext`.
5. The app shows only numbers that it reads. A number that a source cannot read is absent from the record, and `missing` gives the reason in one line. The app makes up no number outside the fake source.
6. The app is read-only by default. An action on a process needs `--actions` and a confirm for each action.
7. No binary file and no generated file goes into git: no PNG, no trace of a real machine, no API map page. `brand/mark.svg` is source text. A trace of a real machine has the process names of a person.
8. Each file that shows an API starts with a header that gives `What this shows`, `APIs`, `Platforms`, and the SPDX line for MIT.
9. A stub has a comment that marks it as a stub and names the gap or the ticket that replaces it.
10. A test uses made-up names. The fixtures in `tests/data/` are small text files that a person writes.
11. The name of a proc gives what the proc returns.
12. Each folder has one purpose and a `README.md` that states its purpose, its files, and its rules.
13. Add no dependency. Copy no code from a project with a copyleft license.

## Commits and merges

- Follow the commit rules in WRITING.md.
- Add no attribution lines, co-author lines, or session links.
- Merge by rebase only. Delete the branch at the merge.
