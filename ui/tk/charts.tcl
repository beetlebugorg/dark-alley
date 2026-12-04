# What this shows: charts drawn on a canvas with the colors of the stylesheet.
# APIs: canvas create line, polygon, rectangle, oval, and text; canvas delete with tags.
# Platforms: each with ztk. The chart widget of ztk#627 replaces it later.
# SPDX-License-Identifier: MIT

# The charts (docs/dev/spec.md, sections 3.5 and 12, item 26).
#
# The procs come from charts.tcl of the observe mock-up of ztk
# (examples/observe-mock/charts.tcl, BSD-2-Clause, the ztk authors). Each
# proc draws one kind of chart into a canvas, at the size of the canvas: a
# sparkline, a meter, a stacked bar, and a line chart with a cursor. A
# draw deletes the items of the chart and makes them again, so a chart has
# no state of its own.
#
# The colors come from the stylesheet: ui/tk/theme.tcl gives the tokens of
# the scheme to `palette`, so the Tcl code has no color, and a change of
# the scheme is a new `palette` and a new draw. An empty value of a series
# draws as 0.

namespace eval da::tk::chart {
    variable C
    namespace export palette color spark meter stack lines nice
}

# TOKENS is a dict of the variables of the stylesheet, with no "--".
proc da::tk::chart::palette {tokens} {
    variable C
    array unset C
    array set C $tokens
}

proc da::tk::chart::color {key} {
    variable C
    if {[info exists C($key)]} { return $C($key) }
    if {[string match *-soft $key] && [info exists C(track)]} { return $C(track) }
    return $key
}

proc da::tk::chart::size {c} {
    set w [winfo width $c]
    set h [winfo height $c]
    if {$w <= 1} { set w [winfo reqwidth $c] }
    if {$h <= 1} { set h [winfo reqheight $c] }
    list $w $h
}

# A sparkline: a line over an area, with a dot on the last value.
# Options: -color KEY, -max N (default: the max of the values), -area 0|1,
# -dot 0|1, -pad N.
proc da::tk::chart::spark {c values args} {
    array set o {-color accent -max {} -area 1 -dot 1 -pad 2 -min 0}
    array set o $args
    $c delete chart
    lassign [size $c] w h
    set values [lmap v $values {expr {$v eq "" ? 0 : $v}}]
    set n [llength $values]
    if {$n < 2} { return }
    set max $o(-max)
    if {$max eq ""} { set max [tcl::mathfunc::max {*}$values] }
    if {$max <= $o(-min)} { set max [expr {$o(-min) + 1}] }
    set p $o(-pad)
    set dx [expr {($w - 2.0 * $p - 3) / ($n - 1)}]
    set pts {}
    set i 0
    foreach v $values {
        set x [expr {$p + $i * $dx}]
        set f [expr {min(1.0, max(0.0, ($v - $o(-min)) / double($max - $o(-min))))}]
        set y [expr {$h - $p - 1 - $f * ($h - 2 * $p - 2)}]
        lappend pts $x $y
        incr i
    }
    set col [color $o(-color)]
    if {$o(-area)} {
        set poly [list $p [expr {$h - $p}] {*}$pts [lindex $pts end-1] [expr {$h - $p}]]
        $c create polygon $poly -fill [color $o(-color)-soft] -outline "" -tags {chart area}
    }
    $c create line $pts -fill $col -width 1.5 -tags {chart line}
    if {$o(-dot)} {
        lassign [lrange $pts end-1 end] x y
        $c create oval [expr {$x - 2.5}] [expr {$y - 2.5}] [expr {$x + 2.5}] [expr {$y + 2.5}] \
            -fill $col -outline "" -tags {chart dot}
    }
}

# A meter: a track with a fill. LEVEL is ok, warn, or bad, or empty for
# the accent color.
proc da::tk::chart::meter {c frac {level ""}} {
    $c delete chart
    lassign [size $c] w h
    set frac [expr {max(0.0, min(1.0, $frac))}]
    set y0 [expr {($h - 6) / 2.0}]
    $c create rectangle 0 $y0 $w [expr {$y0 + 6}] -fill [color track] -outline "" -tags chart
    set key [expr {$level eq "" ? "accent" : $level}]
    if {$frac > 0} {
        $c create rectangle 0 $y0 [expr {max(2, $frac * $w)}] [expr {$y0 + 6}] -fill [color $key] -outline "" -tags chart
    }
}

