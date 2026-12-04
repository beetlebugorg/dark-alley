# What this shows: the view model of the Windows tab: services, GPU engines per process, and handles.
# APIs: Tcl core only: dict, lsort, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each. The fake source fills it anywhere; a source on Windows needs G3.
# SPDX-License-Identifier: MIT

# The Windows tab (docs/dev/spec.md, sections 3.5 and 12, item 23).
#
# `services` returns each service with its state, its start mode, and the
# name of its process. `gpu_engines` returns the processes that use a
# GPU with the engine of each, as Task Manager shows them: 3D, Copy,
# VideoDecode, VideoEncode, or Compute. `handles` returns the processes
# with the most handles.

namespace eval da::model::windows {
    namespace export services gpu_engines handles
}

# da::model::windows::services record
#
# Returns a list of {name display state start pid process}, the running
# services first.
proc da::model::windows::services {r} {
    set names [dict create]
    if {[dict exists $r procs]} {
        set cols [dict get $r procs cols]
        set ipid [lsearch -exact $cols pid]
        set iname [lsearch -exact $cols name]
        foreach row [dict get $r procs rows] {
            dict set names [lindex $row $ipid] [lindex $row $iname]
        }
    }
    set rows {}
    dict for {name v} [da::model::get $r os_extra windows services] {
        set pid [da::model::get $v pid]
        set state [da::model::get $v state]
        lappend rows [list [expr {$state eq "running" ? 0 : 1}] $name [dict create name $name \
            display [da::model::get $v display] state $state start [da::model::get $v start] \
            pid [expr {$pid eq "" || $pid == 0 ? "-" : $pid}] \
            process [expr {[dict exists $names $pid] ? [dict get $names $pid] : "-"}]]]
    }
    set out {}
    foreach x [lsort -integer -index 0 [lsort -dictionary -index 1 $rows]] {
        lappend out [lindex $x 2]
    }
    return $out
}

# da::model::windows::gpu_engines record rates
#
# Returns {{pid name engine pct text mem card} ...}, the busiest first.
proc da::model::windows::gpu_engines {r rates} {
    set out {}
    foreach g [da::model::gpu::gpus $r $rates] {
        set id [dict get $g id]
        foreach p [dict get $g procs] {
            set engine [da::model::get $r gpus $id procs [dict get $p pid] engine]
            lappend out [dict merge $p [dict create card $id engine [expr {$engine eq "" ? "-" : $engine}]]]
        }
    }
    return [lsort -command da::model::gpu::ByPct $out]
}

# da::model::windows::handles record rates ?count?
#
# Returns the COUNT processes with the most handles (default 10).
proc da::model::windows::handles {r rates {count 10}} {
    set rows {}
    foreach row [da::model::procs::rows $r $rates] {
        if {[dict get $row handles] eq ""} continue
        lappend rows [list [dict get $row handles] $row]
    }
    set out {}
    foreach x [lrange [lsort -integer -decreasing -index 0 $rows] 0 $count-1] {
        lappend out [lindex $x 1]
    }
    return $out
}
