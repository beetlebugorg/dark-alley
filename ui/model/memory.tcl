# What this shows: the view model of the memory view: the parts of the memory and the top users.
# APIs: Tcl core only: dict, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The memory view (docs/dev/spec.md, sections 3.5, view 4, and 12, item 21).
#
# `parts` returns the segments of the bar of the memory: used, cache,
# compressed (macOS), and free, each with a color key of app.css. `stats`
# returns the stats of the head, and `top` the 10 processes with the most
# memory.

namespace eval da::model::memory {
    namespace export parts stats top
}

# da::model::memory::parts record
#
# Returns a list of {label L bytes B color KEY text T}, or an empty list
# with no memory field.
proc da::model::memory::parts {r} {
    if {![dict exists $r mem total]} { return {} }
    set m [dict get $r mem]
    set total [dict get $m total]
    set used [da::model::get $m used]
    set cached [da::model::get $m cached]
    set comp [da::model::get $m compressed]
    set out {}
    set app [expr {$used eq "" ? 0 : $used}]
    if {$comp ne ""} { set app [expr {max(0, $app - $comp)}] }
    lappend out [dict create label "In use" bytes $app color s1 text [da::units::bytes $app]]
    if {$comp ne ""} {
        lappend out [dict create label Compressed bytes $comp color s4 text [da::units::bytes $comp]]
    }
    if {$cached ne ""} {
        lappend out [dict create label Cache bytes $cached color s3 text [da::units::bytes $cached]]
    }
    set free [expr {max(0, $total - ($used eq "" ? 0 : $used) - ($cached eq "" ? 0 : $cached))}]
    lappend out [dict create label Free bytes $free color track text [da::units::bytes $free]]
    return $out
}

# da::model::memory::stats record
#
# Returns a list of {caption C value V reason R}.
proc da::model::memory::stats {r} {
    set out {}
    foreach {k cap} {total TOTAL used USED avail AVAILABLE cached CACHE swap_used "SWAP USED" swap_total "SWAP SIZE" compressed COMPRESSED} {
        if {$k eq "compressed" && [da::model::get $r os] ne "macos"} continue
        lassign [da::model::cell [da::model::get $r mem $k] {da::units::bytes} $r mem.$k mem] v why
        lappend out [dict create caption $cap value $v reason $why]
    }
    return $out
}

# da::model::memory::top record rates ?count?
#
# Returns the rows of the COUNT processes with the most memory.
proc da::model::memory::top {r rates {count 10}} {
    set rows [da::model::procs::rows $r $rates]
    return [dict get [da::model::procs::view $rows [list -sort mem -count $count]] rows]
}
