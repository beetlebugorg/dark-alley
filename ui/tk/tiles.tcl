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
}

# da::tk::tiles::render path tiles
#
# Draws the tiles of the view model.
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
        if {[llength $spark] > 1} {
            set key [expr {[dict get $t level] in {warn bad} ? [dict get $t level] : "accent"}]
            set max [dict get $t max]
            da::tk::chart::spark $w.r.c $spark -color $key {*}[expr {$max eq "" ? "" : [list -max $max]}]
        } else {
            $w.r.c delete chart
        }
        da::tk::clickable $w [list da::ui::intent view [dict get $t target]]
    }
}
