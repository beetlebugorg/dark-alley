# What this shows: a confirm dialog over a scrim for an action on a process, with no "do not ask again".
# APIs: place, raise, focus, button -command, bind <Escape>.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The confirm dialog (docs/dev/spec.md, sections 4 and 12, item 29).
#
# The dialog names the PID, the name, the user, the command line, and the
# signal. TERM is the default and KILL is the second choice. On Windows
# the dialog says "End process" and says that Windows has no TERM. Cancel
# and Esc send nothing. The text comes from core/actions.tcl.

namespace eval da::tk::confirm {
    variable open 0
    variable pid ""
    namespace export build show close is_open
}

proc da::tk::confirm::build {} {
    da::tk::w frame .cscrim scrim
    da::tk::w frame .confirm {dialog danger}
    da::tk::L .confirm.t h2 ""
    da::tk::w frame .confirm.lines col
    for {set i 0} {$i < 5} {incr i} {
        da::tk::L .confirm.lines.l$i muted ""
        .confirm.lines.l$i configure -wraplength 420 -justify left
    }
    da::tk::w frame .confirm.a row
    da::tk::w frame .confirm.a.g grow
    da::tk::w button .confirm.a.cancel {} -text "Cancel" -command da::tk::confirm::close
    da::tk::w button .confirm.a.b0 danger -text ""
    da::tk::w button .confirm.a.b1 {} -text ""
    da::tk::L .confirm.err hint ""
    bind .cscrim <Button-1> da::tk::confirm::close
}

# da::tk::confirm::is_open
proc da::tk::confirm::is_open {} {
    variable open
    return $open
}

# da::tk::confirm::show dialog
#
# Shows the text of a confirm of ui/model/procs.tcl kill_request.
proc da::tk::confirm::show {d} {
    variable open
    variable pid
    set pid [dict get $d pid]
    .confirm.t configure -text [dict get $d title]
    set i 0
    foreach l [dict get $d lines] {
        .confirm.lines.l$i configure -text $l
        incr i
    }
    for {} {$i < 5} {incr i} { .confirm.lines.l$i configure -text "" }
    set choices [dict get $d choices]
    set k 0
    foreach b {b0 b1} {
        if {$k < [llength $choices]} {
            set sig [lindex $choices $k]
            .confirm.a.$b configure -text [lindex $choices $k+1] -command [list da::tk::confirm::Send $sig]
            flex .confirm.a.$b
            ztk::class .confirm.a.$b [expr {$sig eq [dict get $d default] ? "add" : "remove"}] danger
        } else {
            flex forget .confirm.a.$b
        }
        incr k 2
    }
    .confirm.err configure -text ""
    place .cscrim -in . -x 0 -y 0 -relwidth 1 -relheight 1
    place .confirm -in . -relx 0.5 -rely 0.35 -anchor center
    raise .cscrim
    raise .confirm
    bind . <Escape> { da::tk::confirm::close; break }
    focus .confirm.a.cancel
    set open 1
}

# da::tk::confirm::close
#
# Closes the dialog and sends nothing.
proc da::tk::confirm::close {} {
    variable open
    place forget .confirm
    place forget .cscrim
    bind . <Escape> { da::tk::keys::Key esc }
    set open 0
}

# Sends the signal; an error of the OS shows in the dialog.
proc da::tk::confirm::Send {sig} {
    variable pid
    if {[catch {da::ui::send_signal $pid $sig} err]} {
        .confirm.err configure -text $err
        return
    }
    close
}
