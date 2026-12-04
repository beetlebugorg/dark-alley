# What this shows: the setup of the view model tests: the core, the models, and samples of the made-up source.
# APIs: source.
# Platforms: each.
# SPDX-License-Identifier: MIT

set root [file join [file dirname [info script]] .. ..]
foreach f {
    core/units.tcl core/record.tcl core/rates.tcl core/ring.tcl core/filter.tcl
    core/proctree.tcl core/actions.tcl core/source/fake.tcl
    ui/model/history.tcl ui/model/session.tcl ui/model/procs.tcl ui/model/overview.tcl
    ui/model/cpu.tcl ui/model/memory.tcl ui/model/disks.tcl ui/model/network.tcl
    ui/model/gpu.tcl ui/model/sensors.tcl ui/model/linux.tcl ui/model/macos.tcl
    ui/model/windows.tcl ui/model/palette.tcl
} {
    source [file join $root {*}[file split $f]]
}

# Returns {record rates ring} after N samples of the made-up source of OS.
proc sample_of {os {n 3}} {
    set h [da::source::fake::open [list -os $os -seed 5]]
    set ring [da::ring::create]
    set prev ""
    for {set i 0} {$i < $n} {incr i} {
        set r [da::source::fake::sample $h]
        dict set r t [expr {$i * 1000}]
        set rates [da::rates::compute $prev $r]
        da::ring::push $ring $r $rates
        set prev $r
    }
    da::source::fake::close $h
    return [list $prev $rates $ring]
}
