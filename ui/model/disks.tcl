# What this shows: the view model of the disks view: the I/O of each disk and the space of each mount.
# APIs: Tcl core only: dict, lsort, core/units.tcl. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The disks view (docs/dev/spec.md, sections 3.5, view 5, and 12, item 21).
#
# `disks` returns one row for each disk, and `mounts` one row for each
# mount. A mount with no size gives the dash and the reason: the procfs
# source of ztcl 1.0.0-beta.8 has no statvfs (G1).

namespace eval da::model::disks {
    namespace export disks mounts
}

# da::model::disks::disks record rates
#
# Returns a list of {name N read T write T rops T wops T busy PCT busytext T}.
proc da::model::disks::disks {r rates} {
    set out {}
    foreach name [lsort -dictionary [dict keys [da::model::get $r disks]]] {
        set v [da::model::get $rates disks $name]
        set busy [da::model::get $v busy_pct]
        lappend out [dict create name $name \
            read [da::units::rate [da::model::get $v read_bps]] \
            write [da::units::rate [da::model::get $v write_bps]] \
            rops [Ops [da::model::get $v read_ops]] \
            wops [Ops [da::model::get $v write_ops]] \
            busy $busy busytext [da::units::pct $busy] \
            read_bps [da::model::get $v read_bps] write_bps [da::model::get $v write_bps]]
    }
    return $out
}

proc da::model::disks::Ops {v} {
    if {$v eq ""} { return - }
    return "[format %.0f $v]/s"
}

# da::model::disks::mounts record
#
# Returns a list of {mount M type T dev D size T free T used_pct PCT reason R}.
proc da::model::disks::mounts {r} {
    set out {}
    if {![dict exists $r fs]} {
        set why [da::model::reason $r fs]
        if {$why eq ""} { set why "the source gives no mounts" }
        return [list [dict create mount - type "" dev "" size - free - used_pct "" reason $why]]
    }
    foreach mount [lsort -dictionary [dict keys [dict get $r fs]]] {
        set v [dict get $r fs $mount]
        set size [da::model::get $v size]
        set free [da::model::get $v free]
        set why ""
        if {$size eq ""} {
            set why [da::model::reason $r fs.size fs]
            if {$why eq ""} { set why "no size in this sample" }
        }
        set pct [expr {$size ne "" && $free ne "" && $size > 0 ? 100.0 * ($size - $free) / $size : ""}]
        lappend out [dict create mount $mount type [da::model::get $v type] dev [da::model::get $v dev] \
            size [da::units::bytes $size] free [da::units::bytes $free] used_pct $pct reason $why]
    }
    return $out
}
