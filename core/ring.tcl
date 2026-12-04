# What this shows: a ring of samples with a byte cap, for pause and the timeline.
# APIs: Tcl core only: namespace arrays, lappend, lrange, string length.
#   No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The ring and the history (docs/dev/spec.md, section 3.4).
#
# The ring keeps the last 600 samples of the system numbers: each record
# with no procs table, and its rates. It keeps the procs table of the last
# 60 samples. For each process it keeps a series of the CPU percent and of
# the RSS: 600 values for a process on the screen, and 60 for each other
# process. The sum of the estimated bytes stays under the cap of 16 MiB:
# past the cap, the oldest samples go first.
#
# A ring is a handle, and its parts are arrays of the namespace. A ring
# that is a Tcl value is copied on each push, because the caller and the
# proc each hold a reference to it.
#
#   set r [da::ring::create]
#   da::ring::push $r $record $rates $visible_keys
#   lassign [da::ring::at $r 0] record rates
#   da::ring::values $r {rates cpu total} 60

namespace eval da::ring {
    variable next 0
    # The defaults of `create`.
    variable defaults {-samples 600 -hidden 60 -tables 60 -cap 16777216}
    # The parts of each ring, by handle.
    variable O
    variable Sys
    variable Bytes
    variable Tables

    namespace export create destroy push size at values proc_series bytes \
        clear options
}

# da::ring::create ?options?
#
# Returns a new ring. The options are -samples N (system samples, 600),
# -hidden N (samples of a process that is not on the screen, 60), -tables
# N (procs tables, 60), and -cap BYTES (16 MiB).
proc da::ring::create {{options {}}} {
    variable next
    variable defaults
    variable O
    variable Sys
    variable Bytes
    variable Tables
    set o [dict merge $defaults $options]
    dict for {k v} $o {
        if {![dict exists $defaults $k]} {
            error "da::ring: unknown option \"$k\""
        }
        if {![string is entier -strict $v] || $v < 1} {
            error "da::ring: $k needs a whole number above 0"
        }
    }
    set h ring[incr next]
    set O($h) $o
    set Sys($h) {}
    set Bytes($h) {}
    set Tables($h) {}
    namespace eval $h {
        variable cpu
        variable rss
        variable keep
        array set cpu {}
        array set rss {}
        array set keep {}
        variable count 0
    }
    return $h
}

# da::ring::options ring
#
# Returns the options of a ring.
proc da::ring::options {h} {
    variable O
    return $O($h)
}

# da::ring::destroy ring
proc da::ring::destroy {h} {
    variable O
    variable Sys
    variable Bytes
    variable Tables
    unset -nocomplain O($h) Sys($h) Bytes($h) Tables($h)
    catch {namespace delete [namespace current]::$h}
    return
}

# da::ring::clear ring
#
# Removes each sample and each series.
proc da::ring::clear {h} {
    variable O
    set o $O($h)
    destroy $h
    variable O
    variable Sys
    variable Bytes
    variable Tables
    set O($h) $o
    set Sys($h) {}
    set Bytes($h) {}
    set Tables($h) {}
    namespace eval $h {
        variable cpu
        variable rss
        variable keep
        array set cpu {}
        array set rss {}
        array set keep {}
        variable count 0
    }
    return
}

# da::ring::push ring record rates ?visible?
#
# Adds a sample. VISIBLE is the list of the keys of the processes on the
# screen: their series keep 600 values. Returns the count of samples.
proc da::ring::push {h record rates {visible {}}} {
    variable O
    variable Sys
    variable Bytes
    variable Tables
    set o $O($h)
    set nsys [dict get $o -samples]
    set nhid [dict get $o -hidden]
    set ntab [dict get $o -tables]

    set table {}
    if {[dict exists $record procs]} {
        set table [dict get $record procs]
        dict unset record procs
    }
    set prates {}
    if {[dict exists $rates procs]} {
        set prates [dict get $rates procs]
        dict unset rates procs
    }
    lappend Sys($h) [list $record $rates]
    lappend Bytes($h) [expr {[string length $record] + [string length $rates]}]
    lappend Tables($h) [list $table $prates]
    if {[llength $Sys($h)] > $nsys} {
        set Sys($h) [lrange $Sys($h) end-[expr {$nsys - 1}] end]
        set Bytes($h) [lrange $Bytes($h) end-[expr {$nsys - 1}] end]
    }
    if {[llength $Tables($h)] > $ntab} {
        set Tables($h) [lrange $Tables($h) end-[expr {$ntab - 1}] end]
    }

    # The series of each process. A list grows to twice its size and is
    # then cut, so a push copies no list in most samples.
    upvar #0 [namespace current]::${h}::cpu cpu
    upvar #0 [namespace current]::${h}::rss rss
    upvar #0 [namespace current]::${h}::keep keep
    upvar #0 [namespace current]::${h}::count count
    incr count
    foreach key $visible {
        set keep($key) $count
    }
    if {$table ne ""} {
        set cols [dict get $table cols]
        set ipid [lsearch -exact $cols pid]
        set istart [lsearch -exact $cols start]
        set irss [lsearch -exact $cols rss]
        foreach row [dict get $table rows] {
            set key [lindex $row $ipid]:[lindex $row $istart]
            set c ""
            if {[dict exists $prates $key]} {
                set c [dict get $prates $key cpu_pct]
            }
            lappend cpu($key) $c
            lappend rss($key) [lindex $row $irss]
            set n [expr {[info exists keep($key)] && $keep($key) == $count ? $nsys : $nhid}]
            if {[llength $cpu($key)] > 2 * $n} {
                set cpu($key) [lrange $cpu($key) end-[expr {$n - 1}] end]
                set rss($key) [lrange $rss($key) end-[expr {$n - 1}] end]
            }
        }
        # A process that left the table keeps its series until its last
        # value is older than the ring of hidden processes.
        if {$count % $nhid == 0} {
            set live {}
            foreach row [dict get $table rows] {
                lappend live [lindex $row $ipid]:[lindex $row $istart] 1
            }
            array set alive $live
            foreach key [array names cpu] {
                if {![info exists alive($key)]} {
                    unset cpu($key) rss($key)
                    unset -nocomplain keep($key)
                }
            }
        }
    }
    Trim $h
    return [llength $Sys($h)]
}

