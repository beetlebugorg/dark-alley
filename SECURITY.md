# Security

## Report a problem

Report a security problem in private, with [a new security advisory](https://github.com/beetlebugorg/dark-alley/security/advisories/new). Do not use a Discussion, an issue, or a pull request for it. Give the commit of Dark Alley, the versions of ztcl and ztk, the OS, the GUI or the CLI, the source, and the steps.

The project answers in the advisory. It gives no dates.

A problem of ztcl or ztk itself, such as a capability, a limit, or the sandbox of a thread, goes to the advisories of [ztcl](https://github.com/beetlebugorg/ztcl/security/advisories/new) or [ztk](https://github.com/beetlebugorg/ztk/security/advisories/new).

## What Dark Alley can reach

Dark Alley is a local system monitor. It reads the numbers of the host and shows them. It is read-only by default. Section 4 of [the spec](docs/dev/spec.md) has the safety rules, and [the safety guide](docs/guides/safety.md) explains them.

`ztcl.project` lists the capabilities of the app: `file`, `channels`, `thread`, `event`, and `clock`. [The sandbox guide](docs/guides/sandbox.md) gives the reason and the file of each one. The app uses no `exec`, `cext`, `socket`, `env`, `launch`, `interp`, or `random`.

- `file` and `channels` read `/proc` and `/sys` on Linux, and the trace file of `--record` and `replay:FILE`. `file` gives write access too, until ztcl#1419 (G7) gives a read-only form.
- The app never requests root or admin rights, and never runs `sudo` or a helper.
- An action on a process needs the flag `--actions` and a confirm for each action. With ztcl 1.0.0-beta.8, the real signal waits on the capability `signal` of ztcl#1418 (G6). The fake source writes the signal into its log.
- A trace of a real machine has the process names and the command lines of the user. `--record` writes it only to the path that the user gives.

## In scope

- A read or a write outside `/proc`, `/sys`, and the trace path that the user gave.
- A signal to a process with no `--actions`, or with no confirm in the GUI.
- A palette command or a key that ends a process with the actions off.
- Text from a process name, a command line, a unit name, or a trace that runs as code.
- A crash or a hang on a hostile trace file or a hostile file of `/proc`. The limits of ztcl must stop it.

## Out of scope

- A fault of ztcl, ztk, or the kernel. Report it to the project of that part.
- A number that the OS shows to each user, such as the process list of `/proc`. Dark Alley shows what the user can read.
- A trace file that the user chooses to share.
