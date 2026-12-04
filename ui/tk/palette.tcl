# What this shows: a palette over a scrim with place, a fuzzy find, and keys in an entry.
# APIs: place, raise, focus, entry -placeholder, bind <KeyRelease>, <Down>, <Up>, <Return>, <Escape>.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The palette (docs/dev/spec.md, sections 3.5 and 12, item 36).
#
# Ctrl K opens the palette over a scrim. It finds a process by name or
# PID, a view, a cgroup, a unit, a service, or a command, with the model
# of ui/model/palette.tcl. Up and Down move the selection, Return runs the
# item, and Esc or a click on the scrim closes the palette.

namespace eval da::tk::palette {
    variable items {}
    variable sel 0
    variable open 0
    namespace export build open close is_open
}

proc da::tk::palette::build {} {
    da::tk::w frame .scrim scrim
    da::tk::w frame .pal palette
    da::tk::w frame .pal.h palhead
    da::tk::L .pal.h.g {mono muted} "›"
    da::tk::w entry .pal.h.e palentry -width 44
    .pal.h.e configure -placeholder "Jump to a process, view, group, or command"
    da::tk::L .pal.h.k key "esc"
    da::tk::w frame .pal.items palitems
    for {set i 0} {$i < 8} {incr i} {
        set r [da::tk::w frame .pal.items.r$i pitem]
        da::tk::L $r.k pkind "" -width 8
        da::tk::L $r.n pname ""
        da::tk::L $r.d muted ""
        da::tk::w frame $r.g grow
        da::tk::L $r.h muted ""
        da::tk::clickable $r [list da::tk::palette::run $i]
        bind $r <Motion> [list da::tk::palette::hover $i]
    }
    da::tk::L .pal.items.none muted "No match. Try fewer letters."
    da::tk::w frame .pal.f palfoot
    da::tk::L .pal.f.a key "↑↓"
    da::tk::L .pal.f.at faint "move"
    da::tk::L .pal.f.b key "enter"
    da::tk::L .pal.f.bt faint "open"
    da::tk::L .pal.f.c key "esc"
    da::tk::L .pal.f.ct faint "close"
    da::tk::w frame .pal.f.g grow
    da::tk::L .pal.f.n faint ""
    bind .scrim <Button-1> da::tk::palette::close
    bind .pal.h.e <KeyRelease> { if {"%K" ni {Up Down Return Escape}} da::tk::palette::filter }
    bind .pal.h.e <Down> { da::tk::palette::move 1; break }
    bind .pal.h.e <Up> { da::tk::palette::move -1; break }
    bind .pal.h.e <Return> { da::tk::palette::run $::da::tk::palette::sel; break }
    bind .pal.h.e <Escape> { da::tk::palette::close; break }
}

# da::tk::palette::is_open
proc da::tk::palette::is_open {} {
    variable open
    return $open
}

# da::tk::palette::open ?text?
proc da::tk::palette::open {{text ""}} {
    variable open
    variable sel
    place .scrim -in . -x 0 -y 0 -relwidth 1 -relheight 1
    place .pal -in . -relx 0.5 -y 56 -anchor n
    raise .scrim
    raise .pal
    .pal.h.e delete 0 end
    .pal.h.e insert 0 $text
    set open 1
    set sel 0
    filter
    focus .pal.h.e
}

# da::tk::palette::close
proc da::tk::palette::close {} {
    variable open
    place forget .pal
    place forget .scrim
    set open 0
    focus .
}

# Finds the items of the text of the entry.
proc da::tk::palette::filter {} {
    variable items
    variable sel
    set all [da::ui::palette_items]
    set items [da::model::palette::find $all [.pal.h.e get] 8]
    set sel 0
    .pal.f.n configure -text "[llength $items] shown of [llength $all]"
    Show
}

proc da::tk::palette::Show {} {
    variable items
    variable sel
    set n [llength $items]
    for {set i 0} {$i < 8} {incr i} {
        set r .pal.items.r$i
        if {$i >= $n} { flex forget $r; continue }
        set it [lindex $items $i]
        $r.k configure -text [dict get $it kind]
        $r.n configure -text [dict get $it label]
        $r.d configure -text [dict get $it detail]
        $r.h configure -text [expr {$i == $sel ? "open" : ""}]
        ztk::class $r [expr {$i == $sel ? "add" : "remove"}] selected
        flex $r -order $i
    }
    if {$n == 0} { flex .pal.items.none -order 9 } else { flex forget .pal.items.none }
}

# da::tk::palette::move delta
proc da::tk::palette::move {d} {
    variable items
    variable sel
    set n [llength $items]
    if {!$n} return
    set sel [expr {($sel + $d + $n) % $n}]
    Show
}

proc da::tk::palette::hover {i} {
    variable sel
    if {$i != $sel} {
        set sel $i
        Show
    }
}

# da::tk::palette::run index
#
# Closes the palette and runs the action of an item.
proc da::tk::palette::run {i} {
    variable items
    set it [lindex $items $i]
    if {$it eq ""} return
    close
    da::ui::intent action [dict get $it action]
}
