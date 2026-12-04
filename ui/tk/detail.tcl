# What this shows: the detail pane of a drill-down: a process, its trend, its parts, and its actions.
# APIs: ttk::panedwindow add and forget, frame, label, button, canvas, ztk::class.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The detail pane (docs/dev/spec.md, section 3.5, the drill-down).
#
# The route is a list of crumbs: a view, then a process, then a part of
# it. The detail pane shows the last crumb: the process with its stats,
# its trend of 60 s, its command line, and its cgroup, or one part of it.
# The buttons of the actions are off with no --actions, with the hint of
# section 4.

namespace eval da::tk::detail {
    variable open 0
    namespace export build render close
}

# da::tk::detail::build side
proc da::tk::detail::build {side} {
    set p [da::tk::w frame $side.proc col]
    da::tk::w frame $p.head panehead
    da::tk::L $p.head.g {state run} "●"
    da::tk::L $p.head.t h2 ""
    da::tk::L $p.head.k kind ""
    da::tk::w frame $p.head.grow grow
    da::tk::w button $p.head.x {icon ghost} -text "×" -command {da::ui::intent up}
    ztk::tooltip $p.head.x "Close the pane (Esc)"
    da::tk::w frame $p.stats {stats tight}
    foreach {id cap} {cpu CPU mem MEMORY thr THREADS time "CPU TIME"} {
        da::tk::w frame $p.stats.$id stat
        da::tk::L $p.stats.$id.c section $cap
        da::tk::L $p.stats.$id.v statv "-"
    }
    da::tk::L $p.tt section "CPU, LAST 60 SAMPLES"
    da::tk::w canvas $p.sp spark -height 44 -width 300 -highlightthickness 0 -borderwidth 0
    da::tk::w frame $p.kv col
    foreach {id k} {user User state State nice Nice ppid Parent cmd "Command line" cgroup cgroup unit Unit container Container gpu "GPU use"} {
        da::tk::w frame $p.kv.$id kv
        da::tk::L $p.kv.$id.k k $k
        da::tk::L $p.kv.$id.v v "-"
        $p.kv.$id.v configure -wraplength 260 -justify left
    }
    da::tk::L $p.pt section "PARTS"
    da::tk::w frame $p.parts parts
    foreach {part label} {threads Threads files "Open files" cgroup cgroup gpu "GPU use"} {
        da::tk::w button $p.parts.$part {} -text $label -command [list da::ui::intent part $part]
    }
    da::tk::L $p.at section "ACTIONS"
    da::tk::w frame $p.act row
    da::tk::w button $p.act.term {} -text "Send TERM…" -command {da::ui::intent kill TERM}
    da::tk::w button $p.act.kill {} -text "Send KILL…" -command {da::ui::intent kill KILL}
    da::tk::L $p.hint hint ""
    $p.hint configure -wraplength 300 -justify left
    da::tk::w frame $p.part card
    da::tk::L $p.part.t section ""
    da::tk::w frame $p.part.rows col
    da::tk::L $p.part.why reason ""
    $p.part.why configure -wraplength 300 -justify left
}

# da::tk::detail::close
#
# Removes the detail pane from the panedwindow.
proc da::tk::detail::close {} {
    variable open
    if {$open} {
        .app.body.pw forget $::da::tk::SIDE
        set open 0
    }
}

# Adds the detail pane to the panedwindow.
proc da::tk::detail::Open {} {
    variable open
    if {!$open} {
        .app.body.pw add $::da::tk::SIDE -weight 0
        set open 1
        # The pane starts 400 px wide. The user can drag the sash.
        update idletasks
        set w [winfo width .app.body.pw]
        if {$w > 800} { .app.body.pw sashpos 0 [expr {$w - 400}] }
    }
}

