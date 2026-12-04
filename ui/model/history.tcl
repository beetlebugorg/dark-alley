# What this shows: the series of the charts from the ring, and the cells of a view.
# APIs: Tcl core only: dict, lmap, core/ring.tcl. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The history and the cells of the view models (docs/dev/spec.md,
# sections 1 rule 4, 3.4, and 3.5).
#
# `series` returns the lines of the charts from the ring: the CPU, the
# memory, the disks, the network, the GPU, and the hottest sensor, oldest
# first, ending at the sample of the view.
#
# A cell is a pair {TEXT REASON}. A number gives its text and an empty
# reason. A number that the source cannot read gives the dash and the
# reason of `missing`, so the UI shows the dash and the reason and makes
# up no number (rule 4 of section 1).

namespace eval da::model {
    namespace export get cell cell_of reason series
}

# da::model::get dict path...
#
# Returns the value of a path, or "".
proc da::model::get {d args} {
    if {[dict exists $d {*}$args]} { return [dict get $d {*}$args] }
    return ""
}

# da::model::reason record field...
#
# Returns the reason of the first field of FIELDS that `missing` names,
# or "". A reason of a whole field covers its parts: "gpus" covers
# "gpus.nvidia".
proc da::model::reason {record args} {
    if {![dict exists $record missing]} { return "" }
    set missing [dict get $record missing]
    foreach f $args {
        if {[dict exists $missing $f]} { return [dict get $missing $f] }
        set top [lindex [split $f .] 0]
        if {[dict exists $missing $top]} { return [dict get $missing $top] }
    }
    return ""
}

# da::model::cell value format record field...
#
# Returns a cell: the value in FORMAT (a command prefix such as
# da::units::bytes), or the dash and the reason of the first missing
# field. With no reason, the dash has the reason "no value in this sample".
proc da::model::cell {value format record args} {
    if {$value ne ""} {
        return [list [{*}$format $value] ""]
    }
    set why [reason $record {*}$args]
    if {$why eq ""} { set why "no value in this sample" }
    return [list - $why]
}

# da::model::series ring back ?count?
#
# Returns a dict of series for the charts: cpu (%), mem (bytes used), rx
# and tx (bytes/s of all interfaces but loopback), dread and dwrite
# (bytes/s of all disks), gpu (busy % of the first GPU), and temp (mC of
# the hottest sensor). An empty value stays empty.
proc da::model::series {ring back {count 60}} {
    set n [da::ring::size $ring]
    if {$n == 0} {
        return [dict create cpu {} mem {} rx {} tx {} dread {} dwrite {} gpu {} temp {}]
    }
    set out [dict create]
    dict set out cpu [da::ring::values $ring {rates cpu total} $count $back]
    dict set out mem [da::ring::values $ring {record mem used} $count $back]
    set nets [da::ring::values $ring {rates net} $count $back]
    set rx {}
    set tx {}
    foreach d $nets {
        set r ""
        set t ""
        dict for {i v} $d {
            if {[string match lo* $i] || $i eq "Loopback"} continue
            if {[dict get $v rx_bps] ne ""} { set r [expr {($r eq "" ? 0 : $r) + [dict get $v rx_bps]}] }
            if {[dict get $v tx_bps] ne ""} { set t [expr {($t eq "" ? 0 : $t) + [dict get $v tx_bps]}] }
        }
        lappend rx $r
        lappend tx $t
    }
    dict set out rx $rx
    dict set out tx $tx
    set dr {}
    set dw {}
    foreach d [da::ring::values $ring {rates disks} $count $back] {
        set r ""
        set w ""
        dict for {i v} $d {
            if {[dict get $v read_bps] ne ""} { set r [expr {($r eq "" ? 0 : $r) + [dict get $v read_bps]}] }
            if {[dict get $v write_bps] ne ""} { set w [expr {($w eq "" ? 0 : $w) + [dict get $v write_bps]}] }
        }
        lappend dr $r
        lappend dw $w
    }
    dict set out dread $dr
    dict set out dwrite $dw
    set gpu {}
    foreach g [da::ring::values $ring {record gpus} $count $back] {
        set v ""
        dict for {id d} $g {
            if {[dict exists $d busy_pct]} { set v [dict get $d busy_pct]; break }
        }
        lappend gpu $v
    }
    dict set out gpu $gpu
    set temp {}
    foreach s [da::ring::values $ring {record sensors} $count $back] {
        set v ""
        dict for {k d} $s {
            if {[dict get $d kind] eq "temp" && ($v eq "" || [dict get $d value] > $v)} {
                set v [dict get $d value]
            }
        }
        lappend temp $v
    }
    dict set out temp $temp
    return $out
}

# da::model::numbers list
#
# Returns the values of a series with each empty value as 0, for a chart.
proc da::model::numbers {values} {
    return [lmap v $values {expr {$v eq "" ? 0 : $v}}]
}
