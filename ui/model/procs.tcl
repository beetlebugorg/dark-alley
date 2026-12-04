# What this shows: the view model of the process table: rows, sort, filter, tree, and a window.
# APIs: Tcl core only: dict, lsort, core/filter.tcl, core/proctree.tcl.
#   No Tk, no clock, no file, no random.
# Platforms: each. The Tk view and the CLI use it.
# SPDX-License-Identifier: MIT

# The processes view model (docs/dev/spec.md, sections 3.5 and 12, item 20).
#
# `rows` turns the procs table of a record and the rates into one dict for
# each process, with the keys of core/filter.tcl. `view` sorts, filters,
# and orders the rows as a tree, and returns only the rows of the window
# on the screen, so a renderer updates only those rows.
#
# A row has: key (pid:start), pid, ppid, name, user, state, cpu (percent of
# one core, or empty for a new process), mem (RSS in bytes), vsz,
# threads, nice, time (CPU time in ns), start, cmd, cgroup, unit,
# container, gpu (percent, or empty when the process uses no GPU),
# energy_nj (macOS), and handles (Windows). A column that the source does
# not give is empty.

namespace eval da::model::procs {
    # The sort keys, with the default direction: 1 for the largest first.
    variable sorts {cpu 1 mem 1 pid 0 name 0 user 0 threads 1 time 1 gpu 1 state 0 nice 0}

    # The columns of the table: key, title, width in characters, anchor.
    variable columns {
        {pid PID 7 e}
        {name NAME 22 w}
        {user USER 10 w}
        {state S 2 w}
        {cpu CPU% 6 e}
        {mem MEM 9 e}
        {threads THR 4 e}
        {trend {TREND, 60 S} 14 w}
        {gpu GPU% 5 e}
    }

    namespace export rows view sorts columns unit_of container_of state_name kill_request
}

# da::model::procs::sorts
#
# Returns the sort keys and their default directions.
proc da::model::procs::sorts {} {
    variable sorts
    return $sorts
}

# da::model::procs::columns
#
# Returns the columns of the table.
proc da::model::procs::columns {} {
    variable columns
    return $columns
}

# da::model::procs::unit_of cgroup
#
# Returns the systemd unit of a cgroup path: its last part when that ends
# in .service or .scope, else the empty string.
proc da::model::procs::unit_of {cgroup} {
    set leaf [string range $cgroup [string last / $cgroup]+1 end]
    if {[string match *.service $leaf] || [string match *.scope $leaf]} {
        return $leaf
    }
    return ""
}

# da::model::procs::container_of cgroup
#
# Returns the container id of a cgroup path of Docker or Podman, in 12
# hex digits, or the empty string.
proc da::model::procs::container_of {cgroup} {
    if {[regexp {(?:docker|libpod)-([0-9a-f]{12,64})\.scope} $cgroup -> id]} {
        return [string range $id 0 11]
    }
    return ""
}

# da::model::procs::state_name code
#
# Returns the name of a state code of a process.
proc da::model::procs::state_name {code} {
    set names {R running S sleeping D "disk wait" Z zombie T stopped t traced I idle X dead}
    if {[dict exists $names $code]} { return [dict get $names $code] }
    return $code
}

# da::model::procs::rows record rates
#
# Returns one row dict for each process of the record.
proc da::model::procs::rows {record rates} {
    if {![dict exists $record procs]} { return {} }
    set cols [dict get $record procs cols]
    set idx [dict create]
    foreach c {pid ppid name user state cpu_ns rss vsz threads nice start cgroup cmd energy_nj handles} {
        dict set idx $c [lsearch -exact $cols $c]
    }
    set prates [expr {[dict exists $rates procs] ? [dict get $rates procs] : {}}]
    # The GPU percent of each PID: the sum over the GPUs.
    set gpu [dict create]
    if {[dict exists $rates gpus]} {
        dict for {id g} [dict get $rates gpus] {
            if {![dict exists $g procs]} continue
            dict for {pid pct} [dict get $g procs] {
                if {$pct eq ""} { set pct 0.0 }
                dict set gpu $pid [expr {([dict exists $gpu $pid] ? [dict get $gpu $pid] : 0.0) + $pct}]
            }
        }
    }
    set icg [dict get $idx cgroup]
    set out {}
    foreach r [dict get $record procs rows] {
        set row [dict create]
        foreach {k c} {pid pid ppid ppid name name user user state state mem rss vsz vsz threads threads nice nice start start time cpu_ns cmd cmd energy_nj energy_nj handles handles} {
            set i [dict get $idx $c]
            dict set row $k [expr {$i < 0 ? "" : [lindex $r $i]}]
        }
        set pid [dict get $row pid]
        set key $pid:[dict get $row start]
        dict set row key $key
        dict set row cpu [expr {[dict exists $prates $key] ? [dict get $prates $key cpu_pct] : ""}]
        set cg [expr {$icg < 0 ? "" : [lindex $r $icg]}]
        dict set row cgroup $cg
        dict set row unit [unit_of $cg]
        dict set row container [container_of $cg]
        dict set row gpu [expr {[dict exists $gpu $pid] ? [dict get $gpu $pid] : ""}]
        lappend out $row
    }
    return $out
}

