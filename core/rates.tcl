# What this shows: rates from two records of raw counters, with no clock.
# APIs: Tcl core only: dict, expr, lsearch. No Tk, no clock, no file, no random.
# Platforms: each. A caller gives the two records.
# SPDX-License-Identifier: MIT

# Rates (docs/dev/spec.md, section 3.2, rule 1).
#
# A record keeps raw counters. `compute` reads the record before and the
# record now, and returns the rates of the time between them. The time is
# the field `t` of each record, so a replayed trace gives the same rates.
#
# A counter that goes down wrapped or was reset. With a known maximum,
# such as the range of a RAPL counter, the delta goes over the wrap. With
# two values under 2^32, the delta goes over a 32-bit wrap. Else the
# counter was reset, and the rate is empty: the UI shows a dash.
#
# The rates:
#
#   dt_ms    the time between the records
#   cpu      {total PCT user PCT system PCT iowait PCT cores {PCT ...}}
#   procs    {KEY {cpu_pct PCT ?energy_mw MW?} ...}; KEY is "pid:start";
#            energy_mw comes from the column energy_nj of macOS
#   new      the keys of the processes that the record before did not have
#   gone     the keys of the processes that the record now does not have
#   disks    {NAME {read_bps write_bps read_ops write_ops busy_pct} ...}
#   net      {IFACE {rx_bps tx_bps rx_pps tx_pps} ...}
#   energy   {NAME mw ...}
#   gpus     {ID {procs {PID busy_pct ...}} ...}
#   cgroups  {PATH {cpu_pct PCT} ...}
#   units    {NAME {cpu_pct PCT} ...}
#
# A CPU percent of a process is of one core, as top shows it, so a process
# with four busy threads shows 400%. The total CPU percent is of all cores.
# A rate with no record before, or over a reset, is the empty string.

namespace eval da::rates {
    namespace export compute delta cpu_pct
}

# da::rates::delta before now ?max?
#
# Returns the growth of a counter, over a wrap when the counter wrapped,
# or the empty string after a reset or with no value before.
proc da::rates::delta {before now {max ""}} {
    if {$before eq "" || $now eq ""} { return "" }
    if {$now >= $before} { return [expr {$now - $before}] }
    if {$max ne "" && $max > 0} {
        return [expr {$max - $before + $now}]
    }
    if {$before < 4294967296 && $now < 4294967296} {
        return [expr {4294967296 - $before + $now}]
    }
    return ""
}

# da::rates::cpu_pct before now
#
# Returns the busy percent of two dicts of CPU counters, or "".
proc da::rates::cpu_pct {before now} {
    set busy 0
    set all 0
    foreach k {user system iowait other idle} {
        if {![dict exists $before $k] || ![dict exists $now $k]} { return "" }
        set d [delta [dict get $before $k] [dict get $now $k]]
        if {$d eq ""} { return "" }
        set all [expr {$all + $d}]
        if {$k ni {idle iowait}} { set busy [expr {$busy + $d}] }
    }
    if {$all <= 0} { return "" }
    return [expr {100.0 * $busy / $all}]
}

# The percent of one key of two dicts of CPU counters, or "".
proc da::rates::PartPct {before now key} {
    set all 0
    foreach k {user system iowait other idle} {
        if {![dict exists $before $k] || ![dict exists $now $k]} { return "" }
        set d [delta [dict get $before $k] [dict get $now $k]]
        if {$d eq ""} { return "" }
        set all [expr {$all + $d}]
    }
    if {$all <= 0} { return "" }
    return [expr {100.0 * [delta [dict get $before $key] [dict get $now $key]] / $all}]
}

