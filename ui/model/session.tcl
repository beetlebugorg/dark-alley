# What this shows: the session of the UI as a value: routes, history, pause, and step.
# APIs: Tcl core only: dict, list. No Tk, no clock, no file, no random.
# Platforms: each. A renderer keeps one session value and draws it.
# SPDX-License-Identifier: MIT

# The session, the routes, and the history (docs/dev/spec.md, sections
# 3.4, 3.5, and 12, item 18).
#
# A session is a dict. Each proc takes a session and returns a new one;
# the session given stays as it was.
#
#   route     a list of crumbs: a view, then a process, then a part of it.
#             A crumb is a dict: {kind view name procs}, {kind proc key
#             PID:START label NAME}, or {kind part name threads|files|cgroup|gpu}.
#   back      the routes before, the last one first
#   fwd       the routes after a back
#   paused    1 while the view stays on one sample
#   behind    the count of samples between the sample of the view and the
#             newest one; 0 is live
#   selected  the key of the selected row of each view: {procs 812:900 ...}
#   theme     auto, light, or dark
#
# The selection of a process is its key {pid start}, so it stays on the
# same process across samples and leaves a process that ended.

namespace eval da::model::session {
    # The views, in the order of the keys 1 to 9.
    variable views {overview procs cpu memory disks network gpu sensors os}
    variable titles {
        overview Overview procs Processes cpu CPU memory Memory disks Disks
        network Network gpu GPU sensors Sensors os {}
    }
    variable parts {threads files cgroup gpu}

    namespace export new views title route view crumbs go_view drill up back \
        forward can_back can_forward pause resume toggle_pause step on_sample \
        select selected theme cycle_theme os_title view_of_key
}

# da::model::session::new ?os?
#
# Returns a live session on the overview. OS names the OS tab.
proc da::model::session::new {{os linux}} {
    return [dict create route [list [dict create kind view name overview]] back {} fwd {} \
        paused 0 behind 0 selected {} theme auto os $os]
}

# da::model::session::views
#
# Returns the views in the order of the keys 1 to 9.
proc da::model::session::views {} {
    variable views
    return $views
}

# da::model::session::os_title os
#
# Returns the title of the OS tab.
proc da::model::session::os_title {os} {
    return [dict get {linux Linux macos macOS windows Windows} $os]
}

# da::model::session::title session view
#
# Returns the title of a view. The OS tab has the name of the OS.
proc da::model::session::title {s view} {
    variable titles
    if {$view eq "os"} { return [os_title [dict get $s os]] }
    return [dict get $titles $view]
}

# da::model::session::view_of_key key
#
# Returns the view of a key from 1 to 9, or "".
proc da::model::session::view_of_key {key} {
    variable views
    if {![string is entier -strict $key] || $key < 1 || $key > 9} { return "" }
    return [lindex $views $key-1]
}

# da::model::session::route session
proc da::model::session::route {s} {
    return [dict get $s route]
}

# da::model::session::view session
#
# Returns the view of the route: the name of its first crumb.
proc da::model::session::view {s} {
    return [dict get [lindex [dict get $s route] 0] name]
}

# da::model::session::crumbs session
#
# Returns the text of each crumb of the route, for the breadcrumb.
proc da::model::session::crumbs {s} {
    set out {}
    foreach c [dict get $s route] {
        switch -- [dict get $c kind] {
            view { lappend out [title $s [dict get $c name]] }
            proc { lappend out [dict get $c label] }
            part { lappend out [dict get {threads Threads files {Open files} cgroup cgroup gpu {GPU use}} [dict get $c name]] }
        }
    }
    return $out
}

# Sets a new route and keeps the old one in the history.
proc da::model::session::Go {s route} {
    if {$route eq [dict get $s route]} { return $s }
    dict set s back [linsert [dict get $s back] 0 [dict get $s route]]
    if {[llength [dict get $s back]] > 100} {
        dict set s back [lrange [dict get $s back] 0 99]
    }
    dict set s fwd {}
    dict set s route $route
    return $s
}

# da::model::session::go_view session view
proc da::model::session::go_view {s view} {
    variable views
    if {$view ni $views} {
        error "da::model::session: unknown view \"$view\""
    }
    return [Go $s [list [dict create kind view name $view]]]
}

