# What this shows: a source of records from the module ztcl::sysinfo.
# APIs: ztcl::sysinfo::sample (ztcl#1413, G1, not shipped yet). Tcl core:
#   dict, info commands. No Tk, no clock, no file.
# Platforms: each, once ztcl#1413, ztcl#1414, and ztcl#1415 ship.
# SPDX-License-Identifier: MIT

# The sysinfo source (docs/dev/spec.md, sections 3.1 and 12, item 48).
#
# The module ztcl::sysinfo reads the numbers of the host in native code,
# so it replaces the procfs source on Linux and is the only source of
# real numbers on macOS and Windows. Until G1 ships, `open` is an error
# that names the gap, and `--source auto` picks procfs.
#
# The assumption of this file: `ztcl::sysinfo::sample ?options?` returns a
# dict in the shape of the record of core/record.tcl, with no `t`.
#
# `map` keeps the fields of the record and gives a reason in `missing`
# for each field that the module gave without one. The sampler sets `t`.

namespace eval da::source::sysinfo {
    variable next 0
    variable S
    variable defaults {-gpu 0 -interval 1000 -detail {}}

    namespace export open configure fields sample close map
}

# da::source::sysinfo::open ?options?
#
# Returns a handle. The options are the ones of the procfs source: -gpu,
# -interval, and -detail. The source gives them to the module.
proc da::source::sysinfo::open {{options {}}} {
    variable next
    variable defaults
    variable S
    if {![llength [info commands ::ztcl::sysinfo::*]]} {
        error "dark-alley: the sysinfo source needs ztcl::sysinfo: ztcl#1413 (G1)"
    }
    set h sysinfo[incr next]
    set S($h) $defaults
    configure $h $options
    return $h
}

# da::source::sysinfo::configure handle options
#
# Changes -gpu, -interval, or -detail of an open source.
proc da::source::sysinfo::configure {h options} {
    variable S
    dict for {k v} $options {
        if {$k ni {-gpu -interval -detail}} {
            error "da::source::sysinfo: unknown option \"$k\""
        }
        dict set S($h) $k $v
    }
    return
}

# da::source::sysinfo::sample handle
#
# Returns the next record, with no `t`.
proc da::source::sysinfo::sample {h} {
    variable S
    return [map [::ztcl::sysinfo::sample {*}$S($h)]]
}

# da::source::sysinfo::fields handle
#
# Returns {present {FIELD ...} missing {FIELD REASON ...}} of one sample.
proc da::source::sysinfo::fields {h} {
    set r [sample $h]
    set missing [dict get $r missing]
    set present {}
    foreach f [dict keys [da::record::fields]] {
        if {$f ne "missing" && ![dict exists $missing $f]
                && ($f eq "t" || [dict exists $r $f])} {
            lappend present $f
        }
    }
    return [dict create present $present missing $missing]
}

# da::source::sysinfo::close handle
proc da::source::sysinfo::close {h} {
    variable S
    unset -nocomplain S($h)
    return
}

# da::source::sysinfo::map sample
#
# Returns the record of a dict of ztcl::sysinfo::sample: the fields of the
# record, with no `t`. A field that the dict has not, and that `missing`
# does not name, gets the reason "ztcl::sysinfo gave no FIELD".
proc da::source::sysinfo::map {sample} {
    set r [dict create]
    set missing [dict create]
    if {[dict exists $sample missing]} { set missing [dict get $sample missing] }
    foreach f [dict keys [da::record::fields]] {
        if {$f in {t missing}} continue
        if {[dict exists $sample $f]} {
            dict set r $f [dict get $sample $f]
        } elseif {![dict exists $missing $f]} {
            dict set missing $f "ztcl::sysinfo gave no $f"
        }
    }
    dict set r missing $missing
    return $r
}
