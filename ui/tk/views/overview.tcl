# What this shows: the overview view: the top processes and the charts of the last 60 s.
# APIs: frame, label, canvas, ztk::class, flex, ui/tk/charts.tcl.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The overview (docs/dev/spec.md, sections 3.5, view 1, and 12, item 30).
#
# The tiles are in the window. This view has the 10 processes with the
# most CPU, as rows of a list, and two charts: CPU and memory, and the
# network and the disks, both of the last 60 samples.

namespace eval da::tk::views::overview {
    namespace export build render
}

proc da::tk::views::overview::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.list list
    ztk::class $path.list add grow
    da::tk::w frame $path.list.h thead
    foreach {c t w a} {pid PID 7 e name NAME 22 w user USER 10 w cpu CPU% 6 e mem MEMORY 9 e trend "TREND, 60 S" 0 w} {
        set l [da::tk::L $path.list.h.$c "" $t -width $w -anchor $a]
        if {$w == 0} { $l configure -width 0; ztk::class $l add grow }
    }
    bind $path.list <Configure> da::ui::redraw
    da::tk::w frame $path.cards cards
    foreach {id title} {cpu "CPU AND MEMORY, LAST 60 SAMPLES" io "NETWORK AND DISKS, LAST 60 SAMPLES"} {
        set c [da::tk::w frame $path.cards.$id card]
        da::tk::L $c.t section $title
        da::tk::w canvas $c.c spark -height 96 -width 300 -highlightthickness 0 -borderwidth 0
    }
}

# The count of rows that fit in the list, up to 10, so that the list
# shows no half row (da#57).
proc da::tk::views::overview::Fit {path} {
    set h [winfo height $path.list]
    if {$h <= 1} { return 10 }
    set rh [expr {[winfo exists $path.list.r0] ? [winfo reqheight $path.list.r0] : 26}]
    set room [expr {$h - [winfo reqheight $path.list.h] - 8}]
    return [expr {max(1, min(10, $room / max(1, $rh)))}]
}

# Makes one row of the list of top processes.
proc da::tk::views::overview::Row {r} {
    da::tk::w frame $r tr
    da::tk::L $r.pid num "" -width 7 -anchor e
    da::tk::L $r.name mono "" -width 22
    da::tk::L $r.user {mono muted} "" -width 10
    da::tk::L $r.cpu num "" -width 6 -anchor e
    da::tk::L $r.mem num "" -width 9 -anchor e
    da::tk::w canvas $r.sp spark -width 140 -height 18 -highlightthickness 0 -borderwidth 0
}

proc da::tk::views::overview::render {path ctx} {
    set r [dict get $ctx record]
    set rates [dict get $ctx rates]
    set top [lrange [da::model::overview::top $r $rates 10] 0 [Fit $path]-1]
    set rows [da::tk::pool $path.list r [llength $top] da::tk::views::overview::Row]
    set sel [da::model::session::selected [dict get $ctx session] overview]
    foreach w $rows row $top {
        $w.pid configure -text [dict get $row pid]
        $w.name configure -text [dict get $row name]
        $w.user configure -text [dict get $row user]
        $w.cpu configure -text [da::units::pct [dict get $row cpu] 1]
        $w.mem configure -text [da::units::bytes [dict get $row mem]]
        set s [da::ring::proc_series [dict get $ctx ring] [dict get $row key] cpu 60]
        if {[llength $s] > 1} { da::tk::chart::spark $w.sp $s -color accent } else { $w.sp delete chart }
        ztk::class $w [expr {[dict get $row key] eq $sel ? "add" : "remove"}] selected
        set key [dict get $row key]
        da::tk::clickable $w [list da::ui::intent select overview $key] \
            [list da::ui::intent drill $key [dict get $row name]]
    }
    set series [dict get $ctx series]
    set total [da::model::get $r mem total]
    set mem [lmap v [dict get $series mem] {expr {$v eq "" || $total eq "" || $total == 0 ? "" : 100.0 * $v / $total}}]
    da::tk::chart::lines $path.cards.cpu.c [list [list s1 [dict get $series cpu] "CPU %" 1] [list s2 $mem "memory %"]] \
        -max 100 -fmt {apply {v {format %.0f%% $v}}}
    set rx [dict get $series rx]
    set tx [dict get $series tx]
    set dr [dict get $series dread]
    set dw [dict get $series dwrite]
    set disk {}
    foreach a $dr b $dw { lappend disk [expr {($a eq "" ? 0 : $a) + ($b eq "" ? 0 : $b)}] }
    da::tk::chart::lines $path.cards.io.c [list [list s3 $rx "net in" 1] [list s5 $tx "net out"] [list s4 $disk "disk"]] \
        -fmt {apply {v {da::units::rate $v}}} -right 64
}
