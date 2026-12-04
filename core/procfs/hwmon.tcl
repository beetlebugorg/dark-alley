# What this shows: parsers of the sensors, the battery, and RAPL of /sys.
# APIs: Tcl core only: dict, regexp, string, expr. No Tk, no clock, no
#   file, no random.
# Platforms: Linux. A caller gives the text of each file.
# SPDX-License-Identifier: MIT

# The parsers of /sys/class/hwmon, /sys/class/thermal,
# /sys/class/power_supply, and /sys/class/powercap (docs/dev/spec.md,
# sections 2.2 and 12, item 10).
#
# Each proc gets a dict {FILE TEXT ...}: the names of the files of one
# folder and their text. The caller reads the folder (section 3.8, rule 2).
#
# The units of the kernel: a temperature in mC, a fan in rpm, a power in
# uW, a current in uA, a voltage in uV, and an energy in uJ. The record
# keeps mC, rpm, mW, and uJ.

namespace eval da::procfs::hwmon {
    namespace export sensors thermal battery energy
}

# da::procfs::hwmon::sensors chip files
#
# Returns {KEY {kind value unit label} ...} of one hwmon folder. KEY is
# CHIP-INPUT, such as coretemp-temp1. The label is the text of the file
# INPUT_label, else "CHIP INPUT".
proc da::procfs::hwmon::sensors {chip files} {
    set out [dict create]
    foreach file [lsort -dictionary [dict keys $files]] {
        if {![regexp {^(temp|fan|power)([0-9]+)_(input|average)$} $file -> kind n which]} continue
        if {$kind ne "power" && $which ne "input"} continue
        set input $kind$n
        # A power with an average and an input gives the average.
        if {$kind eq "power" && $which eq "input" && [dict exists $files ${input}_average]} continue
        set v [string trim [dict get $files $file]]
        if {![string is entier -strict $v]} continue
        set label "$chip $input"
        if {[dict exists $files ${input}_label]} {
            set label [string trim [dict get $files ${input}_label]]
        }
        switch -- $kind {
            temp { set e [dict create kind temp value $v unit mC] }
            fan { set e [dict create kind fan value $v unit rpm] }
            power { set e [dict create kind power value [expr {$v / 1000}] unit mW] }
        }
        dict set e label $label
        dict set out $chip-$input $e
    }
    return $out
}

# da::procfs::hwmon::thermal zone files
#
# Returns {ZONE {kind temp value MC unit mC label TYPE}} of one folder of
# /sys/class/thermal, or an empty dict when it has no temperature.
proc da::procfs::hwmon::thermal {zone files} {
    if {![dict exists $files temp]} { return {} }
    set v [string trim [dict get $files temp]]
    if {![string is entier -strict $v]} { return {} }
    set label $zone
    if {[dict exists $files type]} { set label [string trim [dict get $files type]] }
    return [dict create $zone [dict create kind temp value $v unit mC label $label]]
}

# da::procfs::hwmon::battery files
#
# Returns {pct state power_mw} of one folder of /sys/class/power_supply,
# or an empty dict for a supply that is not a battery. The state is the
# status of the kernel in lower case, such as discharging. The power comes
# from power_now, else from current_now and voltage_now.
proc da::procfs::hwmon::battery {files} {
    if {![dict exists $files type] || [string trim [dict get $files type]] ne "Battery"} {
        return {}
    }
    set out [dict create]
    if {[dict exists $files capacity]} {
        dict set out pct [string trim [dict get $files capacity]]
    }
    if {[dict exists $files status]} {
        dict set out state [string map {" " _} [string tolower [string trim [dict get $files status]]]]
    }
    set pw [Num $files power_now]
    set ua [Num $files current_now]
    set uv [Num $files voltage_now]
    if {$pw ne ""} {
        dict set out power_mw [expr {$pw / 1000}]
    } elseif {$ua ne "" && $uv ne ""} {
        # uA times uV is pW, so 1e9 of it is 1 mW.
        dict set out power_mw [expr {$ua * $uv / 1000000000}]
    }
    return $out
}

# da::procfs::hwmon::energy files
#
# Returns {name NAME uj UJ max_uj MAX} of one RAPL zone of
# /sys/class/powercap, or an empty dict when the zone has no energy_uj.
proc da::procfs::hwmon::energy {files} {
    if {![dict exists $files energy_uj]} { return {} }
    set out [dict create uj [string trim [dict get $files energy_uj]]]
    if {[dict exists $files max_energy_range_uj]} {
        dict set out max_uj [string trim [dict get $files max_energy_range_uj]]
    }
    if {[dict exists $files name]} {
        dict set out name [string trim [dict get $files name]]
    }
    return $out
}

# The whole number of a file of the dict, or the empty string.
proc da::procfs::hwmon::Num {files name} {
    if {![dict exists $files $name]} { return "" }
    set v [string trim [dict get $files $name]]
    if {[string is entier -strict $v]} { return $v }
    return ""
}
