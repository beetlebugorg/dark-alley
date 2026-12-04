# What this shows: the view model of the CPU view: each core, P and E groups, frequency, and load.
# APIs: Tcl core only: dict, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The CPU view (docs/dev/spec.md, sections 3.5, view 3, and 12, item 19).
#
# `groups` returns the cores in groups. On macOS and on a hybrid Intel
# CPU the record has `kinds`: the P cores and the E cores form two
# groups. Else all cores form one group. A core is a dict: index, pct (the
# busy percent, or ""), text, freq (text), and kind (p, e, or "").
#
# `summary` returns the stats of the head of the view: the total, user,
# system, and iowait percent, the load average, and the model.

namespace eval da::model::cpu {
    namespace export groups summary
}

# da::model::cpu::groups record rates
#
# Returns a list of {title TITLE cores {CORE ...}}.
proc da::model::cpu::groups {r rates} {
    set pcts [da::model::get $rates cpu cores]
    set freqs [da::model::get $r cpu freq]
    set kinds [da::model::get $r cpu kinds]
    set n [llength [da::model::get $r cpu cores]]
    if {$n == 0} { set n [llength $pcts] }
    set cores {}
    for {set i 0} {$i < $n} {incr i} {
        set kind ""
        if {[dict exists $kinds p] && $i in [dict get $kinds p]} { set kind p }
        if {[dict exists $kinds e] && $i in [dict get $kinds e]} { set kind e }
        set pct [lindex $pcts $i]
        set f [lindex $freqs $i]
        lappend cores [dict create index $i pct $pct text [da::units::pct $pct] \
            freq [expr {$f eq "" ? "" : [da::units::freq $f]}] kind $kind]
    }
    set p {}
    set e {}
    foreach c $cores {
        switch -- [dict get $c kind] {
            p { lappend p $c }
            e { lappend e $c }
        }
    }
    if {[llength $p] && [llength $e]} {
        return [list \
            [dict create title "PERFORMANCE CORES ([llength $p])" kind p cores $p] \
            [dict create title "EFFICIENCY CORES ([llength $e])" kind e cores $e]]
    }
    return [list [dict create title "CORES ($n)" kind "" cores $cores]]
}

# da::model::cpu::summary record rates
#
# Returns a list of stats {caption C value V reason R}.
proc da::model::cpu::summary {r rates} {
    set out {}
    foreach {k cap} {total TOTAL user USER system SYSTEM iowait IOWAIT} {
        lassign [da::model::cell [da::model::get $rates cpu $k] {da::units::pct} $r cpu] v why
        lappend out [dict create caption $cap value $v reason $why]
    }
    set load [da::model::get $r cpu load]
    if {$load ne ""} {
        lappend out [dict create caption "LOAD 1, 5, 15 MIN" value [join [lmap l $load {format %.2f $l}] "  "] reason ""]
    } else {
        set why [da::model::reason $r cpu.load cpu]
        lappend out [dict create caption "LOAD 1, 5, 15 MIN" value - reason [expr {$why eq "" ? "no load average in this sample" : $why}]]
    }
    set freqs [da::model::get $r cpu freq]
    if {[llength $freqs]} {
        set avg [expr {[tcl::mathop::+ {*}$freqs] / double([llength $freqs])}]
        lappend out [dict create caption "AVG FREQUENCY" value [da::units::freq $avg] reason ""]
    } else {
        lappend out [dict create caption "AVG FREQUENCY" value - reason [expr {[da::model::reason $r cpu.freq] ne "" ? [da::model::reason $r cpu.freq] : "no frequency in this sample"}]]
    }
    return $out
}
