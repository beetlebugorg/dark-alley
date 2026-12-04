# What this shows: the CPU view: a meter and a sparkline for each core, in P and E groups.
# APIs: frame, label, canvas, flex-wrap of a stylesheet, ui/tk/charts.tcl meter and spark.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The CPU view (docs/dev/spec.md, sections 3.5, view 3, and 12, item 30).
#
# The head has the total, user, system, and iowait percent, the load
# average, and the average frequency. On macOS and on a hybrid Intel CPU
# the P cores and the E cores are two groups. Each core has a meter, its
# percent, its frequency, and a sparkline of the last 30 samples.

namespace eval da::tk::views::cpu {
    namespace export build render
}

proc da::tk::views::cpu::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.stats stats
    da::tk::L $path.model {mono muted} ""
    da::tk::w frame $path.chart card
    da::tk::L $path.chart.t section "TOTAL CPU, LAST 60 SAMPLES"
    da::tk::w canvas $path.chart.c spark -height 70 -width 300 -highlightthickness 0 -borderwidth 0
    da::tk::w frame $path.groups col
}

proc da::tk::views::cpu::Group {g} {
    da::tk::w frame $g col
    da::tk::L $g.t section ""
    da::tk::w frame $g.cores cores
}

proc da::tk::views::cpu::Core {c} {
    da::tk::w frame $c core
    da::tk::w frame $c.h row
    da::tk::L $c.h.n {mono muted} ""
    da::tk::w frame $c.h.g grow
    da::tk::L $c.h.v {num strong} ""
    da::tk::w canvas $c.m spark -width 96 -height 8 -highlightthickness 0 -borderwidth 0
    da::tk::w canvas $c.sp spark -width 96 -height 20 -highlightthickness 0 -borderwidth 0
    da::tk::L $c.f faint ""
}

proc da::tk::views::cpu::render {path ctx} {
    set r [dict get $ctx record]
    set rates [dict get $ctx rates]
    da::tk::stats $path.stats [da::model::cpu::summary $r $rates]
    $path.model configure -text [da::model::get $r host model]
    da::tk::chart::lines $path.chart.c [list [list s1 [dict get $ctx series cpu] "" 1]] -max 100 \
        -legend 0 -fmt {apply {v {format %.0f%% $v}}}
    set groups [da::model::cpu::groups $r $rates]
    set gw [da::tk::pool $path.groups g [llength $groups] da::tk::views::cpu::Group]
    # The series of each core, from the ring.
    set ring [dict get $ctx ring]
    set hist [da::ring::values $ring {rates cpu cores} 30 [dict get $ctx behind]]
    foreach g $gw group $groups {
        $g.t configure -text [dict get $group title]
        set cores [dict get $group cores]
        set cw [da::tk::pool $g.cores c [llength $cores] da::tk::views::cpu::Core]
        foreach c $cw core $cores {
            set i [dict get $core index]
            $c.h.n configure -text "[string toupper [dict get $core kind]]$i"
            $c.h.v configure -text [dict get $core text]
            $c.f configure -text [expr {[dict get $core freq] eq "" ? " " : [dict get $core freq]}]
            set pct [dict get $core pct]
            set level [expr {$pct eq "" ? "" : ($pct >= 90 ? "bad" : ($pct >= 70 ? "warn" : ""))}]
            da::tk::chart::meter $c.m [expr {$pct eq "" ? 0 : $pct / 100.0}] $level
            set s [lmap h $hist {lindex $h $i}]
            if {[llength $s] > 1} {
                da::tk::chart::spark $c.sp $s -max 100 -dot 0 -color [expr {[dict get $core kind] eq "e" ? "s3" : "s1"}]
            }
            ztk::class $c set core {*}[dict get $core kind]
        }
    }
}
