# What this shows: one project that is a GUI when Tk is present and a CLI when it is not.
# APIs: info commands, info script, source, uplevel, exit.
# Platforms: each.
# SPDX-License-Identifier: MIT

# One project, two programs (docs/dev/spec.md, section 3.7).

namespace eval da {
    # The folder of the app. The web build has no `file normalize`, and
    # the path of `info script` is enough for `source`.
    variable root [file dirname [info script]]

    # The files of each layer, in the order of their needs.
    variable files {
        core {
            core/units.tcl core/record.tcl core/rates.tcl core/ring.tcl
            core/filter.tcl core/proctree.tcl core/trace.tcl core/actions.tcl
            core/procfs/stat.tcl core/procfs/meminfo.tcl core/procfs/diskstats.tcl
            core/procfs/netdev.tcl core/procfs/psi.tcl core/procfs/hwmon.tcl
            core/procfs/drm.tcl core/procfs/cgroup.tcl core/procfs/fdinfo.tcl
            core/source/fake.tcl core/source/replay.tcl core/source/procfs.tcl
            core/source/sysinfo.tcl core/sampler.tcl
        }
        cli {
            ui/model/procs.tcl cli/cli.tcl
        }
    }
}

# da::load group
#
# Sources the files of one group of `da::files`.
proc da::load {group} {
    variable root
    variable files
    foreach f [dict get $files $group] {
        uplevel #0 [list source [file join $root {*}[file split $f]]]
    }
}

da::load core
if {[info commands tk] ne ""} {
    source [file join $da::root ui app.tcl]
    da::ui::start $argv
} else {
    da::load cli
    exit [da::cli::main $argv]
}