# A horizontal stacked bar. SEGS is a list of {VALUE COLOR-KEY}. A gap of
# 2 pixels separates two segments.
proc da::tk::chart::stack {c segs {total {}}} {
    $c delete chart
    lassign [size $c] w h
    if {$total eq ""} {
        set total 0.0
        foreach s $segs { set total [expr {$total + [lindex $s 0]}] }
    }
    if {$total <= 0} {
        $c create rectangle 0 0 $w $h -fill [color track] -outline "" -tags chart
        return
    }
    set x 0.0
    foreach s $segs {
        lassign $s v key
        set sw [expr {$v / $total * $w}]
        if {$sw >= 1} {
            $c create rectangle $x 0 [expr {$x + $sw - 2}] $h -fill [color $key] -outline "" -tags [list chart seg-$key]
        }
        set x [expr {$x + $sw}]
    }
    if {$x < $w - 1} {
        $c create rectangle $x 0 $w $h -fill [color track] -outline "" -tags chart
    }
}

# A line chart. SERIES is a list of {COLOR-KEY VALUES LABEL ?AREA?}, all
# of one length. AREA 1 fills the area under the line. Options: -max,
# -fmt (a command prefix that formats an axis value), -cursor INDEX (a vertical line), -marks {INDEX ...} (ticks at
# the bottom, such as collections), -grid N, -legend 0|1, -area 0|1.
proc da::tk::chart::lines {c series args} {
    array set o {-max {} -fmt {format %.0f} -cursor -1 -marks {} -grid 3 -legend 1 -area 0 -right 52 -live 1}
    array set o $args
    $c delete chart
    lassign [size $c] w h
    set top [expr {$o(-legend) ? 18 : 6}]
    set bot 6
    set left 6
    set right $o(-right)
    set max $o(-max)
    if {$max eq ""} {
        set max 1
        foreach s $series {
            foreach v [lindex $s 1] { if {$v ne "" && $v > $max} { set max $v } }
        }
        set max [nice [expr {$max * 1.1}]]
    }
    set pw [expr {$w - $left - $right}]
    set ph [expr {$h - $top - $bot}]
    for {set g 0} {$g <= $o(-grid)} {incr g} {
        set y [expr {$top + $ph - $g * $ph / double($o(-grid))}]
        $c create line $left $y [expr {$left + $pw}] $y -fill [color grid] -tags chart
        $c create text [expr {$w - 4}] $y -text [{*}$o(-fmt) [expr {$max * $g / double($o(-grid))}]] \
            -anchor e -fill [color muted] -font ChartFont -tags chart
    }
    set lx $left
    foreach s $series {
        lassign $s key values label area
        set values [lmap v $values {expr {$v eq "" ? 0 : $v}}]
        if {$area eq ""} { set area $o(-area) }
        set n [llength $values]
        if {$n < 2} { continue }
        set dx [expr {$pw / double($n - 1)}]
        set pts {}
        set i 0
        foreach v $values {
            lappend pts [expr {$left + $i * $dx}] [expr {$top + $ph - min(1.0, $v / double($max)) * $ph}]
            incr i
        }
        if {$area} {
            $c create polygon [list $left [expr {$top + $ph}] {*}$pts [lindex $pts end-1] [expr {$top + $ph}]] \
                -fill [color $key-soft] -outline "" -tags chart
        }
        $c create line $pts -fill [color $key] -width 1.5 -tags chart
        if {$o(-legend) && $label ne ""} {
            $c create rectangle $lx 5 [expr {$lx + 8}] 13 -fill [color $key] -outline "" -tags chart
            set t [$c create text [expr {$lx + 12}] 9 -text $label -anchor w -fill [color muted] -font ChartFont -tags chart]
            set lx [expr {[lindex [$c bbox $t] 2] + 14}]
        }
    }
    set n [llength [lindex $series 0 1]]
    if {$n > 1} {
        set dx [expr {$pw / double($n - 1)}]
        foreach m $o(-marks) {
            set x [expr {$left + $m * $dx}]
            $c create line $x [expr {$top + $ph - 5}] $x [expr {$top + $ph}] -fill [color warn] -width 2 -tags chart
        }
        if {$o(-cursor) >= 0} {
            set x [expr {$left + $o(-cursor) * $dx}]
            $c create line $x $top $x [expr {$top + $ph}] -fill [color cursor] -width 1.5 -tags {chart cursor}
            $c create polygon [expr {$x - 4}] $top [expr {$x + 4}] $top $x [expr {$top + 5}] -fill [color cursor] -outline "" -tags {chart cursor}
        }
    }
}

# A round number at or above N for the top of an axis.
proc da::tk::chart::nice {n} {
    if {$n <= 0} { return 1 }
    set e [expr {10 ** int(floor(log10($n)))}]
    foreach m {1 1.5 2 2.5 3 4 5 6 8 10} {
        if {$m * $e >= $n} { return [expr {$m * $e}] }
    }
    return [expr {10 * $e}]
}
