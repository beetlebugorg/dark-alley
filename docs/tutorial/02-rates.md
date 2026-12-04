# 2. Rates and the ring

A record keeps raw counters: CPU time in ns since the boot, bytes since the boot. A person wants a percent and bytes per second. In this step you turn two records into rates, and keep the samples in the ring that the timeline of the GUI draws.

## Rates with no clock

`da::rates::compute BEFORE NOW` returns the rates of the time between two records. The time is the field `t` of each record, so the rates of a replayed trace are the rates of the run that wrote it, and a test checks the rates with no clock. The fake source has a virtual time: sample N has `t` = N times the interval of 1000 ms.

## The ring

`da::ring::create` makes a ring of 600 samples of the system numbers under a cap of 16 MiB. `da::ring::push` adds a record and its rates. `da::ring::values` returns the values of one dict path in each sample, oldest first: the series of a chart.

Save this as `rates.tcl` in the root of the clone:

```tcl
foreach f {core/units.tcl core/record.tcl core/rates.tcl core/ring.tcl core/source/fake.tcl} { source $f }

set h [da::source::fake::open {-os linux -seed 1}]
set ring [da::ring::create]
set before [da::source::fake::sample $h]
for {set i 0} {$i < 10} {incr i} {
    set now [da::source::fake::sample $h]
    set rates [da::rates::compute $before $now]
    da::ring::push $ring $now $rates
    set before $now
}
da::source::fake::close $h

puts "dt:      [dict get $rates dt_ms] ms"
puts "cpu:     [da::units::pct [dict get $rates cpu total] 1]"
puts "samples: [da::ring::size $ring]"
puts "series:  [lmap v [da::ring::values $ring {rates cpu total}] {format %.1f $v}]"
```

## Run it

```sh
ztcl --allow channels --tclsh rates.tcl
```

```text
dt:      1000 ms
cpu:     11.7%
samples: 10
series:  12.1 19.3 15.5 18.1 27.6 18.2 14.0 11.8 18.2 11.7
```

Eleven records give ten rates: the first record has no record before it. The series is the CPU line of the timeline at the bottom of the GUI. `da::ring::bytes` returns the estimate of the size of the ring, and the ring drops the oldest samples past its cap.

A counter that goes down wrapped or was reset. With a known maximum, such as the range of a RAPL counter, `core/rates.tcl` computes the delta over the wrap. After a reset, the rate is empty. The UI shows a dash for an empty rate.

Next: [3. The CLI](03-cli.md).
