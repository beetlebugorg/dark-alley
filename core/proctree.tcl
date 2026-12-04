# What this shows: the process tree from the parent PIDs, with sort and a filter.
# APIs: Tcl core only: dict, lsort, recursion. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The process tree (docs/dev/spec.md, section 3.5, view 2, and item 13).
#
# `build` takes a list of {PID PPID} pairs and returns a tree: the
# children of each PID and the roots. A root is a process whose parent is
# not in the list, such as PID 1 and kthreadd on Linux, or a process whose
# parent ended. A loop of parents (a reused PID can make one) is cut at
# the first PID that comes again.
#
# `flatten` returns {PID DEPTH} pairs in the order of the tree: each
# parent before its children, and the siblings in the order of a sort
# key. With KEEP, it returns only the PIDs of KEEP and their ancestors,
# so a filter in tree mode shows the path to each match.

namespace eval da::proctree {
    namespace export build flatten ancestors
}

# da::proctree::build pairs
#
# Returns {children {PID {CHILD ...} ...} roots {PID ...} parent {PID PPID ...}}.
proc da::proctree::build {pairs} {
    set parent [dict create]
    foreach pair $pairs {
        lassign $pair pid ppid
        dict set parent $pid $ppid
    }
    set children [dict create]
    set roots {}
    dict for {pid ppid} $parent {
        if {$ppid ne $pid && [dict exists $parent $ppid] && ![Loops $parent $pid]} {
            dict lappend children $ppid $pid
        } else {
            lappend roots $pid
        }
    }
    return [dict create children $children roots $roots parent $parent]
}

# True when the parents of PID come back to PID.
proc da::proctree::Loops {parent pid} {
    set seen [dict create $pid 1]
    set p [dict get $parent $pid]
    while {[dict exists $parent $p]} {
        if {[dict exists $seen $p]} { return [expr {$p eq $pid}] }
        dict set seen $p 1
        set p [dict get $parent $p]
    }
    return 0
}

# da::proctree::flatten tree ?order? ?keep?
#
# Returns {PID DEPTH} pairs in tree order. ORDER is a list of PIDs in the
# order of the sort: siblings follow it. With no ORDER, siblings follow
# their PID. KEEP, when given, is a list of the PIDs to show: the result
# has them and their ancestors.
proc da::proctree::flatten {tree {order {}} {keep ""}} {
    set rank [dict create]
    if {[llength $order]} {
        set i 0
        foreach pid $order {
            dict set rank $pid $i
            incr i
        }
    }
    set show ""
    if {$keep ne ""} {
        set show [dict create]
        set parent [dict get $tree parent]
        foreach pid $keep {
            set p $pid
            set guard 0
            while {$p ne "" && ![dict exists $show $p] && [incr guard] < 4096} {
                dict set show $p 1
                set p [expr {[dict exists $parent $p] ? [dict get $parent $p] : ""}]
            }
        }
    }
    set out {}
    foreach pid [Sorted [dict get $tree roots] $rank] {
        Walk $tree $pid 0 $rank $show out
    }
    return $out
}

proc da::proctree::Walk {tree pid depth rank show outvar} {
    upvar 1 $outvar out
    if {$show ne "" && ![dict exists $show $pid]} { return }
    lappend out [list $pid $depth]
    if {[dict exists $tree children $pid]} {
        foreach c [Sorted [dict get $tree children $pid] $rank] {
            Walk $tree $c [expr {$depth + 1}] $rank $show out
        }
    }
}

# PIDs in the order of RANK, else by number.
proc da::proctree::Sorted {pids rank} {
    if {[dict size $rank] == 0} {
        return [lsort -integer $pids]
    }
    set keyed {}
    foreach pid $pids {
        lappend keyed [list [expr {[dict exists $rank $pid] ? [dict get $rank $pid] : 1e9}] $pid]
    }
    set out {}
    foreach k [lsort -real -index 0 $keyed] { lappend out [lindex $k 1] }
    return $out
}

# da::proctree::ancestors tree pid
#
# Returns the PIDs from the root down to the parent of PID.
proc da::proctree::ancestors {tree pid} {
    set parent [dict get $tree parent]
    set out {}
    set p [expr {[dict exists $parent $pid] ? [dict get $parent $pid] : ""}]
    set guard 0
    while {$p ne "" && [dict exists $parent $p] && [incr guard] < 4096} {
        set out [linsert $out 0 $p]
        set next [dict get $parent $p]
        if {$next eq $p} break
        set p $next
    }
    return $out
}
