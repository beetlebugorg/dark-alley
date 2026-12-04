# What this shows: the view model of the Linux tab: cgroups, containers, units, PSI, and GPU use.
# APIs: Tcl core only: dict, lsort, string, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each. The procfs source fills it on Linux; the fake source fills it anywhere.
# SPDX-License-Identifier: MIT

# The Linux tab (docs/dev/spec.md, sections 3.5 and 12, item 23).
#
# `psi` returns the pressure of the CPU, the memory, and the I/O, with the
# averages of 10 s, 60 s, and 300 s. `cgroups` returns the cgroup tree in
# order, with the depth of each group. `units` returns the systemd units
# that have a cgroup; their state needs D-Bus (G5), so the state is a
# dash with the reason. `containers` returns the cgroups of Docker and
# Podman by id, and `gpu_procs` the processes that use a GPU.

namespace eval da::model::linux {
    namespace export psi cgroups units containers gpu_procs
}

# da::model::linux::psi record
#
# Returns {rows {{name some10 some60 some300 full10 full60 full300} ...}
# reason R}.
proc da::model::linux::psi {r} {
    set psi [da::model::get $r os_extra linux psi]
    if {![dict size $psi]} {
        set why [da::model::reason $r os_extra.linux.psi os_extra]
        return [dict create rows {} reason [expr {$why eq "" ? "no pressure data: the kernel needs CONFIG_PSI" : $why}]]
    }
    set rows {}
    foreach k {cpu memory io} {
        if {![dict exists $psi $k]} continue
        set v [dict get $psi $k]
        set row [dict create name [dict get {cpu CPU memory Memory io I/O} $k]]
        foreach f {some10 some60 some300 full10 full60 full300} {
            set x [da::model::get $v $f]
            dict set row $f [expr {$x eq "" ? "-" : "[format %.2f $x]%"}]
            dict set row ${f}_n $x
        }
        lappend rows $row
    }
    return [dict create rows $rows reason ""]
}

# da::model::linux::cgroups record rates ?maxdepth?
#
# Returns a list of {path P name N depth D cpu T cpu_pct PCT mem T procs N
# unit U container C}, in tree order. The root has depth 0.
proc da::model::linux::cgroups {r rates {maxdepth 6}} {
    set cg [da::model::get $r os_extra linux cgroups]
    set out {}
    foreach path [lsort -dictionary [dict keys $cg]] {
        set v [dict get $cg $path]
        set depth [expr {$path eq "/" ? 0 : [llength [lsearch -all [split $path ""] /]]}]
        if {$depth > $maxdepth} continue
        set pct [da::model::get $rates cgroups $path cpu_pct]
        set name [expr {$path eq "/" ? "/" : [string range $path [string last / $path]+1 end]}]
        lappend out [dict create path $path name $name depth $depth cpu_pct $pct \
            cpu [da::units::pct $pct 1] mem [da::units::bytes [da::model::get $v mem]] \
            procs [da::model::get $v procs] unit [da::model::get $v unit] \
            container [da::model::get $v container]]
    }
    return $out
}

# da::model::linux::units record rates
#
# Returns {rows {{name state cpu mem procs} ...} state_reason R}.
proc da::model::linux::units {r rates} {
    set units [da::model::get $r os_extra linux units]
    set why [da::model::reason $r units.state]
    set rows {}
    foreach name [lsort -dictionary [dict keys $units]] {
        set v [dict get $units $name]
        set state [da::model::get $v state]
        set pct [da::model::get $rates units $name cpu_pct]
        lappend rows [dict create name $name state [expr {$state eq "" ? "-" : $state}] \
            cpu [da::units::pct $pct 1] cpu_pct $pct mem [da::units::bytes [da::model::get $v mem]] \
            procs [da::model::get $v procs]]
    }
    return [dict create rows $rows state_reason $why]
}

# da::model::linux::containers record rates
#
# Returns a list of {id I path P cpu T mem T procs N}, and a reason for
# the missing names: a name needs the socket of the engine.
proc da::model::linux::containers {r rates} {
    set out {}
    dict for {path v} [da::model::get $r os_extra linux cgroups] {
        set id [da::model::get $v container]
        if {$id eq ""} continue
        set pct [da::model::get $rates cgroups $path cpu_pct]
        lappend out [dict create id [string range $id 0 11] path $path cpu [da::units::pct $pct 1] \
            mem [da::units::bytes [da::model::get $v mem]] procs [da::model::get $v procs] \
            engine [expr {[string match */docker-* $path] ? "docker" : "podman"}]]
    }
    return $out
}

# da::model::linux::gpu_procs record rates
#
# Returns the processes that use a GPU, the busiest first:
# {{pid name gpu card pct text mem} ...}.
proc da::model::linux::gpu_procs {r rates} {
    set out {}
    foreach g [da::model::gpu::gpus $r $rates] {
        foreach p [dict get $g procs] {
            lappend out [dict merge $p [dict create card [dict get $g id]]]
        }
    }
    return [lsort -command da::model::gpu::ByPct $out]
}
