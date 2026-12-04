# What this shows: the sensors and power view: temperatures, fans, the battery, and energy.
# APIs: frame, label, canvas, ui/tk/charts.tcl meter, ztk::class for the levels.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The sensors and power view (docs/dev/spec.md, sections 3.5, view 8, and
# 12, item 32). A group that the source cannot read shows the reason.

namespace eval da::tk::views::sensors {
    namespace export build render
}

proc da::tk::views::sensors::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.groups cards
    foreach id {temp fan power} {
        set c [da::tk::w frame $path.groups.$id card]
        da::tk::L $c.t section ""
        da::tk::w frame $c.rows col
        da::tk::L $c.why reason ""
        $c.why configure -wraplength 240 -justify left
    }
    da::tk::w frame $path.power cards
    da::tk::w frame $path.power.bat card
    da::tk::L $path.power.bat.t section "BATTERY"
    da::tk::w frame $path.power.bat.stats stats
    da::tk::L $path.power.bat.why reason ""
    da::tk::w frame $path.power.en card
    da::tk::L $path.power.en.t section "ENERGY COUNTERS, AS POWER"
    da::tk::w frame $path.power.en.rows col
    da::tk::L $path.power.en.why reason ""
}

proc da::tk::views::sensors::Row {r} {
    da::tk::w frame $r row
    da::tk::L $r.n muted "" -width 18
    da::tk::w canvas $r.m spark -width 90 -height 8 -highlightthickness 0 -borderwidth 0
    da::tk::L $r.v num "" -width 9 -anchor e
}

proc da::tk::views::sensors::render {path ctx} {
    set r [dict get $ctx record]
    foreach g [da::model::sensors::groups $r] {
        set c $path.groups.[dict get $g kind]
        $c.t configure -text [dict get $g title]
        set rows [dict get $g rows]
        foreach w [da::tk::pool $c.rows r [llength $rows] da::tk::views::sensors::Row] x $rows {
            $w.n configure -text [dict get $x label]
            $w.v configure -text [dict get $x text]
            set level [dict get $x level]
            ztk::class $w.v set num level {*}$level
            switch -- [dict get $g kind] {
                temp { da::tk::chart::meter $w.m [expr {[dict get $x value] / 105000.0}] [expr {$level eq "ok" ? "" : $level}] }
                fan { da::tk::chart::meter $w.m [expr {[dict get $x value] / 5000.0}] }
                default { $w.m delete chart }
            }
        }
        $c.why configure -text [dict get $g reason]
    }
    set p [da::model::sensors::power $r [dict get $ctx rates]]
    da::tk::stats $path.power.bat.stats [dict get $p battery]
    $path.power.bat.why configure -text [dict get $p battery_reason]
    set en [dict get $p energy]
    foreach w [da::tk::pool $path.power.en.rows r [llength $en] da::tk::views::sensors::Row] x $en {
        $w.n configure -text [dict get $x name]
        $w.v configure -text [dict get $x text]
        $w.m delete chart
    }
    $path.power.en.why configure -text [dict get $p energy_reason]
}
