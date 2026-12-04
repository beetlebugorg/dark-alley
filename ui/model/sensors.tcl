# What this shows: the view model of the sensors and power view.
# APIs: Tcl core only: dict, lsort, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The sensors and power view (docs/dev/spec.md, sections 3.5, view 8, and
# 12, item 22).
#
# `groups` returns the sensors in three groups: temperatures, fans, and
# power. `power` returns the battery and the energy counters. A part that
# the source cannot read gives the dash and the reason.

namespace eval da::model::sensors {
    namespace export groups power
}

# da::model::sensors::groups record
#
# Returns a list of {title T kind K rows {{name label value text level} ...}
# reason R}.
proc da::model::sensors::groups {r} {
    set out {}
    set sensors [da::model::get $r sensors]
    foreach {kind title} {temp TEMPERATURES fan FANS power POWER} {
        set rows {}
        foreach name [lsort -dictionary [dict keys $sensors]] {
            set s [dict get $sensors $name]
            if {[dict get $s kind] ne $kind} continue
            set v [dict get $s value]
            switch -- $kind {
                temp { set text [da::units::temp $v]; set level [expr {$v >= 90000 ? "bad" : ($v >= 80000 ? "warn" : "ok")}] }
                fan { set text "[format %.0f $v] rpm"; set level "" }
                power { set text [da::units::power $v]; set level "" }
            }
            lappend rows [dict create name $name label [expr {[dict exists $s label] ? [dict get $s label] : $name}] \
                value $v text $text level $level]
        }
        set why ""
        if {![llength $rows]} {
            set why [da::model::reason $r sensors]
            if {$why eq ""} { set why "the source found no sensor of this kind" }
        }
        lappend out [dict create title $title kind $kind rows $rows reason $why]
    }
    return $out
}

# da::model::sensors::power record rates
#
# Returns {battery {caption value reason} ... energy {{name text} ...}
# energy_reason R battery_reason R}.
proc da::model::sensors::power {r rates} {
    set out [dict create battery {} energy {} battery_reason "" energy_reason ""]
    set b [da::model::get $r power battery]
    if {$b ne ""} {
        dict set out battery [list \
            [dict create caption CHARGE value [da::units::pct [da::model::get $b pct]] reason ""] \
            [dict create caption STATE value [expr {[da::model::get $b state] eq "" ? "-" : [dict get $b state]}] reason ""] \
            [dict create caption DRAW value [da::units::power [da::model::get $b power_mw]] reason ""]]
    } else {
        set why [da::model::reason $r power.battery power]
        dict set out battery_reason [expr {$why eq "" ? "the source found no battery" : $why}]
    }
    set e [da::model::get $rates energy]
    if {[dict size $e]} {
        set rows {}
        dict for {name mw} $e {
            lappend rows [dict create name $name text [da::units::power $mw] mw $mw]
        }
        dict set out energy $rows
    } else {
        set why [da::model::reason $r power.energy power]
        dict set out energy_reason [expr {$why eq "" ? "the source found no energy counter" : $why}]
    }
    return $out
}
