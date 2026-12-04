# What this shows: a large table with ttk::treeview that updates only the rows on the screen.
# APIs: ttk::treeview (columns, heading -command, item -values, selection), ttk::scrollbar,
#   bind <MouseWheel>, <Configure>, and <<TreeviewSelect>>.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The processes view (docs/dev/spec.md, sections 3.5, view 2, and 12, item 28).
#
# The tree view has one item for each row on the screen, and no more. The
# view model of ui/model/procs.tcl sorts and filters all the processes and
# returns the window of rows from the first row of the scroll, so a sample
# of 2,000 processes changes only the values of about 30 items. The
# scrollbar shows the window in the list of the rows that match.
#
# A click on a heading sorts by its column, and a second click turns the
# direction. `t` turns the tree mode on and off. A double click or Return
# opens the process in the detail pane. The trend column is a sparkline of
# block characters of the last 16 samples.

namespace eval da::tk::views::procs {
    # The first row of the window, and the count of rows of the window.
    variable first 0
    variable count 30
    variable matched 0
    variable keys {}
    namespace export build render scroll move
}

proc da::tk::views::procs::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.t table
    set cols {}
    foreach c [da::model::procs::columns] { lappend cols [lindex $c 0] }
    ttk::treeview $path.t.tv -columns $cols -show headings -selectmode browse -height 5
    ztk::class $path.t.tv add grow
    foreach c [da::model::procs::columns] {
        lassign $c id title width anchor
        $path.t.tv heading $id -text $title -anchor $anchor
        $path.t.tv column $id -width [expr {$width * 8 + 12}] -anchor $anchor -stretch [expr {$id eq "name"}] \
            -minwidth [expr {$id eq "name" ? 150 : 30}]
        if {$id ne "trend"} {
            $path.t.tv heading $id -command [list da::ui::intent sort $id]
        }
    }
    ttk::scrollbar $path.t.sb -orient vertical -command [list da::tk::views::procs::Scrollbar $path]
    da::tk::w frame $path.foot row
    da::tk::L $path.foot.n {mono muted} ""
    da::tk::w frame $path.foot.g grow
    da::tk::L $path.foot.k1 key "/"
    da::tk::L $path.foot.k1t faint "filter"
    da::tk::L $path.foot.k2 key "t"
    da::tk::L $path.foot.k2t faint "tree"
    da::tk::L $path.foot.k3 key "Enter"
    da::tk::L $path.foot.k3t faint "open"
    da::tk::L $path.foot.k4 key "k"
    da::tk::L $path.foot.k4t faint "end process"
    bind $path.t.tv <MouseWheel> [list da::tk::views::procs::Wheel %D]
    bind $path.t.tv <Button-4> {da::tk::views::procs::scroll -3}
    bind $path.t.tv <Button-5> {da::tk::views::procs::scroll 3}
    bind $path.t.tv <<TreeviewSelect>> [list da::tk::views::procs::Picked $path]
    bind $path.t.tv <Double-Button-1> {da::ui::intent open}
    bind $path.t.tv <Configure> [list da::tk::views::procs::Fit $path %h]
}

# Sets the count of rows of the window from the height of the tree view.
proc da::tk::views::procs::Fit {path h} {
    variable count
    # The height comes from the layout. The option -height stays small,
    # so the rows ask for no more room than the pane has.
    set n [expr {max(5, ($h - 30) / 24)}]
    if {$n != $count} {
        set count $n
        da::ui::redraw
    }
}

proc da::tk::views::procs::Wheel {delta} {
    scroll [expr {$delta > 0 ? -3 : 3}]
}

# da::tk::views::procs::scroll rows
#
# Moves the window by ROWS rows.
proc da::tk::views::procs::scroll {rows} {
    variable first
    variable matched
    variable count
    set first [expr {max(0, min($first + $rows, $matched - $count))}]
    da::ui::redraw
}

proc da::tk::views::procs::Scrollbar {path args} {
    variable first
    variable matched
    variable count
    switch -- [lindex $args 0] {
        moveto {
            set first [expr {int([lindex $args 1] * $matched)}]
        }
        scroll {
            lassign $args - n unit
            set first [expr {$first + ($unit eq "pages" ? $n * $count : $n)}]
        }
    }
    set first [expr {max(0, min($first, $matched - $count))}]
    da::ui::redraw
}

# The selection of the tree view goes to the session as the key of a
# process. The render sets the selection too, so a selection that is the
# key of the session sends nothing.
proc da::tk::views::procs::Picked {path} {
    variable keys
    set item [lindex [$path.t.tv selection] 0]
    if {$item eq ""} return
    set i [$path.t.tv index $item]
    set key [lindex $keys $i]
    if {$key ne "" && $key ne [da::ui::selected procs]} {
        da::ui::intent select procs $key
    }
}

