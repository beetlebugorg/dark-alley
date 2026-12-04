# What this shows: the Linux tab: the cgroup tree in a ttk::treeview, units, containers, PSI, and GPU use.
# APIs: ttk::treeview with a tree column and open items, frame, label, canvas meter.
# Platforms: each with ztk. The data comes from the procfs source on Linux, or the fake source.
# SPDX-License-Identifier: MIT

# The Linux tab (docs/dev/spec.md, sections 3.5 and 12, item 33).
#
# PSI shows the pressure of the CPU, the memory, and the I/O over 10 s,
# 60 s, and 300 s. The cgroups are a tree with the CPU, the memory, and
# the count of processes of each group. The units and the containers come
# from the cgroup tree: the state of a unit needs D-Bus (G5), so it shows
# a dash and the reason, and the name of a container needs the socket of
# the engine, so it shows its id.

namespace eval da::tk::views::linux {
    namespace export build render
}

proc da::tk::views::linux::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.top cards
    set p [da::tk::w frame $path.top.psi card]
    da::tk::L $p.t section "PRESSURE (PSI), SOME / FULL"
    da::tk::w frame $p.h thead
    foreach {c t w} {n "" 8 s10 "10 S" 13 s60 "60 S" 13 s300 "300 S" 13} {
        da::tk::L $p.h.$c "" $t -width $w -anchor e
    }
    da::tk::w frame $p.rows col
    da::tk::L $p.why reason ""
    set c [da::tk::w frame $path.top.ct card]
    da::tk::L $c.t section "CONTAINERS, BY ID"
    da::tk::w frame $c.rows col
    da::tk::L $c.why reason "A name needs the socket of the engine, which is equal to root. The app shows the id."
    $c.why configure -wraplength 300 -justify left
    da::tk::w frame $path.trees cards
    set t [da::tk::w frame $path.trees.cg card]
    ztk::class $t add grow
    da::tk::L $t.t section "CGROUPS"
    ttk::treeview $t.tv -columns {cpu mem procs} -show {tree headings} -selectmode browse -height 12
    ztk::class $t.tv add grow
    $t.tv heading #0 -text GROUP -anchor w
    $t.tv column #0 -width 300
    foreach {col title} {cpu CPU mem MEMORY procs PROCS} {
        $t.tv heading $col -text $title -anchor e
        $t.tv column $col -width 80 -anchor e -stretch 0
    }
    set u [da::tk::w frame $path.trees.units card]
    ztk::class $u add grow
    da::tk::L $u.t section "SYSTEMD UNITS WITH A CGROUP"
    ttk::treeview $u.tv -columns {state cpu mem} -show {tree headings} -selectmode browse -height 12
    ztk::class $u.tv add grow
    $u.tv heading #0 -text UNIT -anchor w
    $u.tv column #0 -width 220
    foreach {col title} {state STATE cpu CPU mem MEMORY} {
        $u.tv heading $col -text $title -anchor e
        $u.tv column $col -width 70 -anchor e -stretch 0
    }
    da::tk::L $u.why reason ""
    $u.why configure -wraplength 300 -justify left
    set g [da::tk::w frame $path.gpu card]
    da::tk::L $g.t section "GPU USE BY PROCESS (DRM FDINFO)"
    da::tk::w frame $g.rows col
    da::tk::L $g.why reason ""
}

proc da::tk::views::linux::PsiRow {r} {
    da::tk::w frame $r row
    da::tk::L $r.n muted "" -width 8 -anchor e
    foreach c {s10 s60 s300} { da::tk::L $r.$c num "" -width 13 -anchor e }
}

proc da::tk::views::linux::Line {r} {
    da::tk::w frame $r row
    da::tk::L $r.a mono "" -width 14
    da::tk::L $r.b {num muted} "" -width 8 -anchor e
    da::tk::L $r.c {num muted} "" -width 10 -anchor e
    da::tk::L $r.d {mono muted} ""
}

# Puts the rows of a tree view by id: an item that exists gets new values,
# and an item that left goes away. Returns nothing.
proc da::tk::views::linux::Sync {tv items} {
    set keep [dict create]
    foreach it $items {
        lassign $it id parent text values
        dict set keep $id 1
        if {[$tv exists $id]} {
            $tv item $id -values $values
        } else {
            set p [expr {$parent ne "" && [$tv exists $parent] ? $parent : ""}]
            $tv insert $p end -id $id -text $text -values $values -open [expr {[llength [split $id /]] < 4}]
        }
    }
    foreach id [Walk $tv {}] {
        if {![dict exists $keep $id] && [$tv exists $id]} { $tv delete $id }
    }
}

proc da::tk::views::linux::Walk {tv item} {
    set out {}
    foreach c [$tv children $item] {
        lappend out $c {*}[Walk $tv $c]
    }
    return $out
}

proc da::tk::views::linux::render {path ctx} {
    set r [dict get $ctx record]
    set rates [dict get $ctx rates]
    set psi [da::model::linux::psi $r]
    foreach w [da::tk::pool $path.top.psi.rows p [llength [dict get $psi rows]] da::tk::views::linux::PsiRow] x [dict get $psi rows] {
        $w.n configure -text [dict get $x name]
        foreach t {10 60 300} {
            $w.s$t configure -text "[dict get $x some$t] / [dict get $x full$t]"
        }
    }
    $path.top.psi.why configure -text [dict get $psi reason]
    set cts [da::model::linux::containers $r $rates]
    foreach w [da::tk::pool $path.top.ct.rows c [llength $cts] da::tk::views::linux::Line] x $cts {
        $w.a configure -text [dict get $x id]
        $w.b configure -text [dict get $x cpu]
        $w.c configure -text [dict get $x mem]
        $w.d configure -text [dict get $x engine]
    }
    set items {}
    foreach g [da::model::linux::cgroups $r $rates] {
        set id [dict get $g path]
        set parent [expr {$id eq "/" ? "" : [string range $id 0 [string last / $id]-1]}]
        if {$parent eq "" && $id ne "/"} { set parent / }
        lappend items [list $id $parent [dict get $g name] [list [dict get $g cpu] [dict get $g mem] [dict get $g procs]]]
    }
    Sync $path.trees.cg.tv $items
    set units [da::model::linux::units $r $rates]
    set items {}
    foreach u [dict get $units rows] {
        lappend items [list [dict get $u name] "" [dict get $u name] [list [dict get $u state] [dict get $u cpu] [dict get $u mem]]]
    }
    Sync $path.trees.units.tv $items
    $path.trees.units.why configure -text [expr {[dict get $units state_reason] eq "" ? "" : "STATE: [dict get $units state_reason]"}]
    set gp [lrange [da::model::linux::gpu_procs $r $rates] 0 7]
    foreach w [da::tk::pool $path.gpu.rows g [llength $gp] da::tk::views::linux::Line] x $gp {
        $w.a configure -text [dict get $x pid]
        $w.b configure -text [dict get $x text]
        $w.c configure -text [dict get $x mem]
        $w.d configure -text "[dict get $x name]  ·  [dict get $x card]"
    }
    $path.gpu.why configure -text [expr {[llength $gp] ? "" : "No process uses a GPU in this sample, or the source cannot read the fdinfo of another user."}]
}
