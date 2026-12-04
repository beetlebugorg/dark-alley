# What this shows: a trace file of JSON lines, one record on each line.
# APIs: open, gets, puts, chan configure, ztcl::json (through core/record.tcl).
# Platforms: each, with the capabilities file and channels.
# SPDX-License-Identifier: MIT

# Traces (docs/dev/spec.md, sections 3.2 and 12, item 7).
#
# A trace is a text file with one record on each line, in the JSON form
# of core/record.tcl. `--record FILE` of the CLI writes one, and the
# source `replay` reads one. A trace of a real machine has the process
# names of a person, so it stays out of git (section 3.8, rule 5).
#
# This file opens the file, and core/record.tcl converts each line.

namespace eval da::trace {
    namespace export create append_record finish read_all parse_lines
}

# da::trace::create path
#
# Opens a new trace for writing and returns the channel. An existing file
# is replaced.
proc da::trace::create {path} {
    set chan [open $path w]
    chan configure $chan -encoding utf-8 -translation lf -buffering line
    return $chan
}

# da::trace::append_record chan record
#
# Writes one record as one line.
proc da::trace::append_record {chan record} {
    puts $chan [da::record::to_json $record]
    return
}

# da::trace::finish chan
proc da::trace::finish {chan} {
    close $chan
    return
}

# da::trace::read_all path
#
# Returns the records of a trace file.
proc da::trace::read_all {path} {
    set chan [open $path r]
    chan configure $chan -encoding utf-8 -translation auto
    set text [read $chan]
    close $chan
    return [parse_lines $text]
}

# da::trace::parse_lines text
#
# Returns the records of the text of a trace. An empty line is skipped. A
# bad line is an error that names the line.
proc da::trace::parse_lines {text} {
    set out {}
    set n 0
    foreach line [split $text \n] {
        incr n
        if {[string trim $line] eq ""} continue
        if {[catch {da::record::from_json $line} record]} {
            return -code error -errorcode [list DA TRACE $n] "line $n of the trace: $record"
        }
        lappend out $record
    }
    return $out
}
