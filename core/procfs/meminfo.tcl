# What this shows: a parser of /proc/meminfo.
# APIs: Tcl core only: split, string, dict, expr. No Tk, no clock, no file,
#   no random.
# Platforms: Linux. A caller gives the text of the file.
# SPDX-License-Identifier: MIT

# The parser of /proc/meminfo (docs/dev/spec.md, sections 2.2 and 12,
# item 8). The file gives kB, and the record keeps bytes. The used memory
# is the total less the available memory. A kernel older than 3.14 has no
# MemAvailable, so the free memory, the buffers, and the cache stand for it.
# The cache is the buff/cache of `free`: Buffers, Cached, and SReclaimable.

namespace eval da::procfs::meminfo {
    namespace export parse
}

# da::procfs::meminfo::parse text
#
# Returns {total used avail cached swap_total swap_used} in bytes.
proc da::procfs::meminfo::parse {text} {
    set kv [dict create]
    foreach line [split $text \n] {
        set i [string first : $line]
        if {$i < 0} continue
        set v [lindex [string range $line $i+1 end] 0]
        if {[string is entier -strict $v]} {
            dict set kv [string range $line 0 $i-1] [expr {$v * 1024}]
        }
    }
    set total [Get $kv MemTotal]
    if {[dict exists $kv MemAvailable]} {
        set avail [dict get $kv MemAvailable]
    } else {
        set avail [expr {[Get $kv MemFree] + [Get $kv Buffers] + [Get $kv Cached]}]
    }
    set swap [Get $kv SwapTotal]
    return [dict create total $total used [expr {max(0, $total - $avail)}] \
        avail $avail cached [expr {[Get $kv Buffers] + [Get $kv Cached] + [Get $kv SReclaimable]}] \
        swap_total $swap swap_used [expr {max(0, $swap - [Get $kv SwapFree])}]]
}

# A value of the dict of the file, or 0.
proc da::procfs::meminfo::Get {kv key} {
    if {[dict exists $kv $key]} { return [dict get $kv $key] }
    return 0
}
