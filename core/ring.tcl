# What this shows: a ring of samples with a byte cap, that keeps the old samples as text.
# APIs: Tcl core only: namespace arrays, lappend, append, lrange, string length.
#   No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The ring and the history (docs/dev/spec.md, section 3.4).
#
# The ring keeps the last 600 samples of the system numbers: each record
# and its rates with no table of the processes and no cgroups. It keeps
# the heavy parts of the last 60 samples: the procs table, os_extra, and
# the rates of the processes and of the cgroups. For each process it
# keeps a series of the CPU percent and of the RSS: 600 values for a
# process on the screen, and 60 for each other process. The sum of the
# estimated bytes stays under the cap of 16 MiB: past the cap, the oldest
# samples go first.
#
# A value of ztcl costs about 100 bytes, and an entry of a dict about
# 650 bytes. A table of 2,000 processes is about 4 MiB as values and
# 0.4 MiB as text. So the ring keeps the heavy parts of the newest
# sample as values, and the heavy parts of the older samples as text. A
# read of an old sample parses a copy of the text, so the text stays
# text. The series of a process are text too: `append` adds a value.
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
    # The heavy parts: the keys of a record and of its rates.
    variable heavy_record {procs os_extra}
    variable heavy_rates {procs cgroups}
    # The parts of each ring, by handle. Sys holds {record rates} with no
    # heavy part, as values. Bytes holds the estimate of each of them.
    # Heavy holds {TEXT BYTES} of the heavy parts of the last samples,
    # and Newest holds the heavy parts of the newest sample as values.
    variable O
    variable Sys
    variable Bytes
    variable Heavy
    variable Newest

    namespace export create destroy push size at values proc_series bytes \
        clear options
}

# Returns a copy of a value as a new text, which shares no parsed form
# with the value. A dict or a list reads the space at the end as a
# separator.
proc da::ring::Text {value} {
    set t $value
    append t " "
    return $t
}

# da::ring::create ?options?
#
# Returns the handle of a new ring. The options are -samples (600),
# -hidden (60, the samples of a series of a process off the screen),
# -tables (60, the samples with the heavy parts), and -cap (bytes).
proc da::ring::create {{options {}}} {
    variable next
    variable defaults
    variable O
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
    Init $h
    return $h
}

proc da::ring::Init {h} {
    variable Sys
    variable Bytes
    variable Heavy
    variable Newest
    set Sys($h) {}
    set Bytes($h) {}
    set Heavy($h) {}
    set Newest($h) {}
    namespace eval $h {
        # The series as text, the count of values of each series, and the
        # sample in which a process was on the screen last.
        variable cpu
        variable rss
        variable len
        variable keep
        array set cpu {}
        array set rss {}
        array set len {}
        array set keep {}
        # The count of samples, the count of values of the cpu series, and
        # the bytes of the last measured system sample.
        variable count 0
        variable values 0
        variable sample_bytes 0
    }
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
    variable Heavy
    variable Newest
    unset -nocomplain O($h) Sys($h) Bytes($h) Heavy($h) Newest($h)
    catch {namespace delete [namespace current]::$h}
    return
}

