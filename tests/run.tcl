# What this shows: a small runner of .test files for a run with capabilities.
# APIs: source, uplevel, catch, exit codes.
# Platforms: each.
# SPDX-License-Identifier: MIT

# `ztcl test` runs the tests with no capability, so a test that needs
# the clock, a temporary folder, or the real /proc skips there. This
# runner gives the commands of tcltest that the tests use (test,
# testConstraint, cleanupTests) and runs one file in a ztcl that has
# the capabilities of the command line:
#
#   ztcl --allow file,channels,clock,event --tclsh tests/run.tcl tests/core/ring.test
#
# The exit code is 1 when a test fails. tools/test.sh runs each file of
# tests/ with it.

set ::T(pass) 0
set ::T(fail) 0
set ::T(skip) 0
array set ::C {}

proc testConstraint {name {value ""}} {
    if {$value ne ""} { set ::C($name) $value }
    return [expr {[info exists ::C($name)] ? $::C($name) : 0}]
}

proc test {name description args} {
    set o [dict merge {-constraints {} -setup {} -body {} -cleanup {} -result {} -returnCodes {ok return}} $args]
    foreach c [dict get $o -constraints] {
        if {![testConstraint $c]} {
            incr ::T(skip)
            return
        }
    }
    uplevel #0 [dict get $o -setup]
    set code [catch {uplevel #0 [dict get $o -body]} result]
    uplevel #0 [dict get $o -cleanup]
    set codes [lmap c [dict get $o -returnCodes] {
        dict get {ok 0 error 1 return 2 break 3 continue 4} $c
    }]
    if {$code in $codes && $result eq [dict get $o -result]} {
        incr ::T(pass)
    } else {
        incr ::T(fail)
        puts "==== $name $description FAILED"
        puts "---- code $code, result: $result"
        puts "---- expected: [dict get $o -result]"
    }
}

proc cleanupTests {} {
    puts "$::T(file):\tTotal\t[expr {$::T(pass) + $::T(fail) + $::T(skip)}]\tPassed\t$::T(pass)\tSkipped\t$::T(skip)\tFailed\t$::T(fail)"
}

if {[llength $argv] != 1} {
    puts stderr "usage: ztcl --allow ... --tclsh tests/run.tcl FILE.test"
    exit 2
}
set ::T(file) [lindex $argv 0]
set argv {}
source $::T(file)
exit [expr {$::T(fail) > 0}]
