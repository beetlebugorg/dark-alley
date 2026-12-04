# 1. A source and the record

Each number of Dark Alley comes from a source, and each source gives the same record: a Tcl dict with fixed fields and fixed units. In this step you open the made-up source, take one record, and read its fields.

You need ztcl and a clone of the repository. [Install](../install.md) has the steps. Run each command of the tutorial from the root of the clone.

## Open a source

A source is a namespace with `open`, `fields`, `sample`, and `close`. The source `fake` makes up a machine from a seed, so the same seed gives the same record on each computer. Its files use no clock and no file of the host.

Save this as `record.tcl` in the root of the clone:

```tcl
foreach f {core/units.tcl core/record.tcl core/source/fake.tcl} { source $f }

set h [da::source::fake::open {-os linux -seed 1}]
set r [da::source::fake::sample $h]
da::source::fake::close $h

puts "fields:  [dict keys $r]"
puts "host:    [dict get $r host name], [dict get $r host cores] cores"
puts "memory:  [da::units::bytes [dict get $r mem total]]"
puts "columns: [dict get $r procs cols]"
puts "rows:    [llength [dict get $r procs rows]]"
puts "missing: [dict keys [dict get $r missing]]"
puts "check:   [llength [da::record::check $r]] problems"
```

## What it shows

- `mem total` is a count of bytes. `da::units::bytes` turns it into text for a person. A record keeps each number in one fixed unit: ns, bytes, mC, mW, µJ, or MHz.
- `procs` is a table: one list of columns and one list for each row. A table of 2,000 rows as dicts costs too much memory.
- `missing` gives the reason of each field that the source cannot read. The fake source of Linux has no state of a systemd unit, because the real source needs D-Bus for it (G5). `dict get $r missing units.state` gives the reason: `the state of a unit needs D-Bus: ztcl#1417 (G5)`.
- `da::record::check` returns the problems of a record. A good record has none.

## Run it

`source` needs the capability `channels`:

```sh
ztcl --allow channels --tclsh record.tcl
```

```text
fields:  t os host uptime cpu mem procs disks fs net gpus sensors power os_extra missing
host:    lantern, 12 cores
memory:  32.00 GiB
columns: pid ppid name user state cpu_ns rss vsz threads nice start cgroup cmd
rows:    160
missing: units.state gpus.nvidia power.battery
check:   0 problems
```

Change `-os linux` to `-os windows` and run it again. The record of Windows has `handles` in its columns, and other missing fields:

```text
missing: sensors cpu.load power.energy power.battery
```

[The record](../reference/record.md) lists each field and its source on each OS.

Next: [2. Rates and the ring](02-rates.md).
