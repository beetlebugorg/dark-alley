# What this shows: the palette as a model: a fuzzy find over processes, views, groups, and commands.
# APIs: Tcl core only: string, dict, lsort. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The palette (docs/dev/spec.md, sections 3.5 and 12, item 24).
#
# `items` returns each thing that the palette finds: the processes (by
# name or PID), the views, the cgroups, the units, the services, and the
# commands. An item is a dict: kind, label, detail, and action. An action
# is a list that the renderer runs as an intent: {view NAME}, {proc KEY
# LABEL}, {cgroup PATH}, {unit NAME}, {service NAME}, or {command NAME
# ?ARG?}. With the actions off, the palette has no command that ends a
# process (section 4).
#
# `find` scores each item against the text: each character of the text
# must come in order in the label. A match at the start of the label or
# of a word, and a run of characters, score more. The best items come
# first.

namespace eval da::model::palette {
    namespace export items find commands
}

# da::model::palette::commands session actions_on
#
# Returns the command items.
proc da::model::palette::commands {s actions_on} {
    set out {}
    set paused [dict get $s paused]
    lappend out [Item command [expr {$paused ? "Go live" : "Pause"}] "P" [list command pause]]
    lappend out [Item command "Step back one sample" "\[" [list command step -1]]
    lappend out [Item command "Step forward one sample" "\]" [list command step 1]]
    lappend out [Item command "Theme: next (Auto, Light, Dark)" "T" [list command theme]]
    foreach ms {250 500 1000 2000 5000} {
        set label [expr {$ms < 1000 ? "$ms ms" : "[expr {$ms / 1000}] s"}]
        lappend out [Item command "Interval: $label" "sample each $label" [list command interval $ms]]
    }
    lappend out [Item command "Tree mode of the processes" "T in Processes" [list command tree]]
    if {$actions_on} {
        lappend out [Item command "Send TERM to the selected process" "with a confirm" [list command kill TERM]]
        lappend out [Item command "Send KILL to the selected process" "with a confirm" [list command kill KILL]]
    }
    return $out
}

proc da::model::palette::Item {kind label detail action} {
    return [dict create kind $kind label $label detail $detail action $action]
}

# da::model::palette::items record rates session actions_on
#
# Returns the items of the palette for one sample.
proc da::model::palette::items {r rates s actions_on} {
    set out {}
    set i 1
    foreach v [da::model::session::views] {
        lappend out [Item view [da::model::session::title $s $v] "view $i" [list view $v]]
        incr i
    }
    foreach row [da::model::procs::rows $r $rates] {
        set label "[dict get $row name] [dict get $row pid]"
        lappend out [Item process $label [dict get $row user] [list proc [dict get $row key] [dict get $row name]]]
    }
    dict for {path v} [da::model::get $r os_extra linux cgroups] {
        lappend out [Item cgroup $path "[da::model::get $v procs] processes" [list cgroup $path]]
    }
    dict for {name v} [da::model::get $r os_extra linux units] {
        lappend out [Item unit $name "systemd unit" [list unit $name]]
    }
    dict for {name v} [da::model::get $r os_extra windows services] {
        lappend out [Item service $name [da::model::get $v display] [list service $name]]
    }
    return [concat $out [commands $s $actions_on]]
}

# da::model::palette::find items text ?count?
#
# Returns the items that match TEXT, the best first, at most COUNT
# (default 8). An empty text gives the views and the commands.
proc da::model::palette::find {items text {count 8}} {
    set text [string tolower [string trim $text]]
    if {$text eq ""} {
        set out {}
        foreach it $items {
            if {[dict get $it kind] in {view command}} { lappend out $it }
        }
        return [lrange $out 0 $count-1]
    }
    set scored {}
    set i 0
    foreach it $items {
        set s [Score [string tolower [dict get $it label]] $text]
        if {$s > 0} {
            # A view and a command come before a process of the same score.
            set bonus [dict get {view 3 command 2 process 1 cgroup 0 unit 1 service 1} [dict get $it kind]]
            lappend scored [list [expr {$s * 10 + $bonus}] $i $it]
        }
        incr i
    }
    set out {}
    foreach x [lrange [lsort -integer -decreasing -index 0 [lsort -integer -index 1 $scored]] 0 $count-1] {
        lappend out [lindex $x 2]
    }
    return $out
}

# The score of a fuzzy match, or 0 for no match.
proc da::model::palette::Score {label text} {
    set score 0
    set pos 0
    set run 0
    set n [string length $label]
    foreach ch [split $text ""] {
        set at [string first $ch $label $pos]
        if {$at < 0} { return 0 }
        set s 1
        if {$at == 0} {
            incr s 8
        } elseif {[string index $label $at-1] in {" " / - _ . :}} {
            incr s 5
        }
        if {$at == $pos && $pos > 0} {
            incr run
            incr s [expr {2 * $run}]
        } else {
            set run 0
        }
        incr score $s
        set pos [expr {$at + 1}]
    }
    # A short label scores more than a long one.
    return [expr {$score * 100 / (100 + $n)}]
}
