# What this shows: the macOS tab: thermal pressure, P and E clusters, and energy impact by process.
# APIs: frame, label, canvas meter, ztk::class for the level of the pressure.
# Platforms: each with ztk. A source on a Mac needs ztcl#1414 (G2); the fake source fills it anywhere.
# SPDX-License-Identifier: MIT

# The macOS tab (docs/dev/spec.md, sections 3.5 and 12, item 34).

namespace eval da::tk::views::macos {
    namespace export build render
}

proc da::tk::views::macos::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.top cards
    set t [da::tk::w frame $path.top.th card]
    da::tk::L $t.t section "THERMAL PRESSURE"
    da::tk::L $t.v {pill info} "-"
    da::tk::L $t.why reason "Nominal, fair, serious, or critical, from the notification com.apple.system.thermalpressurelevel."
    $t.why configure -wraplength 280 -justify left
    set c [da::tk::w frame $path.top.cl card]
    da::tk::L $c.t section "CLUSTERS"
    da::tk::w frame $c.rows col
    da::tk::w frame $path.en list
    ztk::class $path.en add grow
    da::tk::w frame $path.en.h thead
    foreach {c t w a} {pid PID 7 e name NAME 24 w mw "ENERGY IMPACT" 13 e cpu CPU% 7 e} {
        da::tk::L $path.en.h.$c "" $t -width $w -anchor $a
    }
}

proc da::tk::views::macos::Cluster {r} {
    da::tk::w frame $r row
    da::tk::L $r.n muted "" -width 12
    da::tk::w canvas $r.m spark -width 160 -height 10 -highlightthickness 0 -borderwidth 0
    da::tk::L $r.v num "" -width 6 -anchor e
}

proc da::tk::views::macos::Row {r} {
    da::tk::w frame $r tr
    da::tk::L $r.pid num "" -width 7 -anchor e
    da::tk::L $r.name mono "" -width 24
    da::tk::L $r.mw num "" -width 13 -anchor e
    da::tk::L $r.cpu {num muted} "" -width 7 -anchor e
}

proc da::tk::views::macos::render {path ctx} {
    set r [dict get $ctx record]
    set rates [dict get $ctx rates]
    set th [da::model::macos::thermal $r]
    $path.top.th.v configure -text [dict get $th value]
    ztk::class $path.top.th.v set pill [expr {[dict get $th level] eq "" ? "info" : [dict get $th level]}]
    if {[dict get $th reason] ne ""} { $path.top.th.why configure -text [dict get $th reason] }
    set cl [da::model::macos::clusters $r $rates]
    foreach w [da::tk::pool $path.top.cl.rows c [llength $cl] da::tk::views::macos::Cluster] x $cl {
        $w.n configure -text "[dict get $x name] ([dict get $x cores])"
        $w.v configure -text [dict get $x text]
        set p [dict get $x pct]
        da::tk::chart::meter $w.m [expr {$p eq "" ? 0 : $p / 100.0}]
    }
    set en [da::model::macos::energy $r $rates 12]
    foreach w [da::tk::pool $path.en r [llength $en] da::tk::views::macos::Row] x $en {
        $w.pid configure -text [dict get $x pid]
        $w.name configure -text [dict get $x name]
        $w.mw configure -text [dict get $x text]
        $w.cpu configure -text [dict get $x cpu]
    }
}
