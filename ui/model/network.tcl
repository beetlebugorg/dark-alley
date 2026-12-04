# What this shows: the view model of the network view: the bytes and the packets of each interface.
# APIs: Tcl core only: dict, lsort, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The network view (docs/dev/spec.md, sections 3.5, view 6, and 12, item 21).
#
# `interfaces` returns one row for each interface, the busiest first, and
# the loopback last.

namespace eval da::model::network {
    namespace export interfaces
}

# da::model::network::interfaces record rates
#
# Returns a list of {name N rx T tx T rxp T txp T total_rx T total_tx T
# rx_bps N loopback 0|1}.
proc da::model::network::interfaces {r rates} {
    set rows {}
    dict for {name v} [da::model::get $r net] {
        set rt [da::model::get $rates net $name]
        set rx [da::model::get $rt rx_bps]
        set tx [da::model::get $rt tx_bps]
        set lo [expr {[string match lo* $name] || $name eq "Loopback"}]
        set sum [expr {($rx eq "" ? 0 : $rx) + ($tx eq "" ? 0 : $tx)}]
        lappend rows [list $lo [expr {-$sum}] $name [dict create name $name loopback $lo \
            rx [da::units::rate $rx] tx [da::units::rate $tx] \
            rxp [Pps [da::model::get $rt rx_pps]] txp [Pps [da::model::get $rt tx_pps]] \
            total_rx [da::units::bytes [da::model::get $v rx_b]] total_tx [da::units::bytes [da::model::get $v tx_b]] \
            rx_bps $rx tx_bps $tx]]
    }
    set out {}
    foreach row [lsort -integer -index 0 [lsort -real -index 1 [lsort -dictionary -index 2 $rows]]] {
        lappend out [lindex $row 3]
    }
    return $out
}

proc da::model::network::Pps {v} {
    if {$v eq ""} { return - }
    return "[da::units::count $v]/s"
}