# Removes the oldest samples while the estimate is over the cap.
proc da::ring::Trim {h} {
    variable O
    variable Sys
    variable Bytes
    variable Tables
    set cap [dict get $O($h) -cap]
    while {[bytes $h] > $cap && [llength $Sys($h)] > 1} {
        set Sys($h) [lrange $Sys($h) 1 end]
        set Bytes($h) [lrange $Bytes($h) 1 end]
        if {[llength $Tables($h)] > [llength $Sys($h)]} {
            set Tables($h) [lrange $Tables($h) 1 end]
        }
        if {[llength $Tables($h)] > 1 && [bytes $h] > $cap} {
            set Tables($h) [lrange $Tables($h) 1 end]
        }
    }
}

# da::ring::bytes ring
#
# Returns the estimate of the bytes of a ring: the text length of each
# system sample, 12 bytes for each value of a procs table, and 16 bytes
# for each value of a series.
proc da::ring::bytes {h} {
    variable Bytes
    variable Tables
    set n 0
    foreach b $Bytes($h) { incr n $b }
    foreach t $Tables($h) {
        lassign $t table prates
        if {$table eq ""} continue
        set rows [dict get $table rows]
        incr n [expr {12 * [llength $rows] * [llength [dict get $table cols]] + 24 * [dict size $prates]}]
    }
    upvar #0 [namespace current]::${h}::cpu cpu
    set values 0
    foreach key [array names cpu] {
        incr values [llength $cpu($key)]
    }
    incr n [expr {32 * $values}]
    return $n
}

# da::ring::size ring
#
# Returns the count of system samples.
proc da::ring::size {h} {
    variable Sys
    return [llength $Sys($h)]
}

# da::ring::at ring back
#
# Returns {record rates} of the sample BACK samples behind the newest one.
# The record has its procs table when the ring has the table of that
# sample. Else the record has no procs, and `missing` gives the reason.
proc da::ring::at {h back} {
    variable Sys
    variable Tables
    set n [llength $Sys($h)]
    if {$back < 0 || $back >= $n} {
        error "da::ring: no sample $back behind the newest; the ring has $n"
    }
    lassign [lindex $Sys($h) end-$back] record rates
    set nt [llength $Tables($h)]
    if {$back < $nt} {
        lassign [lindex $Tables($h) end-$back] table prates
        if {$table ne ""} {
            dict set record procs $table
            dict set rates procs $prates
        }
    } else {
        dict set record missing procs "the ring keeps the process table of the last $nt samples"
    }
    return [list $record $rates]
}

# da::ring::values ring path ?count? ?back?
#
# Returns the values of a dict path in each sample, oldest first: at most
# COUNT values (default all), ending BACK samples behind the newest. The
# path starts with `record` or `rates`. A sample with no value gives "".
proc da::ring::values {h path {count ""} {back 0}} {
    variable Sys
    set which [lindex $path 0]
    set rest [lrange $path 1 end]
    set idx [dict get {record 0 rates 1} $which]
    set end [expr {[llength $Sys($h)] - 1 - $back}]
    set from 0
    if {$count ne ""} { set from [expr {max(0, $end - $count + 1)}] }
    set out {}
    foreach s [lrange $Sys($h) $from $end] {
        set d [lindex $s $idx]
        lappend out [expr {[dict exists $d {*}$rest] ? [dict get $d {*}$rest] : ""}]
    }
    return $out
}

# da::ring::proc_series ring key ?what? ?count?
#
# Returns the series of a process, oldest first: `cpu` (the CPU percent,
# the default) or `rss` (bytes). COUNT caps the length.
proc da::ring::proc_series {h key {what cpu} {count ""}} {
    upvar #0 [namespace current]::${h}::$what series
    if {![info exists series($key)]} { return {} }
    if {$count eq ""} { return $series($key) }
    return [lrange $series($key) end-[expr {$count - 1}] end]
}
