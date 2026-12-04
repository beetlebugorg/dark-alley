# What this shows: parsers of /proc/diskstats and /proc/self/mountinfo.
# APIs: Tcl core only: split, regexp, lindex, dict, format. No Tk, no clock,
#   no file, no random.
# Platforms: Linux. A caller gives the text of each file.
# SPDX-License-Identifier: MIT

# The parsers of the disks (docs/dev/spec.md, sections 2.2 and 12, item 8).
#
# /proc/diskstats has one line for each block device. The record keeps the
# whole disks only, such as sda, nvme0n1, vda, mmcblk0, and dm-0. A
# partition, a loop device, a RAM disk, and a zram device go out. A sector
# of the file is 512 bytes on each device, and io_ticks counts ms.
#
# The size and the free space of a mount need statvfs, and ztcl has no
# command for it (ztcl#1413, G1). `mounts` lists the mounts of the real
# file systems for the day that G1 gives the space.

namespace eval da::procfs::diskstats {
    # The names of the whole disks.
    variable whole {^(sd[a-z]+|vd[a-z]+|xvd[a-z]+|hd[a-z]+|nvme[0-9]+n[0-9]+|mmcblk[0-9]+|dm-[0-9]+|md[0-9]+)$}

    # The types of the file systems of the kernel, with no disk under them.
    variable virtual {
        proc sysfs cgroup cgroup2 tmpfs devtmpfs devpts overlay squashfs mqueue
        debugfs tracefs securityfs pstore bpf configfs fusectl hugetlbfs autofs
        binfmt_misc efivarfs ramfs rpc_pipefs nsfs selinuxfs fuse.gvfsd-fuse
        fuse.portal nfsd
    }

    namespace export parse whole mounts
}

# da::procfs::diskstats::whole name
#
# True for the name of a whole disk.
proc da::procfs::diskstats::whole {name} {
    variable whole
    return [regexp $whole $name]
}

# da::procfs::diskstats::parse text
#
# Returns {NAME {read_b write_b read_ops write_ops busy_ns} ...} of the
# whole disks of the text of /proc/diskstats.
proc da::procfs::diskstats::parse {text} {
    variable whole
    set out [dict create]
    foreach line [split $text \n] {
        lassign $line - - name reads - rsect - writes - wsect - - ticks
        if {$ticks eq "" || ![regexp $whole $name]} continue
        dict set out $name [dict create read_b [expr {$rsect * 512}] \
            write_b [expr {$wsect * 512}] read_ops $reads write_ops $writes \
            busy_ns [expr {$ticks * 1000000}]]
    }
    return $out
}

# da::procfs::diskstats::mounts text
#
# Returns {MOUNT {type TYPE dev DEV} ...} of the real file systems of the
# text of /proc/self/mountinfo. A later mount on the same point replaces
# the one before.
proc da::procfs::diskstats::mounts {text} {
    variable virtual
    set out [dict create]
    foreach line [split $text \n] {
        set sep [string first " - " $line]
        if {$sep < 0} continue
        set mount [lindex [split [string range $line 0 $sep-1] " "] 4]
        lassign [split [string range $line $sep+3 end] " "] type dev
        if {$type in $virtual} continue
        dict set out [Unescape $mount] [dict create type $type dev [Unescape $dev]]
    }
    return $out
}

# Turns the octal escapes of mountinfo, such as \040 for a space, back
# into characters.
proc da::procfs::diskstats::Unescape {s} {
    if {[string first \\ $s] < 0} { return $s }
    set out ""
    while {[regexp -indices {\\([0-7]{3})} $s all oct]} {
        append out [string range $s 0 [lindex $all 0]-1]
        append out [format %c [scan [string range $s {*}$oct] %o]]
        set s [string range $s [lindex $all 1]+1 end]
    }
    return $out$s
}
