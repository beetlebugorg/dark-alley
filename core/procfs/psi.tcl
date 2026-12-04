# What this shows: a parser of the pressure files of /proc/pressure.
# APIs: Tcl core only: split, regexp, dict. No Tk, no clock, no file, no
#   random.
# Platforms: Linux 4.20 and later. A caller gives the text of each file.
# SPDX-License-Identifier: MIT

# The parser of PSI, the pressure stall information (docs/dev/spec.md,
# sections 2.2 and 12, item 8). Each of /proc/pressure/cpu, memory, and io
# has a line "some" and a line "full" with the averages over 10, 60, and
# 300 s, in percent. A kernel before 5.13 has no line "full" for the CPU,
# and its keys are then absent.

namespace eval da::procfs::psi {
    namespace export parse
}

# da::procfs::psi::parse text
#
# Returns {some10 some60 some300 full10 full60 full300} in percent.
proc da::procfs::psi::parse {text} {
    set out [dict create]
    foreach line [split $text \n] {
        if {[regexp {^(some|full) avg10=([0-9.]+) avg60=([0-9.]+) avg300=([0-9.]+)} \
                $line -> kind a10 a60 a300]} {
            dict set out ${kind}10 $a10
            dict set out ${kind}60 $a60
            dict set out ${kind}300 $a300
        }
    }
    return $out
}
