# What this shows: the disks view: the I/O of each disk with a meter, and the space of each mount.
# APIs: frame, label, canvas, ui/tk/charts.tcl meter and lines.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The disks view (docs/dev/spec.md, sections 3.5, view 5, and 12, item 31).

namespace eval da::tk::views::disks {
    namespace export build render
}

proc da::tk::views::disks::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.chart card
    da::tk::L $path.chart.t section "READ AND WRITE, ALL DISKS, LAST 60 SAMPLES"
    da::tk::w canvas $path.chart.c spark -height 80 -width 300 -highlightthickness 0 -borderwidth 0
    da::tk::w frame $path.io list
    da::tk::w frame $path.io.h thead
    foreach {c t w a} {name DISK 14 w read READ 11 e write WRITE 11 e rops "READ OPS" 9 e wops "WRITE OPS" 9 e busy BUSY 6 e m "" 0 w} {
        set l [da::tk::L $path.io.h.$c "" $t -width $w -anchor $a]
        if {$w == 0} { ztk::class $l add grow }
    }
    da::tk::w frame $path.fs list
    da::tk::w frame $path.fs.h thead
    foreach {c t w a} {mount MOUNT 22 w type TYPE 6 w dev DEVICE 12 w size SIZE 10 e free FREE 10 e m USED 0 w} {
        set l [da::tk::L $path.fs.h.$c "" $t -width $w -anchor $a]
        if {$w == 0} { ztk::class $l add grow }
    }
}

proc da::tk::views::disks::Io {r} {
    da::tk::w frame $r tr
    da::tk::L $r.name mono "" -width 14
    da::tk::L $r.read num "" -width 11 -anchor e
    da::tk::L $r.write num "" -width 11 -anchor e
    da::tk::L $r.rops {num muted} "" -width 9 -anchor e
    da::tk::L $r.wops {num muted} "" -width 9 -anchor e
    da::tk::L $r.busy num "" -width 6 -anchor e
    da::tk::w canvas $r.m spark -width 120 -height 10 -highlightthickness 0 -borderwidth 0
}

proc da::tk::views::disks::Fs {r} {
    da::tk::w frame $r tr
    da::tk::L $r.mount mono "" -width 22
    da::tk::L $r.type {mono muted} "" -width 6
    da::tk::L $r.dev {mono muted} "" -width 12
    da::tk::L $r.size num "" -width 10 -anchor e
    da::tk::L $r.free num "" -width 10 -anchor e
    da::tk::w canvas $r.m spark -width 120 -height 10 -highlightthickness 0 -borderwidth 0
    da::tk::L $r.why reason ""
}

proc da::tk::views::disks::render {path ctx} {
    set r [dict get $ctx record]
    set s [dict get $ctx series]
    da::tk::chart::lines $path.chart.c [list [list s3 [dict get $s dread] read 1] [list s5 [dict get $s dwrite] write]] \
        -fmt {apply {v {da::units::rate $v}}} -right 64
    set disks [da::model::disks::disks $r [dict get $ctx rates]]
    if {![llength $disks]} {
        da::tk::reason_card $path.none DISKS [expr {[da::model::reason $r disks] eq "" ? "the source found no disk" : [da::model::reason $r disks]}]
    } elseif {[winfo exists $path.none]} {
        destroy $path.none
    }
    foreach w [da::tk::pool $path.io d [llength $disks] da::tk::views::disks::Io] d $disks {
        foreach k {name read write rops wops} { $w.$k configure -text [dict get $d $k] }
        $w.busy configure -text [dict get $d busytext]
        set b [dict get $d busy]
        da::tk::chart::meter $w.m [expr {$b eq "" ? 0 : $b / 100.0}] [expr {$b ne "" && $b > 80 ? "warn" : ""}]
    }
    set mounts [da::model::disks::mounts $r]
    foreach w [da::tk::pool $path.fs m [llength $mounts] da::tk::views::disks::Fs] m $mounts {
        foreach k {mount type dev size free} { $w.$k configure -text [dict get $m $k] }
        set p [dict get $m used_pct]
        if {$p eq ""} {
            $w.m delete chart
            $w.why configure -text [dict get $m reason]
        } else {
            da::tk::chart::meter $w.m [expr {$p / 100.0}] [expr {$p > 90 ? "bad" : ($p > 80 ? "warn" : "")}]
            $w.why configure -text [format "%.0f%%" $p]
            ztk::class $w.why set num
        }
    }
}
