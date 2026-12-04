# What this shows: a page made from the headers of the source files.
# APIs: open, gets, puts, file exists, string map, regexp.
# Platforms: each, with the capabilities file and channels.
# SPDX-License-Identifier: MIT

# Makes docs/api-map.md (docs/dev/spec.md, section 10). The page has one
# row for each area of tools/api-areas.txt: the area, the APIs of the
# header of each file, and the file. The page is not in git.
#
#   ztcl --allow file,channels --tclsh tools/apimap.tcl [--check]
#
# --check writes no page. It exits with 1 when an area names a file that
# is absent, or a .tcl or .css file that has no header of rule 8 of
# AGENTS.md.

namespace eval apimap {
    variable root [file dirname [file dirname [info script]]]
    variable fields {{What this shows} APIs Platforms}
}

# apimap::lines path
#
# Returns the lines of a file of the repository.
proc apimap::lines {path} {
    variable root
    set ch [open [file join $root {*}[file split $path]] r]
    chan configure $ch -encoding utf-8
    set text [read $ch]
    close $ch
    return [split $text \n]
}

# apimap::areas
#
# Returns a list of {AREA FILES}, one for each area of api-areas.txt.
proc apimap::areas {} {
    set out {}
    foreach l [lines tools/api-areas.txt] {
        set l [string trim $l]
        if {$l eq "" || [string index $l 0] eq "#"} { continue }
        set bar [string first | $l]
        if {$bar < 0} { error "api-areas.txt: no bar in \"$l\"" }
        lappend out [list [string trim [string range $l 0 $bar-1]] \
            [string trim [string range $l $bar+1 end]]]
    }
    return $out
}

# apimap::header path
#
# Returns a dict of the header fields of a file, with the SPDX line as
# the key SPDX. A field goes on over the indented lines below it. A file
# of another kind than .tcl or .css returns an empty dict.
proc apimap::header {path} {
    variable fields
    set ext [file extension $path]
    if {$ext ni {.tcl .css}} { return {} }
    set h {}
    set key ""
    foreach l [lrange [lines $path] 0 30] {
        # Strip the comment marks of Tcl and CSS.
        set t [string trim [regsub {^\s*(#|/\*|\*/)?} $l ""]]
        regsub {\s*\*/$} $t "" t
        if {[regexp {SPDX-License-Identifier:\s*(\S+)} $t -> id]} {
            dict set h SPDX $id
            break
        }
        set hit 0
        foreach f $fields {
            if {[string match "$f:*" $t]} {
                set key $f
                dict set h $f [string trim [string range $t [string length $f]+1 end]]
                set hit 1
                break
            }
        }
        if {$hit} { continue }
        if {$key ne "" && [regexp {^\s*(#|\s)\s+\S} $l] && $t ne ""} {
            dict append h $key " $t"
        } else {
            set key ""
        }
    }
    return $h
}

# apimap::problems
#
# Returns a list of the problems of the areas, one line each.
proc apimap::problems {} {
    variable root
    variable fields
    set out {}
    foreach a [areas] {
        lassign $a area files
        foreach f $files {
            if {![file exists [file join $root {*}[file split $f]]]} {
                lappend out "$area: $f is absent"
                continue
            }
            if {[file extension $f] ni {.tcl .css}} { continue }
            set h [header $f]
            foreach k [list {*}$fields SPDX] {
                if {![dict exists $h $k]} {
                    lappend out "$area: $f has no \"$k\" in its header"
                }
            }
            if {[dict exists $h SPDX] && [dict get $h SPDX] ne "MIT"} {
                lappend out "$area: $f is not MIT"
            }
        }
    }
    return $out
}

# apimap::page
#
# Returns the text of docs/api-map.md.
proc apimap::page {} {
    set out "# API map\n\n"
    append out "Each row is an area of ztcl or ztk and the file of Dark Alley that shows it. "
    append out "The APIs come from the header of the file. "
    append out "tools/apimap.tcl makes this page at the docs build.\n\n"
    append out "| Area | APIs | File |\n|---|---|---|\n"
    foreach a [areas] {
        lassign $a area files
        set apis {}
        set links {}
        foreach f $files {
            set h [header $f]
            if {[dict exists $h APIs]} { lappend apis [dict get $h APIs] }
            lappend links "\[`$f`\](https://github.com/beetlebugorg/dark-alley/blob/main/$f)"
        }
        set cells [lmap c [list $area [join $apis " "] [join $links ", "]] {
            string map {| \\|} $c
        }]
        append out "| [join $cells { | }] |\n"
    }
    return $out
}

proc apimap::main {argv} {
    variable root
    set bad [problems]
    foreach p $bad { puts stderr "apimap: $p" }
    if {[llength $bad]} { return 1 }
    if {[lindex $argv 0] eq "--check"} {
        puts "apimap: [llength [areas]] areas, each with a file and a header"
        return 0
    }
    set ch [open [file join $root docs api-map.md] w]
    chan configure $ch -encoding utf-8
    puts -nonewline $ch [page]
    close $ch
    puts "apimap: wrote docs/api-map.md"
    return 0
}

exit [apimap::main $argv]