# da::rates::compute before now
#
# Returns the rates between two records. BEFORE can be empty: the rates
# are then empty, and each process is new.
proc da::rates::compute {before now} {
    set out [dict create]
    set dt ""
    if {$before ne "" && [dict exists $before t]} {
        set dt [expr {[dict get $now t] - [dict get $before t]}]
        if {$dt <= 0} { set dt "" }
    }
    dict set out dt_ms $dt
    dict set out cpu [Cpu $before $now]
    lassign [Procs $before $now $dt] procs new gone
    dict set out procs $procs
    dict set out new $new
    dict set out gone $gone
    dict set out disks [Disks $before $now $dt]
    dict set out net [Net $before $now $dt]
    dict set out energy [Energy $before $now $dt]
    dict set out gpus [Gpus $before $now $dt]
    dict set out cgroups [CpuNs $before $now $dt {os_extra linux cgroups}]
    dict set out units [CpuNs $before $now $dt {os_extra linux units}]
    return $out
}

# The CPU percents of the total and of each core.
proc da::rates::Cpu {before now} {
    set out [dict create total "" user "" system "" iowait "" cores {}]
    if {![dict exists $now cpu total]} { return $out }
    if {$before eq "" || ![dict exists $before cpu total]} {
        if {[dict exists $now cpu cores]} {
            dict set out cores [lrepeat [llength [dict get $now cpu cores]] ""]
        }
        return $out
    }
    set b [dict get $before cpu total]
    set n [dict get $now cpu total]
    dict set out total [cpu_pct $b $n]
    foreach k {user system iowait} {
        dict set out $k [PartPct $b $n $k]
    }
    set cores {}
    if {[dict exists $now cpu cores]} {
        set bc {}
        if {[dict exists $before cpu cores]} { set bc [dict get $before cpu cores] }
        set i 0
        foreach c [dict get $now cpu cores] {
            set p [lindex $bc $i]
            lappend cores [expr {$p eq "" ? "" : [cpu_pct $p $c]}]
            incr i
        }
    }
    dict set out cores $cores
    return $out
}

# The CPU percent of each process, the new keys, and the gone keys. The
# counters of the record before go into an array, and a second array marks
# each key that the record now has. An unset of an array element costs
# about 4 us in ztcl 1.0.0-beta.8, so the code has no unset.
proc da::rates::Procs {before now dt} {
    set pairs {}
    set new {}
    if {![dict exists $now procs]} { return [list {} {} {}] }
    set cols [dict get $now procs cols]
    set ipid [lsearch -exact $cols pid]
    set istart [lsearch -exact $cols start]
    set icpu [lsearch -exact $cols cpu_ns]
    set ienergy [lsearch -exact $cols energy_nj]
    array set prev {}
    array set prevj {}
    array set seen {}
    if {$before ne "" && [dict exists $before procs]} {
        set bcols [dict get $before procs cols]
        set bpid [lsearch -exact $bcols pid]
        set bstart [lsearch -exact $bcols start]
        set bcpu [lsearch -exact $bcols cpu_ns]
        set benergy [lsearch -exact $bcols energy_nj]
        foreach row [dict get $before procs rows] {
            set prev([lindex $row $bpid]:[lindex $row $bstart]) [lindex $row $bcpu]
        }
        if {$ienergy >= 0 && $benergy >= 0} {
            foreach row [dict get $before procs rows] {
                set prevj([lindex $row $bpid]:[lindex $row $bstart]) [lindex $row $benergy]
            }
        }
    }
    set scale [expr {$dt eq "" ? "" : $dt * 10000.0}]
    foreach row [dict get $now procs rows] {
        set key [lindex $row $ipid]:[lindex $row $istart]
        if {[info exists prev($key)]} {
            set d [delta $prev($key) [lindex $row $icpu]]
            set r [list cpu_pct [expr {$d eq "" || $scale eq "" ? "" : $d / $scale}]]
            if {[info exists prevj($key)]} {
                # nJ per ms is uW, so nJ / (ms * 1000) is mW.
                set j [delta $prevj($key) [lindex $row $ienergy]]
                lappend r energy_mw [expr {$j eq "" || $dt eq "" ? "" : $j / ($dt * 1000.0)}]
            }
            lappend pairs $key $r
            set seen($key) 1
        } else {
            lappend pairs $key {cpu_pct {}}
            if {$before ne ""} { lappend new $key }
        }
    }
    set gone {}
    foreach key [array names prev] {
        if {![info exists seen($key)]} { lappend gone $key }
    }
    # ztcl 1.0.0-beta.8 converts a list that is used as a dict again at
    # each `dict get`, when the list is shared (ztcl#1448). A real dict is converted
    # once: with 2,000 processes, 2,000 lookups take 2 ms, and 380 ms
    # on the list.
    return [list [dict create {*}$pairs] $new $gone]
}

