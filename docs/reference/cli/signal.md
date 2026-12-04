# dark-alley signal

Send a signal to a process. The command needs `--actions`, as each action of the app does. [Safety](../../guides/safety.md) gives the rules.

```text
usage: dark-alley signal PID [TERM|KILL|INT|HUP] [--source S] --actions
```

| Word or flag | Default | What it does |
|---|---|---|
| `PID` | | The process. It must be a whole number above 0. |
| `TERM`, `KILL`, `INT`, `HUP` | `TERM` | The signal. A lower-case name works too. |
| `--source S` | `auto` | The source that sends the signal. |
| `--actions` | | Allows the action. With no `--actions`, the command stops with the hint. |

## The real source and the fake source

A real source needs the capability `signal` of ztcl#1418 (G6), which ztcl 1.0.0-beta.8 does not have. The command stops with the gap:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl signal 1234 TERM --source procfs --actions
```

```text
dark-alley: sending a signal needs the capability signal: ztcl#1418 (G6)
```

The fake source writes the signal into its log, and TERM, KILL, and INT end the made-up process at its next sample:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl signal 898 TERM --source fake:linux --actions
```

```text
dark-alley: sent TERM to 898
```

## Errors

| Command | Output |
|---|---|
| `signal 898 TERM --source fake:linux` | `dark-alley: Start with --actions to end a process.` |
| `signal 898 USR1 --source fake:linux --actions` | `dark-alley: unknown signal "USR1": use TERM, KILL, INT, HUP` |
| `signal 99999 KILL --source fake:windows --actions` | `dark-alley: no such process: 99999` |
| `signal --actions` | `dark-alley: signal needs a PID` and `Try dark-alley --help.` |

## Exit status

0 when the source sent the signal. 1 when the actions are off, the signal or the PID is bad, or the source cannot send it. 2 for a missing PID or a bad flag.