# da::model::session::drill session crumb
#
# Adds a crumb to the route. A process goes after the view, and a part
# goes after a process: a new crumb of a kind replaces the crumb of that
# kind and each crumb after it.
proc da::model::session::drill {s crumb} {
    variable parts
    set kind [dict get $crumb kind]
    set route [dict get $s route]
    switch -- $kind {
        proc { set route [list [lindex $route 0] $crumb] }
        part {
            if {[dict get $crumb name] ni $parts} {
                error "da::model::session: unknown part \"[dict get $crumb name]\""
            }
            if {[llength $route] < 2} {
                error "da::model::session: a part needs a process"
            }
            set route [list [lindex $route 0] [lindex $route 1] $crumb]
        }
        default { error "da::model::session: drill takes a proc or a part" }
    }
    return [Go $s $route]
}

# da::model::session::up session
#
# Removes the last crumb, as Esc does. The view stays.
proc da::model::session::up {s} {
    set route [dict get $s route]
    if {[llength $route] <= 1} { return $s }
    return [Go $s [lrange $route 0 end-1]]
}

# da::model::session::back session
proc da::model::session::back {s} {
    set b [dict get $s back]
    if {![llength $b]} { return $s }
    dict set s fwd [linsert [dict get $s fwd] 0 [dict get $s route]]
    dict set s route [lindex $b 0]
    dict set s back [lrange $b 1 end]
    return $s
}

# da::model::session::forward session
proc da::model::session::forward {s} {
    set f [dict get $s fwd]
    if {![llength $f]} { return $s }
    dict set s back [linsert [dict get $s back] 0 [dict get $s route]]
    dict set s route [lindex $f 0]
    dict set s fwd [lrange $f 1 end]
    return $s
}

# da::model::session::can_back session
proc da::model::session::can_back {s} {
    expr {[llength [dict get $s back]] > 0}
}

# da::model::session::can_forward session
proc da::model::session::can_forward {s} {
    expr {[llength [dict get $s fwd]] > 0}
}

# da::model::session::pause session
#
# Stays on the sample of the view. The sampler runs on.
proc da::model::session::pause {s} {
    dict set s paused 1
    return $s
}

# da::model::session::resume session
#
# Goes live: the newest sample, and no pause.
proc da::model::session::resume {s} {
    dict set s paused 0
    dict set s behind 0
    return $s
}

# da::model::session::toggle_pause session
proc da::model::session::toggle_pause {s} {
    if {[dict get $s paused]} { return [resume $s] }
    return [pause $s]
}

# da::model::session::step session delta size
#
# Moves the view DELTA samples: -1 is one sample older ([) and 1 is one
# sample newer (]). SIZE is the count of samples of the ring. A step
# pauses the view. A step to the newest sample keeps the pause.
proc da::model::session::step {s delta size} {
    set behind [expr {[dict get $s behind] - $delta}]
    set behind [expr {max(0, min($behind, $size - 1))}]
    dict set s behind $behind
    dict set s paused 1
    return $s
}

# da::model::session::on_sample session size
#
# Follows a new sample. A paused view moves one sample behind, so it
# shows the same sample, until that sample leaves the ring.
proc da::model::session::on_sample {s size} {
    if {[dict get $s paused]} {
        dict set s behind [expr {min([dict get $s behind] + 1, max(0, $size - 1))}]
    }
    return $s
}

# da::model::session::select session view key
proc da::model::session::select {s view key} {
    dict set s selected $view $key
    return $s
}

# da::model::session::selected session view
#
# Returns the selected key of a view, or "".
proc da::model::session::selected {s view} {
    if {[dict exists $s selected $view]} { return [dict get $s selected $view] }
    return ""
}

# da::model::session::theme session
proc da::model::session::theme {s} {
    return [dict get $s theme]
}

# da::model::session::cycle_theme session
#
# Goes from Auto to Light to Dark and back to Auto.
proc da::model::session::cycle_theme {s} {
    dict set s theme [dict get {auto light light dark dark auto} [dict get $s theme]]
    return $s
}