# da::tk::detail::render ctx
#
# Draws the last crumb of the route when it is a process or a part, and
# else closes the pane.
proc da::tk::detail::render {ctx} {
    set s [dict get $ctx session]
    set route [da::model::session::route $s]
    if {[llength $route] < 2} {
        close
        return
    }
    Open
    set p $::da::tk::SIDE.proc
    pack $p -fill both -expand 1
    set crumb [lindex $route 1]
    set key [dict get $crumb key]
    set r [dict get $ctx record]
    set rates [dict get $ctx rates]
    set row ""
    foreach x [da::model::procs::rows $r $rates] {
        if {[dict get $x key] eq $key} { set row $x; break }
    }
    if {$row eq ""} {
        $p.head.t configure -text "[dict get $crumb label] ([lindex [split $key :] 0])"
        $p.head.k configure -text "ended"
        $p.head.g configure -text "○"
        ztk::class $p.head.g set state idle
        foreach id {cpu mem thr time} { $p.stats.$id.v configure -text - }
        $p.hint configure -text "The process ended, or it is not in this sample."
        foreach id {user state nice ppid cmd cgroup unit container gpu} { $p.kv.$id.v configure -text - }
        $p.sp delete chart
        foreach b {term kill} { $p.act.$b configure -state disabled }
        flex forget $p.part
        return
    }
    set pid [dict get $row pid]
    $p.head.t configure -text "[dict get $row name]  $pid"
    $p.head.k configure -text [da::model::procs::state_name [dict get $row state]]
    $p.head.g configure -text [expr {[dict get $row state] eq "R" ? "●" : "○"}]
    ztk::class $p.head.g set state [expr {[dict get $row state] eq "R" ? "run" : "idle"}]
    $p.stats.cpu.v configure -text [da::units::pct [dict get $row cpu] 1]
    $p.stats.mem.v configure -text [da::units::bytes [dict get $row mem]]
    $p.stats.thr.v configure -text [expr {[dict get $row threads] eq "" ? "-" : [dict get $row threads]}]
    $p.stats.time.v configure -text [da::units::duration [dict get $row time]]
    set series [da::ring::proc_series [dict get $ctx ring] $key cpu 60]
    if {[llength $series] > 1} {
        da::tk::chart::spark $p.sp $series -color accent
    } else {
        $p.sp delete chart
    }
    foreach {id v} [list user [dict get $row user] state [da::model::procs::state_name [dict get $row state]] \
        nice [dict get $row nice] ppid [dict get $row ppid] cmd [dict get $row cmd] \
        cgroup [dict get $row cgroup] unit [dict get $row unit] container [dict get $row container] \
        gpu [expr {[dict get $row gpu] eq "" ? "" : [da::units::pct [dict get $row gpu] 1]}]] {
        $p.kv.$id.v configure -text [expr {$v eq "" ? "-" : $v}]
    }
    # cgroups, systemd units, and containers are facts of Linux, so the
    # pane of another OS leaves them out (da#65). The OS of a run stays
    # the same, so the rows stay out.
    if {[dict get $ctx os] ne "linux"} {
        foreach id {cgroup unit container} { flex forget $p.kv.$id }
        flex forget $p.parts.cgroup
    }
    set on [dict get $ctx actions]
    foreach b {term kill} { $p.act.$b configure -state [expr {$on ? "normal" : "disabled"}] }
    if {[dict get $ctx os] eq "windows"} {
        $p.act.term configure -text "End process…"
        flex forget $p.act.kill
        $p.act.term configure -command {da::ui::intent kill KILL}
    }
    $p.hint configure -text [expr {$on ? "" : [da::actions::hint]}]
    RenderPart $p $ctx $row [expr {[llength $route] > 2 ? [dict get [lindex $route 2] name] : ""}]
}

# Draws one part of a process, or hides the card of the part.
proc da::tk::detail::RenderPart {p ctx row part} {
    foreach b {threads files cgroup gpu} {
        ztk::class $p.parts.$b [expr {$b eq $part ? "add" : "remove"}] primary
    }
    if {$part eq ""} {
        flex forget $p.part
        return
    }
    foreach c [winfo children $p.part.rows] { destroy $c }
    set r [dict get $ctx record]
    set lines {}
    set why ""
    switch -- $part {
        threads {
            $p.part.t configure -text "THREADS"
            lappend lines [list Count [dict get $row threads]]
            set why "Version 1 reads the count of threads. A list of the threads with their CPU time comes with ztcl::sysinfo (ztcl#1413)."
        }
        files {
            $p.part.t configure -text "OPEN FILES"
            set why "The open files of a process need /proc/PID/fd, which the procfs source does not read in version 1. A process of another user needs root."
        }
        cgroup {
            $p.part.t configure -text "CGROUP"
            set path [dict get $row cgroup]
            if {$path eq ""} {
                set why [da::model::reason $r os_extra.linux.cgroups]
                if {$why eq ""} { set why "Only Linux has cgroups." }
            } else {
                set v [da::model::get $r os_extra linux cgroups $path]
                set pct [da::model::get [dict get $ctx rates] cgroups $path cpu_pct]
                lappend lines [list Path $path] [list CPU [da::units::pct $pct 1]] \
                    [list Memory [da::units::bytes [da::model::get $v mem]]] \
                    [list Processes [da::model::get $v procs]]
            }
        }
        gpu {
            $p.part.t configure -text "GPU USE"
            set any 0
            foreach g [da::model::gpu::gpus $r [dict get $ctx rates]] {
                foreach x [dict get $g procs] {
                    if {[dict get $x pid] == [dict get $row pid]} {
                        lappend lines [list [dict get $g id] "[dict get $x text] busy, [dict get $x mem]"]
                        set any 1
                    }
                }
            }
            if {!$any} { set why "This process uses no GPU in this sample." }
        }
    }
    set i 0
    foreach l $lines {
        set f [da::tk::w frame $p.part.rows.r$i kv]
        da::tk::L $f.k k [lindex $l 0]
        da::tk::L $f.v v [expr {[lindex $l 1] eq "" ? "-" : [lindex $l 1]}]
        $f.v configure -wraplength 280 -justify left
        incr i
    }
    $p.part.why configure -text $why
    flex $p.part
}
