# Sources

A source gives the numbers of a machine as records. Each source gives the same record, so the made-up source, a recorded trace, the `/proc` reader, and the module `ztcl::sysinfo` are interchangeable. This line between the sources and the rest of the app is the seam. The tests, the screenshots, and [Try it](../try.md) use the made-up source and traces.

## The four procs

A source is a namespace in `core/source/` with four procs:

| Proc | Returns |
|---|---|
| `open ?OPTIONS?` | A handle. |
| `fields HANDLE` | `{present {FIELD ...} missing {FIELD REASON ...}}`: the fields that the source gives, and the reason of each missing field. |
| `sample HANDLE` | One record. |
| `close HANDLE` | The empty string. |

The sources of version 0.1.0:

| Source | File | Where | Options of `open` |
|---|---|---|---|
| `fake` | `core/source/fake.tcl` | Each OS, the web, and the tests. | `-os linux\|macos\|windows`, `-seed N`, `-procs N`, `-interval MS`, `-host NAME` |
| `replay` | `core/source/replay.tcl` | Each OS. | `-file PATH`, `-loop 0\|1` |
| `procfs` | `core/source/procfs.tcl` | Linux. | `-root DIR`, `-gpu 0\|1`, `-interval MS`, `-detail {PID ...}` |
| `sysinfo` | `core/source/sysinfo.tcl` | Each OS, after ztcl#1413 (G1), ztcl#1414 (G2), and ztcl#1415 (G3). | A stub today: `open` gives an error that names G1. |

The fake source makes up one machine from a seed. The same seed gives the same records. Its time is virtual: sample N has `t` = N times the interval. The fake source also has `signal`, which writes a signal into a log, so a test can check an action with no real process.

## The flag --source

The CLI and the GUI take the same flag:

| Value | Source |
|---|---|
| `auto` | The default. `sysinfo` when ztcl has `ztcl::sysinfo`, else `procfs` on Linux. Else an error that names the gap. |
| `procfs` | `/proc` and `/sys` of Linux. |
| `sysinfo` | The module `ztcl::sysinfo` (G1). |
| `fake` | A made-up machine of the host OS. |
| `fake:linux`, `fake:macos`, `fake:windows` | A made-up machine of that OS. |
| `replay:FILE` | A trace that `--record` wrote. |

## The record

A record is a Tcl dict. Each field and its unit are in [the reference of the record](../reference/record.md). The rules:

1. A counter stays raw and grows: CPU time in ns, bytes, energy in uJ. `core/rates.tcl` turns two records into rates, so a trace replays with the same rates, and a test checks the rates with no clock.
2. The units are fixed: ns, bytes, milli-degrees C, mW, uJ, MHz. `core/units.tcl` formats them.
3. `procs` is a table: one list of columns and one list for each row.
4. A process has the key `{pid start}`, so a reused PID is a new process.
5. A field that a source cannot read is absent, and `missing` gives the reason in one line.

## A source on a folder of fixtures

`-root` points the procfs source to a folder with `proc/`, `sys/`, and `etc/`. The tests use the small tree of `tests/data/proc/`. Save this as `fixture.tcl` in the root of the repository:

```tcl
foreach f {core/units.tcl core/record.tcl core/source/procfs.tcl} { source $f }

set h [da::source::procfs::open {-root tests/data/proc}]
set r [da::source::procfs::sample $h]
da::source::procfs::close $h

set cols [dict get $r procs cols]
foreach row [dict get $r procs rows] {
    puts [format "%5s  %s" [lindex $row [lsearch $cols pid]] [lindex $row [lsearch $cols name]]]
}
puts "fs: [dict get $r missing fs]"
```

The source reads files, so it needs `file` and `channels`:

```sh
ztcl --allow file,channels --tclsh fixture.tcl
```

```text
    1  systemd
    2  kthreadd
  412  a b) (c
  523  café-ü
  600  db-server
  601  web-server
  650  net-manager
  700  render-app
  701  video-tool
fs: disk space needs statvfs: ztcl#1413 (G1)
```

The names with a space, a parenthesis, and text outside ASCII are in the fixture on purpose. The parser of `/proc/PID/stat` finds the name between the first `(` and the last `)`.

## Record and replay

`--record FILE` writes each record of a run to a trace: a text file with one record on each line, in JSON. `--source replay:FILE` reads it again, with the time of each record, so the rates of a replay are the rates of the run that wrote it:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --count 3 --record trace.jsonl
ztcl --allow file,channels,clock,event --tclsh main.tcl --source replay:trace.jsonl --count 3
```

The second command prints the same three samples as the first. A run of `--count 3` writes four records: the first sample gives the counters before the first rates. At the end of the trace, the replay source gives the error `the trace ended after 4 records`, the CLI prints `dark-alley: the source is lost: the trace ended after 4 records` and exits with 1, and the GUI shows the state "source lost".

A trace of a real machine has the names and the command lines of its processes. Keep it out of git and out of a bug report. Use `fake:OS` to show a fault when the fault shows there.
