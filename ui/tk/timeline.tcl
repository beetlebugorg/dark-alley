# What this shows: a timeline of the ring with a cursor, scrub by click and drag, and pause.
# APIs: canvas, bind <Button-1> and <B1-Motion>, ztk::class set.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The timeline (docs/dev/spec.md, sections 3.4 and 12, item 27).
#
# The timeline at the bottom has the CPU and memory lines of the ring.
# The red line is the sample of the view. A click or a drag moves the view
# back and pauses it. `[` and `]` step one sample, and "Go live" returns.

namespace eval da::tk::timeline {
    variable n 0
    namespace export build render
}

# da::tk::timeline::build path
proc da::tk::timeline::build {path} {
    da::tk::w frame $path timeline
    da::tk::w frame $path.h row
    da::tk::w button $path.h.p icon -text "‖" -command {da::ui::intent pause} -width 2
    da::tk::L $path.h.time {mono strong} ""
    da::tk::L $path.h.state {pill live} "● LIVE"
    da::tk::w frame $path.h.g grow
    da::tk::L $path.h.k1 key "\["
    da::tk::L $path.h.k2 key "\]"
    da::tk::L $path.h.kt faint "step"
    da::tk::L $path.h.k3 key "P"
    da::tk::L $path.h.kp faint "pause"
    da::tk::w button $path.h.live ghost -text "Go live  →" -command {da::ui::intent live}
    da::tk::w canvas $path.c spark -height 34 -width 600 -highlightthickness 0 -borderwidth 0
    ztk::tooltip $path.c "Click or drag to go back. The red line is the sample of the view. CPU is blue, memory is orange."
    bind $path.c <Button-1> [list da::tk::timeline::scrub $path %x]
    bind $path.c <B1-Motion> [list da::tk::timeline::scrub $path %x]
}

# da::tk::timeline::render path cpu mem behind state time live interval
#
# Draws the lines of the ring: CPU in percent and memory as a fraction of
# its range. BEHIND is the count of samples behind live. STATE is live,
# paused, lost, or none.
proc da::tk::timeline::render {path cpu mem behind state time live interval} {
    variable n
    set n [llength $cpu]
    set memn [Normal $mem 0.1 0.8]
    set cpun [lmap v $cpu {expr {$v eq "" ? 0 : $v / 100.0}}]
    set cursor [expr {$behind > 0 ? $n - 1 - $behind : -1}]
    if {$n > 1} {
        da::tk::chart::lines $path.c [list [list s1 $cpun CPU 1] [list s2 $memn memory]] \
            -max 1 -grid 1 -fmt {apply {v {return ""}}} -cursor $cursor -legend 0 -right 4
    } else {
        $path.c delete chart
    }
    $path.h.time configure -text $time
    switch -- $state {
        none {
            $path.h.state configure -text "○ NO SOURCE"
            ztk::class $path.h.state set pill lost
            ztk::class $path set timeline
        }
        lost {
            $path.h.state configure -text "× SOURCE LOST  ·  last sample at $time"
            ztk::class $path.h.state set pill lost
            ztk::class $path set timeline
        }
        paused {
            $path.h.state configure -text [format "‖ PAUSED  ·  %s behind live (%s)" \
                [Behind [expr {$behind * $interval}]] $live]
            ztk::class $path.h.state set pill paused
            ztk::class $path set timeline paused
        }
        default {
            $path.h.state configure -text "● LIVE"
            ztk::class $path.h.state set pill live
            ztk::class $path set timeline
        }
    }
    $path.h.p configure -text [expr {$state eq "paused" ? "▶" : "‖"}]
    $path.h.live configure -state [expr {$behind > 0 || $state eq "paused" ? "normal" : "disabled"}]
}

# A span of ms as "0 s", "12 s", or "3 min 20 s".
proc da::tk::timeline::Behind {ms} {
    set s [expr {$ms / 1000}]
    if {$s < 60} { return "$s s" }
    return "[expr {$s / 60}] min [expr {$s % 60}] s"
}

# Maps the values onto [LO, HI] by their own min and max. An empty value
# maps to LO.
proc da::tk::timeline::Normal {vals lo hi} {
    set nums {}
    foreach v $vals { if {$v ne ""} { lappend nums $v } }
    if {![llength $nums]} { return [lmap v $vals {expr {$lo}}] }
    set a [tcl::mathfunc::min {*}$nums]
    set b [tcl::mathfunc::max {*}$nums]
    set d [expr {max(1e-9, $b - $a)}]
    return [lmap v $vals {expr {$v eq "" ? $lo : $lo + ($hi - $lo) * ($v - $a) / $d}}]
}

# da::tk::timeline::scrub path x
#
# Moves the view to the sample under X and pauses it.
proc da::tk::timeline::scrub {path x} {
    variable n
    if {$n < 2} return
    set w [winfo width $path.c]
    set i [expr {int(round(($x - 6) / double(max(1, $w - 10)) * ($n - 1)))}]
    set i [expr {max(0, min($n - 1, $i))}]
    da::ui::intent behind [expr {$n - 1 - $i}]
}
