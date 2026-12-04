# What this shows: the view model of the GPU view: each GPU, its engines, and its processes.
# APIs: Tcl core only: dict, lsort, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The GPU view (docs/dev/spec.md, sections 3.5, view 7, and 12, item 22).
#
# `gpus` returns one card for each GPU: the stats, the engines, and the
# processes that use it, the busiest first. A stat that the source cannot
# read gives the dash and the reason. With no GPU, `gpus` is empty and
# `none` gives the reason.

namespace eval da::model::gpu {
    namespace export gpus none
}

# da::model::gpu::none record
#
# Returns the reason of an empty GPU view.
proc da::model::gpu::none {r} {
    set why [da::model::reason $r gpus gpus.nvidia]
    if {$why ne ""} { return $why }
    return "the source found no GPU"
}

# da::model::gpu::gpus record rates
#
# Returns a list of {id I name N vendor V busy PCT stats {{caption value
# reason} ...} engines {{name pct text} ...} procs {{pid name pct text mem} ...}}.
proc da::model::gpu::gpus {r rates} {
    set out {}
    # The names of the processes, by PID.
    set names [dict create]
    if {[dict exists $r procs]} {
        set cols [dict get $r procs cols]
        set ipid [lsearch -exact $cols pid]
        set iname [lsearch -exact $cols name]
        foreach row [dict get $r procs rows] {
            dict set names [lindex $row $ipid] [lindex $row $iname]
        }
    }
    dict for {id g} [da::model::get $r gpus] {
        set stats {}
        set busy [da::model::get $g busy_pct]
        foreach {k cap fmt} {
            busy_pct BUSY da::units::pct
            mem_used "MEMORY USED" da::units::bytes
            mem_total "MEMORY SIZE" da::units::bytes
            temp_mc TEMPERATURE da::units::temp
            power_mw POWER da::units::power
        } {
            lassign [da::model::cell [da::model::get $g $k] $fmt $r gpus.$id.$k] v why
            if {$v eq "-" && [dict exists $g reason]} {
                set why [dict get $g reason]
            } elseif {$why eq "no value in this sample"} {
                set why "[da::model::get $g vendor] gives no [string tolower $cap] through this source"
            }
            lappend stats [dict create caption $cap value $v reason $why]
        }
        set engines {}
        dict for {e pct} [da::model::get $g engines] {
            lappend engines [dict create name $e pct $pct text [da::units::pct $pct]]
        }
        set procs {}
        dict for {pid p} [da::model::get $g procs] {
            set pct [da::model::get $rates gpus $id procs $pid]
            lappend procs [dict create pid $pid name [expr {[dict exists $names $pid] ? [dict get $names $pid] : "-"}] \
                pct $pct text [da::units::pct $pct] mem [da::units::bytes [da::model::get $p mem]]]
        }
        set procs [lsort -command [list da::model::gpu::ByPct] $procs]
        lappend out [dict create id $id name [da::model::get $g name] vendor [da::model::get $g vendor] \
            busy $busy stats $stats engines $engines procs $procs]
    }
    return $out
}

# The busiest first; an empty percent last.
proc da::model::gpu::ByPct {a b} {
    set x [dict get $a pct]
    set y [dict get $b pct]
    if {$x eq "" && $y eq ""} { return [expr {[dict get $a pid] - [dict get $b pid]}] }
    if {$x eq ""} { return 1 }
    if {$y eq ""} { return -1 }
    if {$x > $y} { return -1 }
    if {$x < $y} { return 1 }
    return [expr {[dict get $a pid] - [dict get $b pid]}]
}
