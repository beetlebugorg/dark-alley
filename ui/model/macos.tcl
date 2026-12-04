# What this shows: the view model of the macOS tab: P and E cores, energy impact, and thermal pressure.
# APIs: Tcl core only: dict, lsort, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each. The fake source fills it anywhere; a source on a Mac needs G2.
# SPDX-License-Identifier: MIT

# The macOS tab (docs/dev/spec.md, sections 3.5 and 12, item 23).
#
# `thermal` returns the thermal pressure: nominal, fair, serious, or
# critical, with the level of its color. `clusters` returns the busy
# percent of the P cores and of the E cores. `energy` returns the
# processes with the most energy impact, in mW from the counter
# ri_billed_energy of proc_pid_rusage.

namespace eval da::model::macos {
    namespace export thermal clusters energy
}

# da::model::macos::thermal record
#
# Returns {value V level L reason R}.
proc da::model::macos::thermal {r} {
    set t [da::model::get $r os_extra macos thermal]
    if {$t eq ""} {
        set why [da::model::reason $r os_extra.macos.thermal os_extra]
        return [dict create value - level "" reason [expr {$why eq "" ? "no thermal pressure in this sample" : $why}]]
    }
    set level [dict get {nominal ok fair warn serious bad critical bad} $t]
    return [dict create value $t level $level reason ""]
}

# da::model::macos::clusters record rates
#
# Returns a list of {name N cores C pct PCT text T}.
proc da::model::macos::clusters {r rates} {
    set out {}
    set pcts [da::model::get $rates cpu cores]
    foreach {k name} {p "P cores" e "E cores"} {
        set ids [da::model::get $r cpu kinds $k]
        if {![llength $ids]} continue
        set sum 0.0
        set n 0
        foreach i $ids {
            set v [lindex $pcts $i]
            if {$v ne ""} { set sum [expr {$sum + $v}]; incr n }
        }
        set pct [expr {$n ? $sum / $n : ""}]
        lappend out [dict create name $name cores [llength $ids] pct $pct text [da::units::pct $pct]]
    }
    return $out
}

# da::model::macos::energy record rates ?count?
#
# Returns the COUNT processes with the most energy impact (default 10):
# {{pid name mw text cpu} ...}.
proc da::model::macos::energy {r rates {count 10}} {
    set rows {}
    foreach row [da::model::procs::rows $r $rates] {
        set key [dict get $row key]
        set mw [da::model::get $rates procs $key energy_mw]
        if {$mw eq ""} continue
        lappend rows [list $mw [dict create pid [dict get $row pid] name [dict get $row name] \
            mw $mw text [da::units::power $mw] cpu [da::units::pct [dict get $row cpu] 1]]]
    }
    set out {}
    foreach x [lrange [lsort -real -decreasing -index 0 $rows] 0 $count-1] {
        lappend out [lindex $x 1]
    }
    return $out
}
