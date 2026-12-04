# What this shows: a list of views with glyphs, counts, and the keys 1 to 9.
# APIs: frame, label, ztk::class add and remove, ztk::tooltip.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The nav (docs/dev/spec.md, sections 3.5 and 12, item 27).
#
# One item for each view. The OS tab has the name of the OS of the source.
# The selected view has the class `selected`. The foot has the source,
# the interval, and the size of the ring.
#
# The count of a view with no count stays in the row with the class
# `empty` and no text. A `flex forget` and a `flex` again put the count
# at the end of the row, and a `flex` before the first style pass puts
# it first (ztk#944, da#56).

namespace eval da::tk::nav {
    variable glyphs {overview ◆ procs ≡ cpu □ memory ■ disks ◫ network → gpu ▲ sensors ◌ os ◇}
    namespace export build render
}

# da::tk::nav::build path
proc da::tk::nav::build {path} {
    variable glyphs
    da::tk::w frame $path nav
    da::tk::L $path.h section "VIEWS"
    set k 1
    foreach v [da::model::session::views] {
        set n [da::tk::w frame $path.$v navitem]
        da::tk::L $n.g navglyph [dict get $glyphs $v]
        da::tk::L $n.n navname $v
        da::tk::w frame $n.grow grow
        da::tk::L $n.c {count empty} ""
        da::tk::L $n.k key $k
        da::tk::clickable $n [list da::ui::intent view $v]
        incr k
    }
    da::tk::w frame $path.grow grow
    da::tk::w frame $path.foot navfoot
    da::tk::L $path.foot.a faint ""
    da::tk::L $path.foot.b faint ""
}

# da::tk::nav::render path session counts foot
#
# Draws the names, the counts ({VIEW TEXT ...}), the selection, and the
# two lines of the foot.
proc da::tk::nav::render {path session counts foot} {
    set view [da::model::session::view $session]
    set k 1
    foreach v [da::model::session::views] {
        set n $path.$v
        set title [da::model::session::title $session $v]
        $n.n configure -text $title
        if {[dict exists $counts $v]} {
            $n.c configure -text [dict get $counts $v]
            ztk::class $n.c remove empty
        } else {
            $n.c configure -text ""
            ztk::class $n.c add empty
        }
        ztk::tooltip $n "$title ($k)"
        if {$v eq $view} {
            ztk::class $n add selected
        } else {
            ztk::class $n remove selected
        }
        incr k
    }
    $path.foot.a configure -text [lindex $foot 0]
    $path.foot.b configure -text [lindex $foot 1]
}
