# What this shows: a window laid out with flex classes of a stylesheet, a panedwindow, and a detail pane.
# APIs: frame, label, button, entry -placeholder, ttk::panedwindow, ztk::class, ztk::tooltip, flex.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The window frame (docs/dev/spec.md, sections 3.5 and 12, item 27).
#
# The window is one column: the toolbar, the summary tiles, the body, and
# the timeline. The body has the list of views and a ttk::panedwindow
# with the main pane and the detail pane. assets/app.css lays out each
# frame with a class (display: flex), so this file packs only the top
# frame. ui/tk/tiles.tcl, nav.tcl, and timeline.tcl fill their parts.
#
# The helpers `w`, `L`, `clickable`, and `pool` make widgets with classes,
# bind a click on a frame and its children, and keep a pool of rows for a
# list whose length changes with each sample.

namespace eval da::tk {
    # The main pane and the detail pane.
    variable M .app.body.pw.main
    variable SIDE .app.body.pw.side
    # The rows of each pool that are on the screen.
    variable shown
    array set shown {}

    namespace export w L clickable descendants pool build_window
}

# da::tk::w command path classes ?option value ...?
#
# Makes a widget and adds the classes of the stylesheet.
proc da::tk::w {cmd path classes args} {
    $cmd $path {*}$args
    if {$classes ne ""} { ztk::class $path add {*}$classes }
    return $path
}

# da::tk::palette_key
#
# Returns the text of the key of the palette: ⌘K on macOS, where
# Command-K opens it, and Ctrl K on the other OS (da#58).
proc da::tk::palette_key {} {
    return [expr {[da::ui::host_os] eq "macos" ? "⌘K" : "Ctrl K"}]
}

# da::tk::search_text long
#
# Returns the text of the palette button: the long text, or a short one
# for a narrow window.
proc da::tk::search_text {long} {
    set pk [palette_key]
    if {$long} { return "Jump to a process, view, group, or command…        $pk" }
    return "Search…    $pk"
}

# da::tk::fit_bar
#
# Gives the palette button the short text when the toolbar is too narrow
# for the line of the host and the long text, so the line of the host
# shows whole (da#57).
proc da::tk::fit_bar {} {
    set b .app.bar.search
    set long [expr {[$b cget -text] eq [search_text 1]}]
    set need 32
    foreach c [winfo children .app.bar] {
        if {[string match *.g? $c]} continue
        incr need [expr {[winfo reqwidth $c] + 12}]
    }
    # The need with the long text.
    if {!$long} {
        $b configure -text [search_text 1]
        incr need [expr {[winfo reqwidth $b]}]
        $b configure -text [search_text 0]
        incr need [expr {-[winfo reqwidth $b]}]
    }
    set want [expr {$need <= [winfo width .app.bar]}]
    if {$want != $long} { $b configure -text [search_text $want] }
}

# da::tk::L path classes text ?option value ...?
#
# Makes a label with classes, anchored at the west.
proc da::tk::L {path classes text args} {
    return [w label $path $classes -text $text -anchor w {*}$args]
}

# da::tk::descendants path
proc da::tk::descendants {path} {
    set out {}
    foreach c [winfo children $path] {
        lappend out $c {*}[descendants $c]
    }
    return $out
}

# da::tk::clickable path script ?double?
#
# Binds a click on a widget and on each widget inside it.
proc da::tk::clickable {path script {double ""}} {
    foreach c [concat $path [descendants $path]] {
        if {[winfo class $c] in {Button TButton Entry Canvas}} continue
        bind $c <Button-1> $script
        if {$double ne ""} { bind $c <Double-Button-1> $double }
    }
}

# da::tk::pool parent prefix count builder
#
# Returns the paths of COUNT rows PARENT.PREFIX0 to PARENT.PREFIX(N-1).
# BUILDER makes a missing row: the call adds the path as one more word.
# A row past COUNT leaves the layout with `flex forget` and comes back
# with `flex`.
proc da::tk::pool {parent prefix count builder} {
    variable shown
    set key $parent.$prefix
    if {![info exists shown($key)]} { set shown($key) 0 }
    set out {}
    for {set i 0} {$i < $count} {incr i} {
        set r $parent.$prefix$i
        if {![winfo exists $r]} {
            {*}$builder $r
        } elseif {$i >= $shown($key)} {
            flex $r
        }
        lappend out $r
    }
    for {set i $count} {$i < $shown($key)} {incr i} {
        set r $parent.$prefix$i
        if {[winfo exists $r]} { flex forget $r }
    }
    # The order of the rows: a row that came back goes after the rows
    # before it.
    if {$count > $shown($key) && $shown($key) > 0} {
        set k 0
        foreach r $out {
            flex $r -order $k
            incr k
        }
    }
    set shown($key) $count
    return $out
}

