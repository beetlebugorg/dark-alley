# What this shows: the memory view: a stacked bar of the parts of the memory, and the top users.
# APIs: frame, label, canvas, ui/tk/charts.tcl stack and lines.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The memory view (docs/dev/spec.md, sections 3.5, view 4, and 12, item 31).

namespace eval da::tk::views::memory {
    namespace export build render
}

proc da::tk::views::memory::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.stats stats
    da::tk::w frame $path.bar card
    da::tk::L $path.bar.t section "MEMORY BY PART"
    da::tk::w canvas $path.bar.c spark -height 18 -width 400 -highlightthickness 0 -borderwidth 0
    da::tk::w frame $path.bar.lg legend
    da::tk::w frame $path.chart card
    da::tk::L $path.chart.t section "MEMORY IN USE, LAST 60 SAMPLES"
    da::tk::w canvas $path.chart.c spark -height 70 -width 300 -highlightthickness 0 -borderwidth 0
    da::tk::w frame $path.list list
    ztk::class $path.list add grow
    da::tk::w frame $path.list.h thead
    foreach {c t w a} {pid PID 7 e name NAME 24 w user USER 10 w mem MEMORY 10 e vsz VIRTUAL 10 e} {
        da::tk::L $path.list.h.$c "" $t -width $w -anchor $a
    }
}

proc da::tk::views::memory::Legend {l} {
    da::tk::w frame $l lg
    da::tk::w frame $l.s swatch -width 10 -height 10
    da::tk::L $l.n muted ""
    da::tk::L $l.v mono ""
}

proc da::tk::views::memory::Row {r} {
    da::tk::w frame $r tr
    da::tk::L $r.pid num "" -width 7 -anchor e
    da::tk::L $r.name mono "" -width 24
    da::tk::L $r.user {mono muted} "" -width 10
    da::tk::L $r.mem num "" -width 10 -anchor e
    da::tk::L $r.vsz {num muted} "" -width 10 -anchor e
}

proc da::tk::views::memory::render {path ctx} {
    set r [dict get $ctx record]
    da::tk::stats $path.stats [da::model::memory::stats $r]
    set parts [da::model::memory::parts $r]
    set segs {}
    foreach p $parts { lappend segs [list [dict get $p bytes] [dict get $p color]] }
    da::tk::chart::stack $path.bar.c $segs
    set lw [da::tk::pool $path.bar.lg l [llength $parts] da::tk::views::memory::Legend]
    foreach l $lw p $parts {
        ztk::class $l.s set swatch [dict get $p color]
        $l.n configure -text [dict get $p label]
        $l.v configure -text [dict get $p text]
    }
    set total [da::model::get $r mem total]
    da::tk::chart::lines $path.chart.c [list [list s2 [dict get $ctx series mem] "" 1]] \
        {*}[expr {$total eq "" ? "" : [list -max $total]}] -legend 0 -fmt {apply {v {da::units::bytes $v}}} -right 64
    set top [da::model::memory::top $r [dict get $ctx rates] 10]
    set rows [da::tk::pool $path.list r [llength $top] da::tk::views::memory::Row]
    foreach w $rows row $top {
        $w.pid configure -text [dict get $row pid]
        $w.name configure -text [dict get $row name]
        $w.user configure -text [dict get $row user]
        $w.mem configure -text [da::units::bytes [dict get $row mem]]
        $w.vsz configure -text [da::units::bytes [dict get $row vsz]]
        da::tk::clickable $w [list da::ui::intent drill [dict get $row key] [dict get $row name]]
    }
}
