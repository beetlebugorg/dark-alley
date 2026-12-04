# What this shows: a command line program on the same core and sources as the GUI.
# APIs: puts, after, exit codes, core/sampler.tcl with no thread, core/trace.tcl,
#   ztcl::json (through core/record.tcl).
# Platforms: each.
# SPDX-License-Identifier: MIT

# The CLI of Dark Alley (docs/dev/spec.md, section 3.7).
#
# `main` reads the arguments and returns the exit status: 0 for a good
# run and for --help, 1 for an error of a run, and 2 for a bad flag. The
# CLI runs the source in its own thread, with no second thread. The
# sources fake and replay have their own time, so the CLI does not wait
# between their samples.

namespace eval da::cli {
    variable version 0.1.0
    variable usage {usage: dark-alley [--source S] [--interval MS] [--once | --count N]
                  [--json] [--sort cpu|mem|pid|name] [--rows N]
                  [--filter QUERY] [--record FILE] [--actions]
       dark-alley fields [--source S] [--json]
       dark-alley signal PID [TERM|KILL|INT|HUP] [--source S] --actions
       dark-alley --help | -h | --version

Dark Alley shows the processors, the memory, the processes, the disks,
the network, the GPUs, and the sensors of this machine, as top does.

  --source S     where the numbers come from (default auto):
                   auto      sysinfo when ztcl has it, else procfs on Linux
                   procfs    /proc and /sys of Linux
                   sysinfo   the module ztcl::sysinfo (ztcl#1413)
                   fake      a made-up machine of this OS; fake:linux,
                             fake:macos, or fake:windows for another OS
                   replay:FILE  a trace that --record wrote
  --interval MS  the time between two samples, from 250 to 60000 (default 1000)
  --once         print one sample and exit (the default)
  --count N      print N samples, one each interval, as top -b -n N does
  --json         print the record and the rates as JSON, one line each sample
  --sort KEY     the order of the processes: cpu, mem, pid, or name
                 (default cpu)
  --rows N       the count of processes to print (default 15)
  --filter QUERY only the processes that match, such as "user:me cpu>5"
  --record FILE  also write each record to a trace file
  --actions      allow the command signal; the GUI then allows ending a process

  fields         list each field of the source, and the reason of each
                 missing field
  signal         send a signal to a process; needs --actions

A number that the source cannot read shows a dash, and `fields` gives
the reason.}

    namespace export main usage
}

# da::cli::usage
proc da::cli::usage {} {
    variable usage
    return $usage
}

# The host OS, as a source name of fake.
proc da::cli::host_os {} {
    return [da::sampler::host_os]
}

# The value of a flag, or an error with code {DA CLI USAGE}.
proc da::cli::Value {argsvar flag} {
    upvar 1 $argsvar args
    if {![llength $args]} {
        return -code error -errorcode {DA CLI USAGE} "$flag needs a value"
    }
    set args [lassign $args v]
    return $v
}

# da::cli::parse argv
#
# Returns the options of a command line as a dict, or an error with the
# code {DA CLI USAGE}.
proc da::cli::parse {argv} {
    set o [dict create cmd run source auto interval 1000 count 1 json 0 sort cpu \
        rows 15 filter "" record "" actions 0 help 0 version 0 pid "" signal TERM]
    # `ztcl run -- FLAGS` passes the `--` on.
    set args $argv
    if {[lindex $args 0] eq "--"} { set args [lrange $args 1 end] }
    if {[llength $args] && [lindex $args 0] in {fields signal}} {
        set args [lassign $args cmd]
        dict set o cmd $cmd
        if {$cmd eq "signal"} {
            if {![llength $args] || [string match -* [lindex $args 0]]} {
                return -code error -errorcode {DA CLI USAGE} "signal needs a PID"
            }
            set args [lassign $args pid]
            dict set o pid $pid
            if {[llength $args] && ![string match -* [lindex $args 0]]} {
                set args [lassign $args sig]
                dict set o signal $sig
            }
        }
    }
    set once 0
    set counted 0
    while {[llength $args]} {
        set args [lassign $args flag]
        switch -- $flag {
            -h - --help { dict set o help 1 }
            --version { dict set o version 1 }
            --source { dict set o source [Value args $flag] }
            --interval {
                set v [Value args $flag]
                if {![da::sampler::interval_ok $v]} {
                    return -code error -errorcode {DA CLI USAGE} "bad --interval \"$v\": use 250 to 60,000 ms"
                }
                dict set o interval $v
            }
            --once { set once 1 }
            --count {
                set v [Value args $flag]
                if {![string is entier -strict $v] || $v < 1} {
                    return -code error -errorcode {DA CLI USAGE} "bad --count \"$v\": use a whole number above 0"
                }
                dict set o count $v
                set counted 1
            }
            --json { dict set o json 1 }
            --sort {
                set v [Value args $flag]
                if {$v ni {cpu mem pid name}} {
                    return -code error -errorcode {DA CLI USAGE} "bad --sort \"$v\": use cpu, mem, pid, or name"
                }
                dict set o sort $v
            }
            --rows {
                set v [Value args $flag]
                if {![string is entier -strict $v] || $v < 0} {
                    return -code error -errorcode {DA CLI USAGE} "bad --rows \"$v\": use a whole number"
                }
                dict set o rows $v
            }
            --filter { dict set o filter [Value args $flag] }
            --record { dict set o record [Value args $flag] }
            --actions { dict set o actions 1 }
            default {
                return -code error -errorcode {DA CLI FLAG} "unknown flag $flag"
            }
        }
    }
    if {$once && $counted} {
        return -code error -errorcode {DA CLI USAGE} "use one of --once and --count"
    }
    return $o
}

# da::cli::main argv
#
# Runs the CLI and returns the exit status.
proc da::cli::main {argv} {
    variable version
    if {[catch {parse $argv} o options]} {
        set code [dict get $options -errorcode]
        puts stderr "dark-alley: $o"
        if {[lindex $code 2] ne "FLAG"} {
            puts stderr "Try dark-alley --help."
        }
        return 2
    }
    if {[dict get $o help]} {
        puts [usage]
        return 0
    }
    if {[dict get $o version]} {
        puts "dark-alley $version"
        return 0
    }
    if {[catch {Run $o} msg options]} {
        set code [dict get $options -errorcode]
        # A source gives its own prefix in some errors.
        regsub {^dark-alley: } $msg {} msg
        puts stderr "dark-alley: $msg"
        # A source that does not exist and a bad filter are errors of the
        # input, as a bad flag.
        if {[lrange $code 0 2] eq {DA SOURCE SPEC} || [lrange $code 0 1] eq {DA FILTER}} {
            return 2
        }
        return 1
    }
    return $msg
}

# Opens the sampler of the source of the options.
proc da::cli::Sampler {o} {
    set os [host_os]
    set spec [dict get $o source]
    set source [da::sampler::resolve $spec $os [expr {![catch {file exists /proc/stat} yes] && $yes}]]
    return [da::sampler::create [list -source $source -interval [dict get $o interval]]]
}

proc da::cli::Run {o} {
    da::actions::enable [dict get $o actions]
    set s [Sampler $o]
    try {
        switch -- [dict get $o cmd] {
            fields { return [Fields $s $o] }
            signal { return [Signal $s $o] }
            run { return [Samples $s $o] }
        }
    } finally {
        da::sampler::destroy $s
    }
}

# The command `fields`.
proc da::cli::Fields {s o} {
    set f [da::sampler::call $s fields]
    if {[dict get $o json]} {
        puts [da::record::encode {o {present l missing {d t}}} $f]
        return 0
    }
    # With auto, the header names the source that auto picked.
    set name [dict get $o source]
    if {$name eq "auto"} {
        set name [da::sampler::source_name [lindex [da::sampler::resolve auto [host_os] \
            [expr {![catch {file exists /proc/stat} yes] && $yes}]] 0]]
    }
    puts "Fields of the source $name:"
    foreach field [dict get $f present] {
        set unit [dict get [da::record::fields] $field unit]
        puts [format "  %-9s %-6s %s" $field $unit [dict get [da::record::fields] $field doc]]
    }
    if {[dict size [dict get $f missing]]} {
        puts ""
        puts "Missing, and why:"
        dict for {field reason} [dict get $f missing] {
            puts [format "  %-16s %s" $field $reason]
        }
    }
    return 0
}

# The command `signal`.
proc da::cli::Signal {s o} {
    set pid [dict get $o pid]
    set sig [dict get $o signal]
    set sender {}
    if {[catch {da::sampler::call $s fields}] == 0 && [SourceHasSignal $s]} {
        set sender [list da::sampler::call $s signal]
    }
    da::actions::request $pid $sig $sender
    puts "dark-alley: sent [string toupper $sig] to $pid"
    return 0
}

proc da::cli::SourceHasSignal {s} {
    if {[catch {da::sampler::call $s signals}]} { return 0 }
    return 1
}

# The samples of a run: --once and --count.
proc da::cli::Samples {s o} {
    set virtual [expr {[lindex [split [dict get $o source] :] 0] in {fake replay}}]
    set trace ""
    if {[dict get $o record] ne ""} {
        set trace [da::trace::create [dict get $o record]]
    }
    set before [da::sampler::step $s]
    if {$trace ne ""} { da::trace::append_record $trace $before }
    set lost [Lost $before]
    for {set i 0} {$i < [dict get $o count] && $lost eq ""} {incr i} {
        if {!$virtual} { after [dict get $o interval] }
        set now [da::sampler::step $s]
        set lost [Lost $now]
        if {$lost ne ""} break
        if {$trace ne ""} { da::trace::append_record $trace $now }
        set rates [da::rates::compute $before $now]
        if {[dict get $o json]} {
            puts [Json $now $rates]
        } else {
            if {$i > 0} { puts "" }
            puts [Table $now $rates $o]
        }
        set before $now
    }
    if {$trace ne ""} { da::trace::finish $trace }
    if {$lost ne ""} {
        return -code error -errorcode {DA SOURCE LOST} "the source is lost: $lost"
    }
    return 0
}

# The reason of a lost source, or "".
proc da::cli::Lost {record} {
    if {[dict exists $record missing source]} { return [dict get $record missing source] }
    return ""
}

# da::cli::Json record rates
#
# Returns one JSON line: {"record": ..., "rates": ...}.
proc da::cli::Json {record rates} {
    return "\{\"record\":[da::record::to_json $record],\"rates\":[da::record::encode [da::record::rates_schema] $rates]\}"
}

# A value of a dict path, or "".
proc da::cli::Get {d args} {
    if {[dict exists $d {*}$args]} { return [dict get $d {*}$args] }
    return ""
}

# The reason of a missing field, as "-  REASON", or "-".
proc da::cli::Dash {record field} {
    if {[dict exists $record missing $field]} {
        return "-  [dict get $record missing $field]"
    }
    return "-"
}

# da::cli::Table record rates options
#
# Returns the text of one sample: the lines of the system and the table
# of the top processes.
proc da::cli::Table {r rates o} {
    set out {}
    set host [Get $r host]
    set load [Get $r cpu load]
    lappend out [format "dark-alley  %s  %s %s  up %s  load %s" \
        [Get $host name] [Get $r os] [Get $host kernel] [da::units::uptime [Get $r uptime]] \
        [expr {$load eq "" ? [Dash $r cpu.load] : [join [lmap l $load {format %.2f $l}] " "]}]]
    set c [Get $rates cpu]
    lappend out [format "CPU   %6s  user %s  system %s  iowait %s  %s cores" \
        [da::units::pct [Get $c total] 1] [da::units::pct [Get $c user] 1] \
        [da::units::pct [Get $c system] 1] [da::units::pct [Get $c iowait] 1] [Get $host cores]]
    if {[dict exists $r mem]} {
        set m [dict get $r mem]
        set line [format "Mem   %s used of %s  avail %s  cache %s  swap %s of %s" \
            [da::units::bytes [Get $m used]] [da::units::bytes [Get $m total]] \
            [da::units::bytes [Get $m avail]] [da::units::bytes [Get $m cached]] \
            [da::units::bytes [Get $m swap_used]] [da::units::bytes [Get $m swap_total]]]
        if {[dict exists $m compressed]} { append line "  compressed [da::units::bytes [dict get $m compressed]]" }
        lappend out $line
    } else {
        lappend out "Mem   [Dash $r mem]"
    }
    set rd 0.0; set wr 0.0; set any 0
    dict for {d v} [Get $rates disks] {
        if {[Get $v read_bps] ne ""} { set rd [expr {$rd + [Get $v read_bps]}]; set any 1 }
        if {[Get $v write_bps] ne ""} { set wr [expr {$wr + [Get $v write_bps]}] }
    }
    lappend out [expr {$any ? "Disk  read [da::units::rate $rd]  write [da::units::rate $wr]" : "Disk  [Dash $r disks]"}]
    set rx 0.0; set tx 0.0; set any 0
    dict for {i v} [Get $rates net] {
        if {[string match lo* $i] || $i eq "Loopback"} continue
        if {[Get $v rx_bps] ne ""} { set rx [expr {$rx + [Get $v rx_bps]}]; set any 1 }
        if {[Get $v tx_bps] ne ""} { set tx [expr {$tx + [Get $v tx_bps]}] }
    }
    lappend out [expr {$any ? "Net   in [da::units::rate $rx]  out [da::units::rate $tx]" : "Net   [Dash $r net]"}]
    if {[dict size [Get $r gpus]]} {
        dict for {id g} [dict get $r gpus] {
            set line [format "GPU   %s %s busy" $id [da::units::pct [Get $g busy_pct]]]
            if {[Get $g mem_used] ne ""} {
                append line "  [da::units::bytes [Get $g mem_used]]"
                if {[Get $g mem_total] ne ""} { append line " of [da::units::bytes [Get $g mem_total]]" }
            }
            if {[Get $g temp_mc] ne ""} { append line "  [da::units::temp [Get $g temp_mc]]" }
            if {[Get $g power_mw] ne ""} { append line "  [da::units::power [Get $g power_mw]]" }
            lappend out $line
        }
    } else {
        lappend out "GPU   [Dash $r gpus]"
    }
    set temps {}
    dict for {n v} [Get $r sensors] {
        if {[Get $v kind] eq "temp" && [llength $temps] < 3} {
            lappend temps "[Get $v label] [da::units::temp [Get $v value]]"
        }
    }
    lappend out [expr {[llength $temps] ? "Temp  [join $temps {  }]" : "Temp  [Dash $r sensors]"}]
    lappend out ""

    set rows [da::model::procs::rows $r $rates]
    set v [da::model::procs::view $rows [list -sort [dict get $o sort] -filter [dict get $o filter] \
        -me [Me $r] -count [dict get $o rows]]]
    lappend out [format "%7s %-10s %1s %6s %9s %4s %10s  %s" PID USER S CPU% MEM THR TIME+ NAME]
    foreach row [dict get $v rows] {
        lappend out [format "%7s %-10s %1s %6s %9s %4s %10s  %s" \
            [dict get $row pid] [string range [dict get $row user] 0 9] [dict get $row state] \
            [expr {[dict get $row cpu] eq "" ? "-" : [format %.1f [dict get $row cpu]]}] \
            [da::units::bytes [dict get $row mem]] [dict get $row threads] \
            [da::units::duration [dict get $row time]] [dict get $row name]]
    }
    lappend out "[dict get $v matched] of [dict get $v total] processes"
    return [join $out \n]
}

# The name of the user of the app, for user:me: the field user of host.
proc da::cli::Me {record} {
    return [Get $record host user]
}
