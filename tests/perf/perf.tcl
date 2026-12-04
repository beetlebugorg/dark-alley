# What this shows: a measure of a sampler: the time of a sample, its own CPU, and its own memory.
# APIs: clock microseconds, after, vwait, /proc/self/stat, /proc/self/status.
# Platforms: Linux.
# SPDX-License-Identifier: MIT

# The performance check (docs/dev/spec.md, sections 5 and 12, item 39).
# tools/perf.sh starts the sleepers and runs this script:
#
#   ztcl --allow file,channels,clock,event --tclsh tests/perf/perf.tcl SECONDS INTERVAL_MS
#
# It samples the procfs source each interval, as the GUI does, and
# computes the rates. It prints one line for each number:
#
#   processes 2081
#   sample_ms median 38.0 p90 50.1 max 61.3
#   own_cpu_pct 3.9
#   rss_mib 31.2

lassign $argv seconds interval
if {$seconds eq ""} { set seconds 60 }
if {$interval eq ""} { set interval 1000 }
set root [file join [file dirname [info script]] .. ..]
foreach f {
    core/units.tcl core/record.tcl core/rates.tcl core/ring.tcl
    core/procfs/stat.tcl core/procfs/meminfo.tcl core/procfs/diskstats.tcl
    core/procfs/netdev.tcl core/procfs/psi.tcl core/procfs/hwmon.tcl
    core/procfs/drm.tcl core/procfs/cgroup.tcl core/procfs/fdinfo.tcl
    core/source/procfs.tcl
} {
    source [file join $root {*}[file split $f]]
}

# The CPU time of this process in clock ticks: utime and stime.
proc own_ticks {} {
    set f [open /proc/self/stat]
    set line [read $f]
    close $f
    set rest [string range $line [string last ")" $line]+2 end]
    expr {[lindex $rest 11] + [lindex $rest 12]}
}

proc own_rss_kib {} {
    set f [open /proc/self/status]
    set text [read $f]
    close $f
    regexp -line {^VmRSS:\s+(\d+)} $text - kib
    return $kib
}

proc pct {sorted p} {
    lindex $sorted [expr {min([llength $sorted] - 1, int([llength $sorted] * $p))}]
}

set h [da::source::procfs::open {}]
set ring [da::ring::create]
set prev ""
set times {}
set n [expr {max(2, $seconds * 1000 / $interval)}]
# The first sample reads more files, so it is out of the numbers.
set prev [da::source::procfs::sample $h]
dict set prev t 0
set t0 [clock milliseconds]
set ticks0 [own_ticks]
for {set i 1} {$i <= $n} {incr i} {
    set start [clock microseconds]
    set r [da::source::procfs::sample $h]
    lappend times [expr {([clock microseconds] - $start) / 1000.0}]
    dict set r t [expr {$i * $interval}]
    set rates [da::rates::compute $prev $r]
    da::ring::push $ring $r $rates
    set prev $r
    after [expr {max(0, $t0 + $i * $interval - [clock milliseconds])}] {set ::tick 1}
    vwait ::tick
}
set wall [expr {([clock milliseconds] - $t0) / 1000.0}]
# Linux counts the CPU time in ticks of 1/100 s (USER_HZ).
set cpu [expr {([own_ticks] - $ticks0) / 100.0}]
set sorted [lsort -real $times]
puts "processes [llength [dict get $prev procs rows]]"
puts [format "sample_ms median %.1f p90 %.1f max %.1f" [pct $sorted 0.5] [pct $sorted 0.9] [lindex $sorted end]]
puts [format "own_cpu_pct %.1f" [expr {100.0 * $cpu / $wall}]]
puts [format "rss_mib %.1f" [expr {[own_rss_kib] / 1024.0}]]
puts [format "ring_mib %.1f" [expr {[da::ring::bytes $ring] / 1048576.0}]]
da::source::procfs::close $h
