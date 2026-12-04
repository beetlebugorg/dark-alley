# dark-alley fields

List each field of a source, with its unit, and the reason of each missing field. Run it to see what a source reads on a machine, and what a right or a new API of ztcl adds.

```text
usage: dark-alley fields [--source S] [--json]
```

| Flag | Default | What it does |
|---|---|---|
| `--source S` | `auto` | The source, as for [`dark-alley`](dark-alley.md). |
| `--json` | | Prints one JSON object: `{"present": [...], "missing": {...}}`. |

## Example

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl fields --source fake:linux
```

```text
Fields of the source fake:linux:
  t         ms     the time of the sample since the start of the source
  os        name   linux, macos, or windows
  host      text   the name, the kernel, the count of cores, the model, and the user of the app
  uptime    s      seconds since the boot
  cpu       ns     CPU time counters, the total and each core; freq in MHz
  mem       bytes  memory and swap
  procs     table  one row for each process; cpu_ns in ns, rss and vsz in bytes
  disks     bytes  bytes and operations of each disk; busy_ns in ns
  fs        bytes  the size and the free space of each mount
  net       bytes  bytes and packets of each interface
  gpus      mixed  busy in %, memory in bytes, temperature in mC, power in mW
  sensors   mixed  a temperature in mC, a fan in rpm, a power in mW
  power     uJ     the battery, and energy counters in uJ
  os_extra  mixed  the numbers that only one OS has

Missing, and why:
  units.state      the state of a unit needs D-Bus: ztcl#1417 (G5)
  gpus.nvidia      NVML needs ztcl#1416 (G4)
  power.battery    no battery in /sys/class/power_supply
```

A missing field is a top field, such as `fs`, or a path in a field, such as `units.state`. The source `procfs` on a Linux VM gives the list of [the Linux page](../../platforms/linux.md#what-this-machine-gives).

## JSON

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl fields --source fake:linux --json
```

```text
{"present":["t","os","host","uptime","cpu","mem","procs","disks","fs","net","gpus","sensors","power","os_extra"],"missing":{"units.state":"the state of a unit needs D-Bus: ztcl#1417 (G5)","gpus.nvidia":"NVML needs ztcl#1416 (G4)","power.battery":"no battery in /sys/class/power_supply"}}
```

## Exit status

0 for a listing. 1 when the source cannot open. 2 for a bad flag.
