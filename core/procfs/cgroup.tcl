# What this shows: parsers of the cgroup v2 tree, with containers and units.
# APIs: Tcl core only: split, regexp, string, dict, expr. No Tk, no clock,
#   no file, no random.
# Platforms: Linux with cgroup v2. A caller gives the text of each file.
# SPDX-License-Identifier: MIT

# The parsers of cgroups (docs/dev/spec.md, sections 2.2 and 12, item 11).
#
# /proc/PID/cgroup gives the path of a process in the v2 tree on the line
# "0::/PATH". The folder of the path under /sys/fs/cgroup has cpu.stat
# (usage_usec), memory.current (bytes), and io.stat (rbytes and wbytes of
# each device).
#
# A container of Docker or Podman is a leaf docker-ID.scope or
# libpod-ID.scope. Its name needs the socket of the engine, so the record
# has the id only. A systemd unit is a leaf NAME.service or NAME.scope under
# /system.slice, or under the user manager user@UID.service. The state of
# a unit, such as failed, needs D-Bus (ztcl#1417, G5).

namespace eval da::procfs::cgroup {
    namespace export path cpu_stat memory_current io_stat container unit parents
}

# da::procfs::cgroup::path text
#
# Returns the v2 path of the text of /proc/PID/cgroup, or the empty string
# when the text has no line "0::".
proc da::procfs::cgroup::path {text} {
    foreach line [split $text \n] {
        if {[string match 0::* $line]} {
            return [string range $line 3 end]
        }
    }
    return ""
}

# da::procfs::cgroup::cpu_stat text
#
# Returns the CPU time in ns of the text of cpu.stat, or the empty string.
proc da::procfs::cgroup::cpu_stat {text} {
    if {[regexp -line {^usage_usec ([0-9]+)$} $text -> us]} {
        return [expr {$us * 1000}]
    }
    return ""
}

# da::procfs::cgroup::memory_current text
#
# Returns the bytes of the text of memory.current, or the empty string.
proc da::procfs::cgroup::memory_current {text} {
    set v [string trim $text]
    if {[string is entier -strict $v]} { return $v }
    return ""
}

# da::procfs::cgroup::io_stat text
#
# Returns {io_r BYTES io_w BYTES}: the sums over the devices of the text
# of io.stat.
proc da::procfs::cgroup::io_stat {text} {
    set r 0
    set w 0
    foreach line [split $text \n] {
        foreach field [lrange $line 1 end] {
            if {[regexp {^rbytes=([0-9]+)$} $field -> v]} {
                incr r $v
            } elseif {[regexp {^wbytes=([0-9]+)$} $field -> v]} {
                incr w $v
            }
        }
    }
    return [dict create io_r $r io_w $w]
}

# da::procfs::cgroup::container path
#
# Returns the id of the container of a cgroup path, or the empty string.
proc da::procfs::cgroup::container {path} {
    set leaf [string range $path [string last / $path]+1 end]
    if {[regexp {^(?:docker|libpod)-([0-9a-f]+)\.scope$} $leaf -> id]} {
        return $id
    }
    return ""
}

# da::procfs::cgroup::unit path
#
# Returns the name of the systemd unit of a cgroup path, or the empty
# string. A unit is a leaf of .service or .scope under /system.slice or
# under the folder of the user manager.
proc da::procfs::cgroup::unit {path} {
    set leaf [string range $path [string last / $path]+1 end]
    if {![string match *.service $leaf] && ![string match *.scope $leaf]} { return "" }
    if {[string match /system.slice/* $path]
            || [regexp {^/user\.slice/user-[0-9]+\.slice/user@[0-9]+\.service/.+} $path]} {
        return $leaf
    }
    return ""
}

# da::procfs::cgroup::parents path
#
# Returns the path and each parent up to "/", the path first.
proc da::procfs::cgroup::parents {path} {
    set out [list $path]
    while {$path ne "/" && $path ne ""} {
        set path [string range $path 0 [string last / $path]-1]
        if {$path eq ""} { set path / }
        lappend out $path
    }
    return $out
}
