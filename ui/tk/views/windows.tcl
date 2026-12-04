# What this shows: the Windows tab: services in a ttk::treeview, GPU engines by process, and handles.
# APIs: ttk::treeview with columns, frame, label.
# Platforms: each with ztk. A source on Windows needs ztcl#1415 (G3); the fake source fills it anywhere.
# SPDX-License-Identifier: MIT

# The Windows tab (docs/dev/spec.md, sections 3.5 and 12, item 35).

namespace eval da::tk::views::windows {
    namespace export build render
}

proc da::tk::views::windows::build {path} {
    da::tk::w frame $path screen
    set s [da::tk::w frame $path.svc card]
    ztk::class $s add grow
    da::tk::L $s.t section "SERVICES"
    ttk::treeview $s.tv -columns {display state start pid process} -show headings -selectmode browse -height 10
    ztk::class $s.tv add grow
    foreach {c t w} {display NAME 220 state STATE 80 start START 80 pid PID 60 process PROCESS 140} {
        $s.tv heading $c -text $t -anchor w
        $s.tv column $c -width $w -anchor w -stretch [expr {$c eq "display"}]
    }
    da::tk::w frame $path.low cards
    set g [da::tk::w frame $path.low.gpu card]
    da::tk::L $g.t section "GPU ENGINE BY PROCESS"
    da::tk::w frame $g.rows col
    set h [da::tk::w frame $path.low.h card]
    da::tk::L $h.t section "HANDLES BY PROCESS"
    da::tk::w frame $h.rows col
}

# Makes one line of a table: PID, name, a tag, and a number. The tag is
# in a cell of a fixed width, so the numbers of the lines stay in one
# column whatever the width of the tag (da#63).
proc da::tk::views::windows::Line {r} {
    da::tk::w frame $r row
    da::tk::L $r.a num "" -width 7 -anchor e
    da::tk::L $r.b mono "" -width 20
    da::tk::w frame $r.cell tagcell
    da::tk::L $r.cell.c kind ""
    da::tk::L $r.d num "" -width 7 -anchor e
}

proc da::tk::views::windows::render {path ctx} {
    set r [dict get $ctx record]
    set rates [dict get $ctx rates]
    set tv $path.svc.tv
    set keep {}
    foreach x [da::model::windows::services $r] {
        set id [dict get $x name]
        lappend keep $id
        set values [list [dict get $x display] [dict get $x state] [dict get $x start] [dict get $x pid] [dict get $x process]]
        if {[$tv exists $id]} { $tv item $id -values $values } else { $tv insert {} end -id $id -values $values }
    }
    foreach id [$tv children {}] { if {$id ni $keep} { $tv delete $id } }
    set gp [lrange [da::model::windows::gpu_engines $r $rates] 0 7]
    foreach w [da::tk::pool $path.low.gpu.rows g [llength $gp] da::tk::views::windows::Line] x $gp {
        $w.a configure -text [dict get $x pid]
        $w.b configure -text [dict get $x name]
        $w.cell.c configure -text [dict get $x engine]
        $w.d configure -text [dict get $x text]
    }
    set hs [da::model::windows::handles $r $rates 8]
    foreach w [da::tk::pool $path.low.h.rows h [llength $hs] da::tk::views::windows::Line] x $hs {
        $w.a configure -text [dict get $x pid]
        $w.b configure -text [dict get $x name]
        $w.cell.c configure -text "handles"
        $w.d configure -text [dict get $x handles]
    }
}
