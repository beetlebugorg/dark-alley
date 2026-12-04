# What this shows: a parser of the DRM keys of /proc/PID/fdinfo/FD.
# APIs: Tcl core only: split, regexp, string, dict, expr. No Tk, no clock,
#   no file, no random.
# Platforms: Linux 5.19 and later. A caller gives the text of each file.
# SPDX-License-Identifier: MIT

# The parser of DRM fdinfo, the GPU use of each process (docs/dev/spec.md,
# sections 2.2 and 12, item 12; the format is in the kernel file
# Documentation/gpu/drm-usage-stats.rst).
#
# An open file of a GPU has the keys drm-driver, drm-pdev, and
# drm-client-id. i915 and amdgpu give the busy time of each engine in
# drm-engine-NAME, in ns. xe gives cycles in drm-cycles-NAME and
# drm-total-cycles-NAME, and no time. The memory of each region is in
# drm-total-REGION, or in drm-memory-REGION on an older amdgpu, with a unit
# KiB or MiB. Two open files of one client have the same drm-client-id, so
# a scan counts each client once.

namespace eval da::procfs::fdinfo {
    variable scale {"" 1 B 1 KiB 1024 MiB 1048576 GiB 1073741824}

    namespace export parse merge
}

# da::procfs::fdinfo::parse text
#
# Returns {driver D pdev P client C engines {NAME NS ...} mem BYTES} of the
# text of one fdinfo file, with cycles and total_cycles for xe, or an
# empty dict when the file is not a DRM file.
proc da::procfs::fdinfo::parse {text} {
    variable scale
    if {[string first drm-driver $text] < 0} { return {} }
    set out [dict create driver "" pdev "" client "" engines [dict create] mem 0]
    set total 0
    set legacy 0
    set has_total 0
    set cycles 0
    set tcycles 0
    set has_cycles 0
    foreach line [split $text \n] {
        set i [string first : $line]
        if {$i < 0} continue
        set key [string range $line 0 $i-1]
        set v [string trim [string range $line $i+1 end]]
        switch -glob -- $key {
            drm-driver { dict set out driver $v }
            drm-pdev { dict set out pdev $v }
            drm-client-id { dict set out client $v }
            drm-engine-capacity-* {}
            drm-engine-* {
                set n [lindex $v 0]
                if {[string is entier -strict $n]} {
                    dict set out engines [string range $key 11 end] $n
                }
            }
            drm-total-cycles-* {
                if {[string is entier -strict $v]} { incr tcycles $v; set has_cycles 1 }
            }
            drm-cycles-* {
                if {[string is entier -strict $v]} { incr cycles $v; set has_cycles 1 }
            }
            drm-total-* - drm-memory-* {
                lassign $v n unit
                if {![string is entier -strict $n] || ![dict exists $scale $unit]} continue
                set bytes [expr {$n * [dict get $scale $unit]}]
                if {[string match drm-total-* $key]} {
                    incr total $bytes
                    set has_total 1
                } else {
                    incr legacy $bytes
                }
            }
        }
    }
    if {[dict get $out driver] eq ""} { return {} }
    dict set out mem [expr {$has_total ? $total : $legacy}]
    if {$has_cycles} {
        dict set out cycles $cycles
        dict set out total_cycles $tcycles
    }
    return $out
}

# da::procfs::fdinfo::merge clients
#
# Returns {PDEV {PID {busy_ns NS mem BYTES} ...} ...} of a list of
# {PID FDINFO ...}, where FDINFO is a result of `parse`. A client id that
# came before is skipped, so each client counts once, for the first PID.
# busy_ns is the sum of the engines; an xe client has cycles and
# total_cycles in place of it.
proc da::procfs::fdinfo::merge {clients} {
    set seen [dict create]
    set out [dict create]
    foreach {pid info} $clients {
        set pdev [dict get $info pdev]
        set id [dict get $info driver]/$pdev/[dict get $info client]
        if {[dict exists $seen $id]} continue
        dict set seen $id 1
        set busy 0
        foreach ns [dict values [dict get $info engines]] { incr busy $ns }
        set p [expr {[dict exists $out $pdev $pid] ? [dict get $out $pdev $pid] : {}}]
        Add p mem [dict get $info mem]
        if {[dict exists $info cycles]} {
            Add p cycles [dict get $info cycles]
            Add p total_cycles [dict get $info total_cycles]
        } else {
            Add p busy_ns $busy
        }
        dict set out $pdev $pid $p
    }
    return $out
}

# Adds N to the key of a dict, from 0 when the key is absent.
proc da::procfs::fdinfo::Add {var key n} {
    upvar 1 $var d
    dict set d $key [expr {([dict exists $d $key] ? [dict get $d $key] : 0) + $n}]
}