# da::model::procs::view rows ?options?
#
# Returns {rows ROWS depth {DEPTH ...} total N matched N first I} where
# ROWS are the rows of the window. The options:
#   -sort KEY      a key of `sorts` (default cpu)
#   -desc 0|1      the direction (default: the direction of the key)
#   -filter QUERY  a query of core/filter.tcl
#   -me NAME       the user, for user:me
#   -tree 0|1      the rows in tree order; siblings follow the sort
#   -first I       the index of the first row of the window
#   -count N       the rows of the window (default all)
# A bad query gives an error with the code {DA FILTER}.
proc da::model::procs::view {rows {options {}}} {
    variable sorts
    set o [dict merge {-sort cpu -desc "" -filter "" -me "" -tree 0 -first 0 -count ""} $options]
    set key [dict get $o -sort]
    if {![dict exists $sorts $key]} {
        return -code error -errorcode {DA SORT} "unknown sort \"$key\": use [join [dict keys $sorts] {, }]"
    }
    set desc [dict get $o -desc]
    if {$desc eq ""} { set desc [dict get $sorts $key] }
    set total [llength $rows]
    set matched [da::filter::select $rows [dict get $o -filter] [dict get $o -me]]
    set sorted [Sort $matched $key $desc]
    set depths {}
    if {[dict get $o -tree]} {
        set pairs {}
        set bypid [dict create]
        foreach r $rows {
            lappend pairs [list [dict get $r pid] [dict get $r ppid]]
            dict set bypid [dict get $r pid] $r
        }
        set tree [da::proctree::build $pairs]
        set order {}
        foreach r [Sort $rows $key $desc] { lappend order [dict get $r pid] }
        set keep ""
        if {[string trim [dict get $o -filter]] ne ""} {
            set keep {}
            foreach r $matched { lappend keep [dict get $r pid] }
            if {![llength $keep]} { set keep {-} }
        }
        set sorted {}
        foreach pd [da::proctree::flatten $tree $order $keep] {
            lassign $pd pid depth
            if {![dict exists $bypid $pid]} continue
            lappend sorted [dict get $bypid $pid]
            lappend depths $depth
        }
    }
    set first [expr {max(0, [dict get $o -first])}]
    set n [llength $sorted]
    set count [dict get $o -count]
    # A window past the end shows the last full window.
    set room [expr {$count eq "" ? 1 : $count}]
    if {$first > $n - $room} { set first [expr {max(0, $n - $room)}] }
    set last [expr {$count eq "" ? $n - 1 : $first + $count - 1}]
    set window [lrange $sorted $first $last]
    if {[llength $depths]} {
        set depths [lrange $depths $first $last]
    } else {
        set depths [lrepeat [llength $window] 0]
    }
    return [dict create rows $window depth $depths total $total matched [llength $sorted] first $first]
}

# Sorts rows by a key. An empty value goes last in each direction, and
# equal values keep the order of the PID.
proc da::model::procs::Sort {rows key desc} {
    set keyed {}
    set blank {}
    foreach r $rows {
        set v [dict get $r $key]
        if {$v eq ""} {
            lappend blank [list [dict get $r pid] $r]
        } else {
            lappend keyed [list $v [dict get $r pid] $r]
        }
    }
    set text [expr {$key in {name user state}}]
    set keyed [lsort -integer -index 1 $keyed]
    if {$text} {
        set keyed [lsort -dictionary -index 0 {*}[expr {$desc ? "-decreasing" : ""}] $keyed]
    } else {
        set keyed [lsort -real -index 0 {*}[expr {$desc ? "-decreasing" : ""}] $keyed]
    }
    set out {}
    foreach k $keyed { lappend out [lindex $k 2] }
    foreach b [lsort -integer -index 0 $blank] { lappend out [lindex $b 1] }
    return $out
}

# da::model::procs::kill_request row sig actions_on os
#
# Returns what the UI does for a request to end a process: {kind hint
# text H} with the actions off, or {kind confirm ...} with the dialog
# text of core/actions.tcl.
proc da::model::procs::kill_request {row sig actions_on os} {
    if {!$actions_on} {
        return [dict create kind hint text [da::actions::hint]]
    }
    return [dict merge [dict create kind confirm pid [dict get $row pid] signal $sig] \
        [da::actions::confirm $row $os]]
}
