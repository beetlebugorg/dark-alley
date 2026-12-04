# What this shows: a source that replays a trace file, record by record.
# APIs: core/trace.tcl (open, read, ztcl::json). Tcl core: dict, namespace variables.
# Platforms: each, with the capabilities file and channels.
# SPDX-License-Identifier: MIT

# The replay source (docs/dev/spec.md, sections 3.1 and 12, item 7).
#
# `open` reads the whole trace. Each `sample` gives the next record, with
# its own time, so the rates of a replay are the rates of the run that
# wrote the trace. At the end, `sample` gives an error with the code
# {DA SOURCE END}, and the UI shows the state "source lost". With
# `-loop 1`, the replay starts again, and the time of each new round goes
# on from the end of the round before.
#
# `-text TEXT` gives the trace as text, for a test and for the web build,
# where a page has no file.

namespace eval da::source::replay {
    variable next 0
    variable S

    namespace export open fields sample close
}

# da::source::replay::open options
#
# Returns a handle. The options are -file PATH or -text TEXT, and -loop.
proc da::source::replay::open {options} {
    variable next
    variable S
    set o [dict merge {-file "" -text "" -loop 0} $options]
    dict for {k v} $o {
        if {$k ni {-file -text -loop}} {
            error "da::source::replay: unknown option \"$k\""
        }
    }
    if {[dict get $o -file] ne ""} {
        set records [da::trace::read_all [dict get $o -file]]
    } else {
        set records [da::trace::parse_lines [dict get $o -text]]
    }
    if {[llength $records] == 0} {
        error "da::source::replay: the trace has no record"
    }
    set h replay[incr next]
    set S($h) [dict create records $records i 0 loop [dict get $o -loop] offset 0 \
        span [expr {[dict get [lindex $records end] t] - [dict get [lindex $records 0] t]}]]
    return $h
}

# da::source::replay::close handle
proc da::source::replay::close {h} {
    variable S
    unset -nocomplain S($h)
    return
}

# da::source::replay::fields handle
#
# Returns {present {FIELD ...} missing {FIELD REASON ...}} of the first
# record of the trace.
proc da::source::replay::fields {h} {
    variable S
    set first [lindex [dict get $S($h) records] 0]
    set present {}
    foreach f [dict keys $first] {
        if {$f ne "missing"} { lappend present $f }
    }
    set missing [expr {[dict exists $first missing] ? [dict get $first missing] : {}}]
    return [dict create present $present missing $missing]
}

# da::source::replay::sample handle
#
# Returns the next record of the trace.
proc da::source::replay::sample {h} {
    variable S
    set s $S($h)
    set records [dict get $s records]
    set i [dict get $s i]
    if {$i >= [llength $records]} {
        if {![dict get $s loop]} {
            return -code error -errorcode {DA SOURCE END} "the trace ended after [llength $records] records"
        }
        set i 0
        # One step of time between the last record and the next round.
        set step [expr {[llength $records] > 1 ? [dict get [lindex $records 1] t] - [dict get [lindex $records 0] t] : 1000}]
        dict set s offset [expr {[dict get $s offset] + [dict get $s span] + $step}]
    }
    set record [lindex $records $i]
    dict set record t [expr {[dict get $record t] + [dict get $s offset]}]
    dict set s i [expr {$i + 1}]
    set S($h) $s
    return $record
}