# The rate of one counter per second, or "".
proc da::rates::PerSec {before now dt {max ""}} {
    if {$dt eq ""} { return "" }
    set d [delta $before $now $max]
    if {$d eq ""} { return "" }
    return [expr {$d * 1000.0 / $dt}]
}

# A value of a dict path, or "".
proc da::rates::Get {d args} {
    if {[dict exists $d {*}$args]} { return [dict get $d {*}$args] }
    return ""
}

proc da::rates::Disks {before now dt} {
    set out [dict create]
    if {![dict exists $now disks]} { return $out }
    dict for {name v} [dict get $now disks] {
        set b [Get $before disks $name]
        set r [dict create]
        foreach {k key} {read_bps read_b write_bps write_b read_ops read_ops write_ops write_ops} {
            dict set r $k [PerSec [Get $b $key] [Get $v $key] $dt]
        }
        set busy [PerSec [Get $b busy_ns] [Get $v busy_ns] $dt]
        # busy_ns per second over 1e9 ns is the busy fraction.
        dict set r busy_pct [expr {$busy eq "" ? "" : min(100.0, $busy / 1e7)}]
        dict set out $name $r
    }
    return $out
}

proc da::rates::Net {before now dt} {
    set out [dict create]
    if {![dict exists $now net]} { return $out }
    dict for {name v} [dict get $now net] {
        set b [Get $before net $name]
        set r [dict create]
        foreach {k key} {rx_bps rx_b tx_bps tx_b rx_pps rx_pk tx_pps tx_pk} {
            dict set r $k [PerSec [Get $b $key] [Get $v $key] $dt]
        }
        dict set out $name $r
    }
    return $out
}

# The power of each energy counter, in mW: uJ per ms is mW.
proc da::rates::Energy {before now dt} {
    set out [dict create]
    if {![dict exists $now power energy]} { return $out }
    dict for {name v} [dict get $now power energy] {
        set b [Get $before power energy $name uj]
        set d [delta $b [Get $v uj] [Get $v max_uj]]
        dict set out $name [expr {$d eq "" || $dt eq "" ? "" : $d / double($dt)}]
    }
    return $out
}

# The busy percent of each process of each GPU, from its engine time.
proc da::rates::Gpus {before now dt} {
    set out [dict create]
    if {![dict exists $now gpus]} { return $out }
    dict for {id g} [dict get $now gpus] {
        set procs [dict create]
        if {[dict exists $g procs]} {
            dict for {pid p} [dict get $g procs] {
                set b [Get $before gpus $id procs $pid busy_ns]
                set d [delta $b [Get $p busy_ns]]
                dict set procs $pid [expr {$d eq "" || $dt eq "" ? "" : min(100.0, $d / ($dt * 10000.0))}]
            }
        }
        dict set out $id [dict create procs $procs]
    }
    return $out
}

# The CPU percent of each entry of a dict with a cpu_ns counter.
proc da::rates::CpuNs {before now dt path} {
    set out [dict create]
    if {![dict exists $now {*}$path]} { return $out }
    dict for {name v} [dict get $now {*}$path] {
        set b [Get $before {*}$path $name cpu_ns]
        set d [delta $b [Get $v cpu_ns]]
        dict set out $name [dict create cpu_pct [expr {$d eq "" || $dt eq "" ? "" : $d / ($dt * 10000.0)}]]
    }
    return $out
}
