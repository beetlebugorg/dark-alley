# What this shows: parsers of the CPU and process files of /proc.
# APIs: Tcl core only: string, scan, lindex, lassign, split, regexp, dict. No Tk,
#   no clock, no file, no random.
# Platforms: Linux. A caller gives the text of each file.
# SPDX-License-Identifier: MIT

# The parsers of /proc/stat, /proc/PID/stat, /proc/PID/status,
# /proc/PID/cmdline, /proc/uptime, /proc/loadavg, /etc/passwd, and the CPU
# lists of /sys (docs/dev/spec.md, sections 2.2 and 12, item 8).
#
# Each proc gets the text of one file and opens no file (section 3.8,
# rule 2). The kernel counts CPU time in clock ticks. CLK_TCK is 100 on
# each Linux of today, so one tick is 10,000,000 ns. The size of a page is
# 4096 bytes, as on x86-64 and on most arm64 kernels.

namespace eval da::procfs::stat {
    # The ns of one clock tick, for a CLK_TCK of 100.
    variable tick_ns 10000000
    # The bytes of one page.
    variable page 4096

    namespace export cpu proc status cmdline uptime loadavg passwd cpulist model
}

# da::procfs::stat::cpu text
#
# Returns {total COUNTERS cores {COUNTERS ...}} of the text of /proc/stat.
# COUNTERS is a dict of ns: user (user and nice), system, idle, iowait, and
# other (irq, softirq, and steal).
proc da::procfs::stat::cpu {text} {
    variable tick_ns
    set total {}
    set cores {}
    foreach line [split $text \n] {
        if {![string match cpu* $line]} continue
        lassign $line name user nice system idle iowait irq softirq steal
        foreach v {nice iowait irq softirq steal} {
            if {[set $v] eq ""} { set $v 0 }
        }
        set c [dict create \
            user [expr {($user + $nice) * $tick_ns}] \
            system [expr {$system * $tick_ns}] \
            idle [expr {$idle * $tick_ns}] \
            iowait [expr {$iowait * $tick_ns}] \
            other [expr {($irq + $softirq + $steal) * $tick_ns}]]
        if {$name eq "cpu"} {
            set total $c
        } else {
            lappend cores $c
        }
    }
    return [dict create total $total cores $cores]
}

# da::procfs::stat::proc text
#
# Returns the list {pid ppid name state cpu_ns threads nice start vsz rss}
# of the text of /proc/PID/stat, or an empty list for a text that is not
# one. The name is between the first "(" and the last ")", so a name with
# spaces and parentheses reads whole. cpu_ns is utime and stime, start is
# the start time in ns since the boot, and vsz and rss are in bytes.
proc da::procfs::stat::proc {text} {
    variable tick_ns
    variable page
    set open [string first ( $text]
    set close [string last ) $text]
    if {$open < 0 || $close < $open} { return {} }
    # The fields after the name, from field 3 (state) of proc(5) on. A
    # scan with skips costs less than a split of the 50 fields.
    if {[scan [string range $text $close+2 end] \
            {%s %d %*d %*d %*d %*d %*u %*u %*u %*u %*u %u %u %*d %*d %*d %d %d %*d %u %u %d} \
            state ppid utime stime nice threads start vsz rss] != 9} {
        return {}
    }
    return [list [string trim [string range $text 0 $open-1]] $ppid \
        [string range $text $open+1 $close-1] $state [expr {($utime + $stime) * $tick_ns}] \
        $threads $nice [expr {$start * $tick_ns}] $vsz [expr {$rss * $page}]]
}

# da::procfs::stat::status text
#
# Returns {name NAME uid UID} of the text of /proc/PID/status. UID is the
# real user id. A key that the text has not is absent.
proc da::procfs::stat::status {text} {
    set out [dict create]
    foreach line [split $text \n] {
        if {[string match Name:* $line]} {
            dict set out name [string trim [string range $line 5 end]]
        } elseif {[string match Uid:* $line]} {
            dict set out uid [lindex [string range $line 4 end] 0]
            break
        }
    }
    return $out
}

# da::procfs::stat::cmdline text
#
# Returns the command line of the text of /proc/PID/cmdline: the NUL bytes
# between the arguments become spaces.
proc da::procfs::stat::cmdline {text} {
    return [string map [list \0 " "] [string trimright $text \0]]
}

# da::procfs::stat::uptime text
#
# Returns the whole seconds since the boot of the text of /proc/uptime.
proc da::procfs::stat::uptime {text} {
    set s [lindex $text 0]
    if {![string is double -strict $s]} { return "" }
    return [expr {wide($s)}]
}

# da::procfs::stat::loadavg text
#
# Returns {1m 5m 15m} of the text of /proc/loadavg.
proc da::procfs::stat::loadavg {text} {
    return [lrange $text 0 2]
}

# da::procfs::stat::passwd text
#
# Returns a dict {UID NAME ...} of the text of /etc/passwd.
proc da::procfs::stat::passwd {text} {
    set out [dict create]
    foreach line [split $text \n] {
        if {$line eq "" || [string index $line 0] eq "#"} continue
        set f [split $line :]
        if {[llength $f] < 3} continue
        set uid [lindex $f 2]
        if {![dict exists $out $uid]} { dict set out $uid [lindex $f 0] }
    }
    return $out
}

# da::procfs::stat::cpulist text
#
# Returns the CPU numbers of a list of ranges such as "0-7,16", as in
# /sys/devices/cpu_core/cpus.
proc da::procfs::stat::cpulist {text} {
    set out {}
    foreach part [split [string trim $text] ,] {
        if {[regexp {^([0-9]+)-([0-9]+)$} $part -> a b]} {
            for {set i $a} {$i <= $b} {incr i} { lappend out $i }
        } elseif {[string is entier -strict $part]} {
            lappend out $part
        }
    }
    return $out
}

# da::procfs::stat::model text
#
# Returns the "model name" of the text of /proc/cpuinfo, or the empty
# string.
proc da::procfs::stat::model {text} {
    if {[regexp -line {^model name\s*:\s*(.*)$} $text -> m]} {
        return [string trim $m]
    }
    return ""
}
