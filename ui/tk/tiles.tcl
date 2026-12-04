# What this shows: summary tiles with a value, a line, and a sparkline on a canvas.
# APIs: frame, label, canvas, ztk::class, ztk::tooltip.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The summary tiles (docs/dev/spec.md, sections 3.5 and 12, item 27).
#
# Six tiles: CPU, memory, disk I/O, network, GPU, and temperature. The
# view model of ui/model/overview.tcl gives the text of each tile. A
# value that the source cannot read shows the dash, with the reason on
# the line under it. A click on a tile opens its view.

namespace eval da::tk::tiles {
    variable ids {cpu memory disk net gpu temp}
    # The width of a sparkline, and the level of da::tk::tiles::fit.
    variable spark_w 64
    variable level 0
    namespace export build render
}

# da::tk::tiles::build path
proc da::tk::tiles::build {path} {
    variable ids
    da::tk::w frame $path summary
    foreach id $ids {
        set t [da::tk::w frame $path.$id tile]
        da::tk::L $t.cap section ""
        da::tk::w frame $t.r row
        da::tk::L $t.r.v big "-"
        da::tk::w canvas $t.r.c spark -width 64 -height 22 -highlightthickness 0 -borderwidth 0
        da::tk::L $t.sub muted ""
    }
    bind $path <Configure> [list da::tk::tiles::fit $path]
}

# da::tk::tiles::fit path
#
# Fits the cards in one row with each value and each second line whole
# (da#57). Level 0 shows the sparklines. Level 1 hides them. Level 2
# also wraps the second lines at 110 px, so a card grows one line in
# height in place of a cut. A frame of ztk 1.0.0-beta.8 does not grow for
# a second row of flex-wrap, so the cards stay in one row.
proc da::tk::tiles::fit {path} {
    variable ids
    variable spark_w
    variable level
    set wrap 110
    # The widths of the parts of each card, with no wrap.
    set parts {}
    foreach id $ids {
        set t $path.$id
        $t.sub configure -wraplength 0
        lappend parts [list [winfo reqwidth $t.cap] [winfo reqwidth $t.r.v] [winfo reqwidth $t.sub]]
    }
    set room [expr {[winfo width $path] - 32 - 8 * ([llength $ids] - 1)}]
    set want 2
    foreach l {0 1} {
        set need 0
        foreach p $parts {
            lassign $p cap v sub
            if {$l == 0} { set v [expr {$v + 8 + $spark_w}] }
            incr need [expr {max($cap, $v, $sub) + 26}]
        }
        if {$need <= $room} { set want $l; break }
    }
    set level $want
    foreach id $ids {
        $path.$id.r.c configure -width [expr {$level == 0 ? $spark_w : 0}]
        $path.$id.sub configure -wraplength [expr {$level == 2 ? $wrap : 0}]
    }
}

proc da::tk::tiles::render {path tiles} {
    foreach t $tiles {
        set id [dict get $t id]
        set w $path.$id
        if {![winfo exists $w]} continue
        $w.cap configure -text [dict get $t caption]
        $w.r.v configure -text [dict get $t value]
        if {[dict get $t value] eq "-"} {
            ztk::class $w.r.v set big dash
        } else {
            ztk::class $w.r.v set big
        }
        set reason [dict get $t reason]
        if {$reason ne ""} {
            $w.sub configure -text $reason
            ztk::class $w.sub set reason
            ztk::tooltip $w "[dict get $t caption]: $reason"
        } else {
            $w.sub configure -text [dict get $t sub]
            ztk::class $w.sub set muted
            ztk::tooltip $w "[dict get $t caption]. Click to open the view."
        }
        set spark [dict get $t spark]
        variable level
        if {[llength $spark] > 1 && $level == 0} {
            set key [expr {[dict get $t level] in {warn bad} ? [dict get $t level] : "accent"}]
            set max [dict get $t max]
            da::tk::chart::spark $w.r.c $spark -color $key {*}[expr {$max eq "" ? "" : [list -max $max]}]
        } else {
            $w.r.c delete chart
        }
        da::tk::clickable $w [list da::ui::intent view [dict get $t target]]
    }
    update idletasks
    fit $path
}
