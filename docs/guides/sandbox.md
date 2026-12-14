# Sandbox

A ztcl script gets no host access by default. A capability turns on one kind of access, such as the files of the host or the clock. `allow` of `ztcl.project` lists the capabilities of the app, and this page gives the reason and the file of each one.

## The capabilities of the app

`ztcl.project` has:

```text title="ztcl.project"
allow    {file channels thread event clock}
```

| Capability | Why | Files | Until |
|---|---|---|---|
| `file` | `glob` and `file exists` of `/proc` and `/sys` on Linux, and the path of a trace. | `core/source/procfs.tcl`, `core/trace.tcl` | `file` gives write access too. ztcl#1419 (G7) gives a read-only form for a list of host folders. |
| `channels` | `open`, `seek`, `gets`, and `read` of the files of `/proc` and `/sys`, and of a trace. `source` of the files of the app. | `core/source/procfs.tcl`, `core/trace.tcl`, `main.tcl` | |
| `thread` | The sampler thread of the GUI, with a memory limit of 256 MiB. | `core/sampler.tcl` | |
| `event` | `after` for the interval of the sampler, the render with `after idle`, and the timer of a hint. | `core/sampler.tcl`, `cli/cli.tcl`, `ui/app.tcl` | |
| `clock` | The time `t` of a sample. | `core/sampler.tcl` | |

Two capabilities come later, each with its gap:

| Capability | Why | File | After |
|---|---|---|---|
| `sysinfo` | The module `ztcl::sysinfo`: the numbers of the host in native code, read only. | `core/source/sysinfo.tcl` | ztcl#1413 (G1) |
| `signal` | Send a signal to a process. | `core/actions.tcl` | ztcl#1418 (G6) |

The program holds `signal` in its list, so the flag `--actions` is a rule of the app on top of the capability. ztcl#1127 is the better form later: a script requests its capabilities, and the program puts the question to the user.

## What each program needs

The CLI needs `file`, `channels`, `clock`, and `event`. With no `clock`, a run stops at the first sample:

```sh
ztcl --allow file,channels --tclsh main.tcl --source fake:linux
```

```text
dark-alley: invalid command name "clock"
```

The GUI needs `thread` and `event` on top of these. ztk gives `file`, `channels`, and `clock` with no flag, so the GUI starts with:

```sh
ztk --allow thread,event main.tcl
```

With no `thread`, the sampler runs in the UI thread. `--freeze N` reads N samples at the start with no thread, so the tests and the screenshots run with no flag.

`ztcl build` and `ztcl run` read the list of `ztcl.project`, so `build/dark-alley` has the five capabilities and no other.

## What the app does not use

| Capability | Why the app leaves it off |
|---|---|
| `exec` | A program of `exec` runs outside the root folder and outside each limit, with the full power of the user. `ps`, `vm_stat`, and `typeperf` give the numbers of macOS and Windows today, and the app still waits on G2 and G3 (decision D3 of the spec). |
| `cext` | A C package loads with the rights of the process. It is not sandboxed. |
| `socket` | The app reads no network. |
| `env` | The app reads no environment variable. |
| `launch` | The app opens no other program. |
| `interp` | The app makes no child interpreter. |
| `random` | The fake source has a linear congruential generator, so the same seed gives the same records. |

## What a user grants

Each capability is a right of the script. The OS has rights of its own. The app never requests root or admin rights. [Safety](safety.md) has the table of the rights of each OS, and [Linux](../platforms/linux.md) has the udev rule that gives a group read access to the energy counters of RAPL.