# da::tk::views::procs::move delta
#
# Moves the selection DELTA rows, and the window with it.
proc da::tk::views::procs::move {delta} {
    variable keys
    variable first
    variable count
    variable matched
    set sel [da::ui::selected procs]
    set i [lsearch -exact $keys $sel]
    if {$i < 0} {
        set i [expr {$delta > 0 ? -1 : [llength $keys]}]
    }
    set j [expr {$i + $delta}]
    if {$j < 0 && $first > 0} {
        scroll -1
        set j 0
    } elseif {$j >= [llength $keys] && $first + $count < $matched} {
        scroll 1
        set j [expr {[llength $keys] - 1}]
    }
    set j [expr {max(0, min($j, [llength $keys] - 1))}]
    set key [lindex $keys $j]
    if {$key ne ""} { da::ui::intent select procs $key }
}

# A sparkline of block characters for the last 16 values.
proc da::tk::views::procs::Spark {values} {
    set blocks {▁ ▂ ▃ ▄ ▅ ▆ ▇ █}
    set out ""
    set values [lrange $values end-15 end]
    # The scale is the top of the series, at least 1 %, so a quiet
    # process still shows its shape.
    set top 1.0
    foreach v $values { if {$v ne "" && $v > $top} { set top $v } }
    foreach v $values {
        if {$v eq ""} { append out " "; continue }
        set i [expr {int(min(7, max(0, $v / $top * 8)))}]
        append out [lindex $blocks $i]
    }
    return $out
}

proc da::tk::views::procs::render {path ctx} {
    variable first
    variable count
    variable matched
    variable keys
    set tv $path.t.tv
    set rows [dict get $ctx proc_rows]
    set o [dict get $ctx procs_options]
    if {[catch {da::model::procs::view $rows [dict merge $o [list -first $first -count $count]]} v]} {
        $path.foot.n configure -text "The filter has an error: $v"
        return
    }
    set matched [dict get $v matched]
    set first [dict get $v first]
    set window [dict get $v rows]
    set depths [dict get $v depth]
    set items [$tv children {}]
    set n [llength $window]
    # Make or remove items to match the rows of the window.
    while {[llength $items] < $n} {
        lappend items [$tv insert {} end]
    }
    if {[llength $items] > $n} {
        $tv delete [lrange $items $n end]
        set items [lrange $items 0 $n-1]
    }
    set keys {}
    set sel [da::model::session::selected [dict get $ctx session] procs]
    set selitem ""
    foreach item $items row $window depth $depths {
        set key [dict get $row key]
        lappend keys $key
        set name [dict get $row name]
        if {$depth > 0} { set name "[string repeat {  } [expr {$depth - 1}]]└ $name" }
        set trend [Spark [da::ring::proc_series [dict get $ctx ring] $key cpu 16]]
        $tv item $item -values [list [dict get $row pid] $name [dict get $row user] [dict get $row state] \
            [expr {[dict get $row cpu] eq "" ? "-" : [format %.1f [dict get $row cpu]]}] \
            [da::units::bytes [dict get $row mem]] [dict get $row threads] $trend \
            [expr {[dict get $row gpu] eq "" ? "" : [format %.0f [dict get $row gpu]]}]]
        if {$key eq $sel} { set selitem $item }
    }
    if {$selitem ne ""} {
        if {[$tv selection] ne $selitem} { $tv selection set $selitem }
    } elseif {[llength [$tv selection]]} {
        $tv selection remove [$tv selection]
    }
    # The headings: an arrow on the column of the sort.
    set skey [dict get $o -sort]
    set desc [dict get $o -desc]
    if {$desc eq ""} { set desc [dict get [da::model::procs::sorts] $skey] }
    foreach c [da::model::procs::columns] {
        lassign $c id title
        $tv heading $id -text [expr {$id eq $skey ? "$title [expr {$desc ? "▼" : "▲"}]" : $title}]
    }
    if {$matched > 0} {
        $path.t.sb set [expr {double($first) / $matched}] [expr {min(1.0, double($first + $n) / $matched)}]
    } else {
        $path.t.sb set 0 1
    }
    set text "[dict get $v matched] of [dict get $v total] processes"
    if {$n} { append text "  ·  rows [expr {$first + 1}] to [expr {$first + $n}]" }
    if {[dict get $o -tree]} { append text "  ·  tree" }
    $path.foot.n configure -text $text
}
