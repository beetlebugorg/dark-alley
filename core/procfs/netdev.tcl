# What this shows: a parser of /proc/net/dev.
# APIs: Tcl core only: split, string, lindex, dict. No Tk, no clock, no
#   file, no random.
# Platforms: Linux. A caller gives the text of the file.
# SPDX-License-Identifier: MIT

# The parser of the network counters (docs/dev/spec.md, sections 2.2 and
# 12, item 8). After two lines of headers, each line has the name of an
# interface, a colon, eight receive counters, and eight send counters.

namespace eval da::procfs::netdev {
    namespace export parse
}

# da::procfs::netdev::parse text
#
# Returns {IFACE {rx_b tx_b rx_pk tx_pk} ...}.
proc da::procfs::netdev::parse {text} {
    set out [dict create]
    foreach line [split $text \n] {
        set i [string first : $line]
        if {$i < 0} continue
        set name [string trim [string range $line 0 $i-1]]
        set v [string range $line $i+1 end]
        if {[llength $v] < 16 || ![string is entier -strict [lindex $v 0]]} continue
        dict set out $name [dict create rx_b [lindex $v 0] tx_b [lindex $v 8] \
            rx_pk [lindex $v 1] tx_pk [lindex $v 9]]
    }
    return $out
}