# da::ring::clear ring
#
# Removes each sample and each series.
proc da::ring::clear {h} {
    catch {namespace delete [namespace current]::$h}
    Init $h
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
    variable Heavy
    variable Newest
    variable heavy_record
    variable heavy_rates
    set o $O($h)
    set nsys [dict get $o -samples]
    set nhid [dict get $o -hidden]
    set ntab [dict get $o -tables]
    set ns [namespace current]::$h
    upvar #0 ${ns}::cpu cpu ${ns}::rss rss ${ns}::len len ${ns}::keep keep \
        ${ns}::count count ${ns}::values values ${ns}::sample_bytes sample_bytes

    # The heavy parts of the sample before become text.
    if {[llength $Heavy($h)]} {
        set t [Text $Newest($h)]
        lset Heavy($h) end [list $t [string length $t]]
    }
    set heavy {}
    foreach k $heavy_record {
        if {[dict exists $record $k]} {
            dict set heavy record $k [dict get $record $k]
            dict unset record $k
        }
    }
    foreach k $heavy_rates {
        if {[dict exists $rates $k]} {
            dict set heavy rates $k [dict get $rates $k]
            dict unset rates $k
        }
    }
    set Newest($h) $heavy
    # The estimate of the newest heavy parts: a value is about 100 bytes.
    set nb 0
    if {[dict exists $heavy record procs]} {
        set table [dict get $heavy record procs]
        set nb [expr {100 * [llength [dict get $table rows]] * [llength [dict get $table cols]]}]
    }
    lappend Heavy($h) [list "" $nb]

    # `string length` makes the text of a record, which costs a few ms
    # with many disks or interfaces. The size of a sample changes little,
    # so the ring measures one sample each -hidden samples. A system
    # sample as values is about 20 times its text.
    if {$count % $nhid == 0} {
        set sample_bytes [expr {20 * ([string length $record] + [string length $rates])}]
    }
    lappend Sys($h) [list $record $rates]
    lappend Bytes($h) $sample_bytes
    if {[llength $Sys($h)] > $nsys} {
        set Sys($h) [lrange $Sys($h) end-[expr {$nsys - 1}] end]
        set Bytes($h) [lrange $Bytes($h) end-[expr {$nsys - 1}] end]
    }
    if {[llength $Heavy($h)] > $ntab} {
        set Heavy($h) [lrange $Heavy($h) end-[expr {$ntab - 1}] end]
    }

    # The series of each process, as text.
    incr count
    foreach key $visible {
        set keep($key) $count
    }
    if {[dict exists $heavy record procs]} {
        set table [dict get $heavy record procs]
        set prates {}
        if {[dict exists $heavy rates procs]} { set prates [dict get $heavy rates procs] }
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
            # An empty value is a pair of braces in the text. `expr` turns
            # "$c " into a number with no space, so this is an `if`.
            if {$c eq ""} {
                append cpu($key) "{} "
            } else {
                append cpu($key) "$c "
            }
            append rss($key) "[lindex $row $irss] "
            incr values
            set n [expr {[info exists keep($key)] && $keep($key) == $count ? $nsys : $nhid}]
            if {[incr len($key)] > 2 * $n} {
                set cpu($key) "[lrange [Text $cpu($key)] end-[expr {$n - 1}] end] "
                set rss($key) "[lrange [Text $rss($key)] end-[expr {$n - 1}] end] "
                incr values [expr {$n - $len($key)}]
                set len($key) $n
            }
        }
        # A process that left the table keeps its series until its last
        # value is older than the ring of hidden processes.
        if {$count % $nhid == 0} {
            array set alive {}
            foreach row [dict get $table rows] {
                set alive([lindex $row $ipid]:[lindex $row $istart]) 1
            }
            foreach key [array names cpu] {
                if {![info exists alive($key)]} {
                    incr values [expr {-$len($key)}]
                    unset cpu($key) rss($key) len($key)
                    unset -nocomplain keep($key)
                }
            }
        }
    }
    Trim $h
    return [llength $Sys($h)]
}

# Removes the oldest samples while the estimate is over the cap: first
# the old heavy parts, then the old system samples.
proc da::ring::Trim {h} {
    variable O
    variable Sys
    variable Bytes
    variable Heavy
    set cap [dict get $O($h) -cap]
    while {[bytes $h] > $cap && [llength $Sys($h)] > 1} {
        if {[llength $Heavy($h)] > 1} {
            set Heavy($h) [lrange $Heavy($h) 1 end]
        } else {
            set Sys($h) [lrange $Sys($h) 1 end]
            set Bytes($h) [lrange $Bytes($h) 1 end]
        }
    }
}

# da::ring::bytes ring
#
# Returns the estimate of the bytes of a ring: 20 bytes for each byte of
# the text of a system sample, the text of each old heavy part, 100
# bytes for each value of the newest procs table, and 32 bytes for each
# value of a series.
proc da::ring::bytes {h} {
    variable Bytes
    variable Heavy
    set n 0
    foreach b $Bytes($h) { incr n $b }
    foreach t $Heavy($h) { incr n [lindex $t 1] }
    upvar #0 [namespace current]::${h}::values values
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
# The record has its procs table and os_extra when the ring has the heavy
# parts of that sample. Else `missing` gives the reason.
proc da::ring::at {h back} {
    variable Sys
    variable Heavy
    variable Newest
    set n [llength $Sys($h)]
    if {$back < 0 || $back >= $n} {
        error "da::ring: no sample $back behind the newest; the ring has $n"
    }
    lassign [lindex $Sys($h) end-$back] record rates
    set nt [llength $Heavy($h)]
    if {$back < $nt} {
        if {$back == 0} {
            set heavy $Newest($h)
        } else {
            set heavy [Text [lindex $Heavy($h) end-$back 0]]
        }
        if {[dict exists $heavy record]} {
            set record [dict merge $record [dict get $heavy record]]
        }
        if {[dict exists $heavy rates]} {
            set rates [dict merge $rates [dict get $heavy rates]]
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
# path starts with `record` or `rates`, and names no heavy part. A sample
# with no value gives "".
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
    set s [Text $series($key)]
    if {$count eq ""} { return [lrange $s 0 end] }
    return [lrange $s end-[expr {$count - 1}] end]
}
