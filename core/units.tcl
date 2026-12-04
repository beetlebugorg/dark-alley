# What this shows: the fixed units of the record and their text form.
# APIs: Tcl core only: format, expr, string. No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The units of Dark Alley (docs/dev/spec.md, section 3.2, rule 2).
#
# A record keeps each number in one fixed unit: ns for time, bytes for
# sizes, milli-degrees C for temperatures, mW for power, uJ for energy,
# and MHz for frequencies. The procs here turn a number of a fixed unit
# into text for a person. Each proc returns the dash "-" for an empty
# value, so a field with no number shows a dash.

namespace eval da::units {
    # The units of the record, by kind.
    variable units {
        time ns
        size bytes
        temp mC
        power mW
        energy uJ
        freq MHz
        rate bytes/s
        pct %
    }
    namespace export units bytes rate pct temp power freq duration count \
        uptime clock_hms
}

# da::units::units
#
# Returns a dict of the kinds of the record and the unit of each kind.
proc da::units::units {} {
    variable units
    return $units
}

# da::units::bytes n
#
# Returns a size in binary units: "0 B", "512 B", "1.5 KiB", "21 MiB",
# "3.82 GiB". A size under 10 of a unit has one decimal, and a GiB or
# a TiB has two.
proc da::units::bytes {n} {
    if {$n eq ""} { return - }
    set neg [expr {$n < 0 ? "-" : ""}]
    set n [expr {abs(double($n))}]
    if {$n < 1024} { return "$neg[format %.0f $n] B" }
    foreach u {KiB MiB GiB TiB PiB} {
        set n [expr {$n / 1024.0}]
        if {$n < 1024 || $u eq "PiB"} { break }
    }
    if {$u in {GiB TiB PiB}} {
        return "$neg[format %.2f $n] $u"
    }
    if {$n < 10} {
        return "$neg[format %.1f $n] $u"
    }
    return "$neg[format %.0f $n] $u"
}

# da::units::rate n
#
# Returns bytes per second: "0 B/s", "12 KiB/s".
proc da::units::rate {n} {
    if {$n eq ""} { return - }
    return "[bytes $n]/s"
}

# da::units::pct n ?digits?
#
# Returns a percent with DIGITS decimals (default 0): "7%", "12.5%".
proc da::units::pct {n {digits 0}} {
    if {$n eq ""} { return - }
    return "[format %.${digits}f $n]%"
}

# da::units::temp mc
#
# Returns milli-degrees C as whole degrees: "54 °C".
proc da::units::temp {mc} {
    if {$mc eq ""} { return - }
    return "[format %.0f [expr {$mc / 1000.0}]] °C"
}

# da::units::power mw
#
# Returns mW as watts: "850 mW", "12.4 W", "180 W".
proc da::units::power {mw} {
    if {$mw eq ""} { return - }
    if {abs($mw) < 1000} { return "[format %.0f $mw] mW" }
    set w [expr {$mw / 1000.0}]
    if {abs($w) < 100} { return "[format %.1f $w] W" }
    return "[format %.0f $w] W"
}

# da::units::freq mhz
#
# Returns MHz as "800 MHz" or "3.40 GHz".
proc da::units::freq {mhz} {
    if {$mhz eq ""} { return - }
    if {$mhz < 1000} { return "[format %.0f $mhz] MHz" }
    return "[format %.2f [expr {$mhz / 1000.0}]] GHz"
}

# da::units::duration ns
#
# Returns a CPU time as "h:mm:ss" from 1 hour, else "m:ss.cc", as top
# shows the TIME+ column.
proc da::units::duration {ns} {
    if {$ns eq ""} { return - }
    set cs [expr {wide($ns) / 10000000}]
    set s [expr {$cs / 100}]
    if {$s >= 3600} {
        return [format "%d:%02d:%02d" [expr {$s / 3600}] [expr {($s / 60) % 60}] [expr {$s % 60}]]
    }
    return [format "%d:%02d.%02d" [expr {$s / 60}] [expr {$s % 60}] [expr {$cs % 100}]]
}

# da::units::count n
#
# Returns a count with SI suffixes: "950", "12.3K", "1.2M".
proc da::units::count {n} {
    if {$n eq ""} { return - }
    set a [expr {abs(double($n))}]
    if {$a < 1000} { return [format %.0f $n] }
    if {$a < 1e6} { return "[format %.1f [expr {$n / 1e3}]]K" }
    if {$a < 1e9} { return "[format %.1f [expr {$n / 1e6}]]M" }
    return "[format %.1f [expr {$n / 1e9}]]G"
}

# da::units::uptime seconds
#
# Returns an uptime as "3d 04:12" or "04:12:09".
proc da::units::uptime {seconds} {
    if {$seconds eq ""} { return - }
    set s [expr {wide($seconds)}]
    set d [expr {$s / 86400}]
    set h [expr {($s / 3600) % 24}]
    set m [expr {($s / 60) % 60}]
    if {$d > 0} { return [format "%dd %02d:%02d" $d $h $m] }
    return [format "%02d:%02d:%02d" $h $m [expr {$s % 60}]]
}

# da::units::clock_hms ms
#
# Returns a time of a source, in ms since its start, as "hh:mm:ss".
proc da::units::clock_hms {ms} {
    if {$ms eq ""} { return - }
    set s [expr {wide($ms) / 1000}]
    return [format "%02d:%02d:%02d" [expr {$s / 3600}] [expr {($s / 60) % 60}] [expr {$s % 60}]]
}