# da::tk::build_window
#
# Makes the frame of the window: the toolbar, the tiles, the body with the
# nav, the main pane and the detail pane, and the timeline.
proc da::tk::build_window {} {
    variable M
    variable SIDE

    w frame .app app
    pack .app -fill both -expand 1

    # The toolbar.
    w frame .app.bar toolbar
    L .app.bar.logo logo "da"
    w frame .app.bar.t col
    L .app.bar.t.title app-title "Dark Alley"
    L .app.bar.t.sub {mono muted} ""
    L .app.bar.status {pill live} "● Live"
    w frame .app.bar.g1 grow
    set pk [palette_key]
    w button .app.bar.search search -text [search_text 1] \
        -command {da::tk::palette::open} -anchor w
    w frame .app.bar.g2 grow
    w button .app.bar.pause icon -text "‖  Pause" -command {da::ui::intent pause}
    w button .app.bar.theme icon -text "Auto" -command {da::ui::intent theme}
    ztk::tooltip .app.bar.status "The state of the source: live, paused, or lost."
    ztk::tooltip .app.bar.search "The palette: a fuzzy find over processes, views, groups, and commands ($pk)."
    ztk::tooltip .app.bar.pause "Pause the view. The sampler runs on and the samples go into the ring (P)."

    bind .app.bar <Configure> da::tk::fit_bar
    da::tk::tiles::build .app.sum

    # The body.
    w frame .app.body body
    da::tk::nav::build .app.body.nav

    ttk::panedwindow .app.body.pw -orient horizontal
    ztk::class .app.body.pw add grow
    w frame $M main
    w frame $SIDE side
    .app.body.pw add $M -weight 3

    # The breadcrumb, the filter, and the content of the view.
    w frame $M.crumbs crumbs
    w button $M.crumbs.back {icon ghost} -text "←" -command {da::ui::intent back}
    w button $M.crumbs.fwd {icon ghost} -text "→" -command {da::ui::intent forward}
    ztk::tooltip $M.crumbs.back "Back (Backspace or Alt ←). Esc goes up one level."
    ztk::tooltip $M.crumbs.fwd "Forward (Alt →)"
    w frame $M.crumbs.path row
    w frame $M.crumbs.grow grow
    L $M.crumbs.hint hint ""
    w entry $M.crumbs.filter filter -width 28
    $M.crumbs.filter configure -placeholder "Filter processes  ( / )"
    ztk::class $M.crumbs.filter add search
    ztk::tooltip $M.crumbs.filter "Words, user:me, cpu>5, mem>100M, state:R, gpu, unit:NAME. A - before a term negates it."
    bind $M.crumbs.filter <KeyRelease> {
        if {"%K" ni {Up Down Return Escape Tab}} { da::ui::intent filter [%W get] }
    }
    w frame $M.content content

    # The detail pane.
    da::tk::detail::build $SIDE

    da::tk::timeline::build .app.tl
}

# da::tk::render_crumbs crumbs can_back can_forward
#
# Draws the breadcrumb: each crumb but the last is a link to its level.
proc da::tk::render_crumbs {crumbs can_back can_forward} {
    variable M
    set p $M.crumbs.path
    foreach c [winfo children $p] { destroy $c }
    set n [llength $crumbs]
    set i 0
    foreach c $crumbs {
        set last [expr {$i == $n - 1}]
        L $p.c$i [expr {$last ? "crumb last" : "crumb"}] $c
        if {!$last} {
            clickable $p.c$i [list da::ui::intent crumb $i]
            L $p.s$i sep "›"
        }
        incr i
    }
    $M.crumbs.back configure -state [expr {$can_back ? "normal" : "disabled"}]
    $M.crumbs.fwd configure -state [expr {$can_forward ? "normal" : "disabled"}]
}

# da::tk::render_toolbar bar state theme
#
# Draws the toolbar: the host, its line, the state pill, and the buttons.
proc da::tk::render_toolbar {bar state theme} {
    .app.bar.t.title configure -text [dict get $bar title]
    .app.bar.t.sub configure -text [dict get $bar sub]
    switch -- $state {
        live {
            .app.bar.status configure -text "● Live"
            ztk::class .app.bar.status set pill live
            .app.bar.pause configure -text "‖  Pause"
            ztk::class .app.bar.pause remove paused
        }
        paused {
            .app.bar.status configure -text "‖ Paused"
            ztk::class .app.bar.status set pill paused
            .app.bar.pause configure -text "▶  Resume"
            ztk::class .app.bar.pause add paused
        }
        none {
            .app.bar.status configure -text "○ No source"
            ztk::class .app.bar.status set pill lost
            .app.bar.pause configure -text "‖  Pause"
            ztk::class .app.bar.pause remove paused
        }
        lost {
            .app.bar.status configure -text "× Source lost"
            ztk::class .app.bar.status set pill lost
            .app.bar.pause configure -text "‖  Pause"
            ztk::class .app.bar.pause remove paused
        }
    }
    .app.bar.theme configure -text [dict get {auto Auto light Light dark Dark} $theme]
    ztk::tooltip .app.bar.theme "Theme: [dict get {auto Auto light Light dark Dark} $theme]. Click or press T for the next one (Auto follows the system)."
    update idletasks
    fit_bar
}

# da::tk::stats path stats
#
# Draws a row of stats {caption value reason} into PATH, a frame of the
# class `stats`. A stat with a reason shows the dash and the reason.
proc da::tk::stats {path stats} {
    set cells [pool $path s [llength $stats] da::tk::StatCell]
    foreach w $cells s $stats {
        $w.c configure -text [dict get $s caption]
        $w.v configure -text [dict get $s value]
        set why [dict get $s reason]
        if {$why ne ""} {
            ztk::class $w.v set statv dash
            $w.r configure -text $why
            flex $w.r
            ztk::tooltip $w "[dict get $s caption]: $why"
        } else {
            ztk::class $w.v set statv
            $w.r configure -text ""
            flex forget $w.r
            ztk::tooltip $w [dict get $s caption]
        }
    }
}

proc da::tk::StatCell {w} {
    w frame $w stat
    L $w.c section ""
    L $w.v statv "-"
    L $w.r reason ""
    $w.r configure -wraplength 180 -justify left
}

# da::tk::reason_card path title reason
#
# Makes or fills a card with a title and the reason of an empty part.
proc da::tk::reason_card {path title reason} {
    if {![winfo exists $path]} {
        w frame $path card
        L $path.t section $title
        L $path.r reason $reason
        $path.r configure -wraplength 520 -justify left
    }
    $path.t configure -text $title
    $path.r configure -text $reason
}
