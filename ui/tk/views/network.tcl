# What this shows: the network view: the bytes and the packets of each interface, with a sparkline.
# APIs: frame, label, canvas, ui/tk/charts.tcl spark and lines.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The network view (docs/dev/spec.md, sections 3.5, view 6, and 12, item 31).

namespace eval da::tk::views::network {
    namespace export build render
}

proc da::tk::views::network::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.chart card
    da::tk::L $path.chart.t section "IN AND OUT, ALL INTERFACES BUT LOOPBACK, LAST 60 SAMPLES"
    da::tk::w canvas $path.chart.c spark -height 80 -width 300 -highlightthickness 0 -borderwidth 0
    da::tk::w frame $path.list list
    ztk::class $path.list add grow
    da::tk::w frame $path.list.h thead
    foreach {c t w a} {name INTERFACE 14 w rx IN 11 e tx OUT 11 e rxp "PKTS IN" 9 e txp "PKTS OUT" 9 e trx "TOTAL IN" 10 e ttx "TOTAL OUT" 10 e sp "IN, 60 S" 0 w} {
        set l [da::tk::L $path.list.h.$c "" $t -width $w -anchor $a]
        if {$w == 0} { ztk::class $l add grow }
    }
}

proc da::tk::views::network::Row {r} {
    da::tk::w frame $r tr
    da::tk::L $r.name mono "" -width 14
    da::tk::L $r.rx num "" -width 11 -anchor e
    da::tk::L $r.tx num "" -width 11 -anchor e
    da::tk::L $r.rxp {num muted} "" -width 9 -anchor e
    da::tk::L $r.txp {num muted} "" -width 9 -anchor e
    da::tk::L $r.trx {num muted} "" -width 10 -anchor e
    da::tk::L $r.ttx {num muted} "" -width 10 -anchor e
    da::tk::w canvas $r.sp spark -width 120 -height 18 -highlightthickness 0 -borderwidth 0
}

proc da::tk::views::network::render {path ctx} {
    set r [dict get $ctx record]
    set s [dict get $ctx series]
    da::tk::chart::lines $path.chart.c [list [list s3 [dict get $s rx] in 1] [list s5 [dict get $s tx] out]] \
        -fmt {apply {v {da::units::rate $v}}} -right 64
    set ifs [da::model::network::interfaces $r [dict get $ctx rates]]
    set hist [da::ring::values [dict get $ctx ring] {rates net} 30 [dict get $ctx behind]]
    foreach w [da::tk::pool $path.list r [llength $ifs] da::tk::views::network::Row] i $ifs {
        $w.name configure -text [dict get $i name]
        foreach {k f} {rx rx tx tx rxp rxp txp txp trx total_rx ttx total_tx} { $w.$k configure -text [dict get $i $f] }
        set name [dict get $i name]
        set sp [lmap h $hist {expr {[dict exists $h $name rx_bps] ? [dict get $h $name rx_bps] : ""}}]
        if {[llength $sp] > 1} { da::tk::chart::spark $w.sp $sp -color s3 -dot 0 }
        ztk::class $w [expr {[dict get $i loopback] ? "add" : "remove"}] dim
    }
}
