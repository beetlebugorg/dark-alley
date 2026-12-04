# What this shows: actions on a process behind a flag, with the text of the confirm.
# APIs: Tcl core only: dict, error codes. The real signal waits on the capability
#   `signal` of ztcl#1418 (G6). No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# Actions (docs/dev/spec.md, sections 4 and 12, item 15).
#
# The app is read-only by default. With no `--actions`, `request` gives
# an error with the code {DA ACTIONS OFF} and the hint of the UI. With it,
# `request` sends the signal through the source: the fake source writes
# the signal into its log, and a real source needs the capability
# `signal`, which ztcl 1.0.0-beta.8 does not have. So the real path gives
# an error with the code {DA ACTIONS GAP} and names ztcl#1418.
#
# `confirm` returns the text of the confirm dialog for one process: the
# PID, the name, the user, the command line, and the signal. TERM is the
# default and KILL is the second choice. On Windows the dialog says "End
# process" and says that Windows has no TERM.

namespace eval da::actions {
    variable enabled 0
    variable hint "Start with --actions to end or renice a process."
    variable signals {TERM KILL INT HUP}
    variable gap "sending a signal needs the capability signal: ztcl#1418 (G6)"

    namespace export enable enabled hint signals request confirm gap
}

# da::actions::enable flag
#
# Turns the actions on or off. Only the `--actions` flag of the start
# calls it with 1.
proc da::actions::enable {flag} {
    variable enabled
    set enabled [expr {$flag ? 1 : 0}]
    return $enabled
}

# da::actions::enabled
proc da::actions::enabled {} {
    variable enabled
    return $enabled
}

# da::actions::hint
#
# Returns the hint that the UI shows when the actions are off.
proc da::actions::hint {} {
    variable hint
    return $hint
}

# da::actions::signals
#
# Returns the signals that a user can send, the default first.
proc da::actions::signals {} {
    variable signals
    return $signals
}

# da::actions::gap
#
# Returns the reason of the real path.
proc da::actions::gap {} {
    variable gap
    return $gap
}

# da::actions::request pid sig sender
#
# Sends a signal to a process. SENDER is a command prefix that the call
# runs with the PID and the signal: the `signal` proc of the source. An
# empty SENDER is the real path. Returns the empty string.
proc da::actions::request {pid sig sender} {
    variable enabled
    variable hint
    variable signals
    variable gap
    if {!$enabled} {
        return -code error -errorcode {DA ACTIONS OFF} $hint
    }
    if {![string is entier -strict $pid] || $pid <= 0} {
        return -code error -errorcode {DA ACTIONS PID} "\"$pid\" is not a PID"
    }
    set sig [string toupper $sig]
    if {$sig ni $signals} {
        return -code error -errorcode {DA ACTIONS SIGNAL} "unknown signal \"$sig\": use [join $signals {, }]"
    }
    if {$sender eq ""} {
        return -code error -errorcode {DA ACTIONS GAP} $gap
    }
    {*}$sender $pid $sig
    return
}

# da::actions::confirm row os
#
# Returns the text of the confirm dialog: {title T lines {...} choices
# {SIGNAL LABEL ...} default SIGNAL}. ROW is a dict with pid, name, user,
# and cmd.
proc da::actions::confirm {row os} {
    set pid [dict get $row pid]
    set name [dict get $row name]
    set user [expr {[dict exists $row user] ? [dict get $row user] : "-"}]
    set cmd [expr {[dict exists $row cmd] && [dict get $row cmd] ne "" ? [dict get $row cmd] : "-"}]
    if {$os eq "windows"} {
        return [dict create \
            title "End process $pid?" \
            lines [list "Name: $name" "User: $user" "Command line: $cmd" \
                "Windows has no TERM signal. End process stops the process at once, with no chance to save its work."] \
            choices [list KILL "End process"] \
            default KILL]
    }
    return [dict create \
        title "Send a signal to process $pid?" \
        lines [list "Name: $name" "User: $user" "Command line: $cmd" \
            "TERM asks the process to end. KILL stops it at once, with no chance to save its work."] \
        choices [list TERM "Send TERM" KILL "Send KILL"] \
        default TERM]
}
