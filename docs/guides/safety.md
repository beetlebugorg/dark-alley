# Safety

Dark Alley is read-only by default. It changes the state of a process only when the user starts it with `--actions` and then confirms each action. It never requests root or admin rights.

## Read-only by default

With no `--actions`, the app sends no signal:

- The CLI command `signal` stops with the hint and exits with 1.
- In the GUI, the buttons of the actions in the detail pane are off, and the key `k` shows the hint next to the filter.
- The palette has no command that ends a process.

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl signal 898 TERM --source fake:linux
```

```text
dark-alley: Start with --actions to end a process.
```

## The flag --actions

`--actions` turns the actions on for one run. The signals are TERM, KILL, INT, and HUP. TERM is the default. A real source needs the capability `signal` of ztcl#1418 (G6), which ztcl 1.0.0-beta.8 does not have, so the request stops with the gap:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl signal 1234 TERM --source procfs --actions
```

```text
dark-alley: sending a signal needs the capability signal: ztcl#1418 (G6)
```

The fake source writes the signal into its log, and TERM, KILL, and INT end the made-up process at the next sample. The tests check the actions this way:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl signal 898 TERM --source fake:linux --actions
```

```text
dark-alley: sent TERM to 898
```

## The confirm

In the GUI, each action opens a dialog over a scrim. The dialog names the PID, the name, the user, the command line, and the signal. Its text comes from `da::actions::confirm` of `core/actions.tcl`:

| OS | Title | Choices |
|---|---|---|
| Linux, macOS | "Send a signal to process PID?" | "Send TERM" (the default) and "Send KILL". |
| Windows | "End process PID?" | "End process". A line of the dialog gives the fact that Windows has no TERM signal. |

Cancel and Esc send no signal. The dialog has no "do not ask again".

## No elevation

The app never requests root or admin rights, and never runs `sudo`, `powermetrics`, or a helper. Section 4 of [the spec](../dev/spec.md) sets the rule for the real signal of G6: an action on a process of another user fails with the error of the OS, and the app shows that error. The app uses no `exec` and no `cext`: both give a script the full power of the user. [Sandbox](sandbox.md) gives each capability of the app.

## The rights of each OS

What the app reads with no right, and what a user can grant for the deep numbers:

| OS | No right | A user can grant | Root or admin only |
|---|---|---|---|
| Linux | Each number of `/proc` and `/sys` of [the Linux page](../platforms/linux.md), except the ones of the next two columns. | Read access to the RAPL counters `energy_uj` through a udev rule. [Linux](../platforms/linux.md#rapl-energy) has the rule. | DRM fdinfo, open files, and I/O of the processes of other users. The names of containers. |
| macOS | The system numbers, own processes, thermal pressure, and the GPU, after ztcl#1414 (G2). | No grant. | `powermetrics`. Some fields of the processes of other users. |
| Windows | The numbers of [the Windows page](../platforms/windows.md) but temperatures and ETW, after ztcl#1415 (G3). | No grant. | ETW kernel traces. Temperatures need a driver. |

A number that needs a right shows a dash and the reason. `dark-alley fields` lists each missing field and its reason.
