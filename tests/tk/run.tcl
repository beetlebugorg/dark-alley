# What this shows: tests of a Tk UI with no display: keys, text, and clicks through ztk::inject.
# APIs: ztk::inject (key, text, press, release), ztk::tree, update, after, exit.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The flows of the GUI (docs/dev/spec.md, sections 6 and 12, item 38).
#
#   ztk --headless --exit-after-frames 2000 main.tcl --source fake:linux --freeze 8 --test tests/tk/run.tcl
#
# ui/app.tcl sources this file after the start. The flows run once the
# window is on the screen. Each check prints one line, and the exit code
# is the count of failed checks. A flow uses only input events and reads
# the state of the session, so it tests the keys, the bindings, and the
# intents together.

namespace eval da::tktest {
    variable pass 0
    variable fail 0
}

proc da::tktest::check {name got want} {
    variable pass
    variable fail
    if {$got eq $want} {
        incr pass
        puts "ok    $name"
    } else {
        incr fail
        puts "FAIL  $name: got \"$got\", want \"$want\""
    }
}

# The state of the session and the procs options.
proc da::tktest::view {} { da::model::session::view $::da::ui::session }
proc da::tktest::route_len {} { llength [da::model::session::route $::da::ui::session] }
proc da::tktest::behind {} { dict get $::da::ui::session behind }

proc da::tktest::key {k {state 0}} {
    ztk::inject . key $k -state $state
    update
}

# Clicks the center of a widget.
proc da::tktest::click {path} {
    foreach row [ztk::tree .] {
        lassign $row p class x y w h mapped
        if {$p eq $path} {
            set cx [expr {$x + $w / 2}]
            set cy [expr {$y + $h / 2}]
            ztk::inject . motion $cx $cy
            ztk::inject . press 1 $cx $cy
            ztk::inject . release 1 $cx $cy
            update
            return
        }
    }
    error "no widget $path on the screen"
}

proc da::tktest::run {} {
    variable fail
    focus -force .
    update

    # Each row of the nav keeps the order of its children, with a count
    # or with none (da#56).
    set order {}
    foreach v [da::model::session::views] {
        lappend order [lmap w [flex slaves .app.body.nav.$v] {string range [file extension $w] 1 end}]
    }
    check "each row of the nav is glyph, name, grow, count, key" [lsort -unique $order] {{g n grow c k}}

    # The keys 1 to 9 select the views.
    key 3
    check "key 3 shows the CPU view" [view] cpu
    key 9
    check "key 9 shows the OS tab" [view] os
    key 2
    check "key 2 shows the processes" [view] procs

    # A click on the nav.
    click .app.body.nav.memory.n
    check "a click on Memory in the nav" [view] memory
    key BackSpace
    check "Backspace goes back" [view] procs

    # Up and Down select a row, Return opens it, Esc closes it.
    key Down
    set sel [da::ui::selected procs]
    check "Down selects a process" [expr {$sel ne ""}] 1
    key Return
    check "Return opens the detail pane" [route_len] 2
    check "the pane is in the panedwindow" [expr {$::da::tk::SIDE in [.app.body.pw panes]}] 1
    key Escape
    check "Esc closes the pane" [route_len] 1

    # The kill key with no --actions shows the hint.
    if {![da::actions::enabled]} {
        key Down
        key k
        check "k with no --actions shows the hint" [$::da::tk::M.crumbs.hint cget -text] [da::actions::hint]
    }

    # The filter: / focuses it, the text filters, Esc clears it.
    key slash
    check "/ focuses the filter" [focus] $::da::tk::M.crumbs.filter
    ztk::inject . text "user:root"
    update
    check "the text goes into the filter" [dict get $::da::ui::procs_options -filter] user:root
    da::ui::Render
    check "the filter keeps the rows of root" [expr {$::da::tk::views::procs::matched < [llength [da::model::procs::rows {*}[da::ring::at $::da::ui::ring 0]]]}] 1
    key 3
    check "a digit in the filter is text, not a view" [view] procs
    key Escape
    check "Esc clears the filter" [dict get $::da::ui::procs_options -filter] ""

    # Tree mode and the sort.
    key t
    check "t turns the tree on" [dict get $::da::ui::procs_options -tree] 1
    key t
    check "t turns the tree off" [dict get $::da::ui::procs_options -tree] 0
    da::ui::intent sort name
    check "a heading sorts by its column" [dict get $::da::ui::procs_options -sort] name

    # Pause, step, and live.
    key p
    check "P pauses" [dict get $::da::ui::session paused] 1
    key bracketleft
    key bracketleft
    check "\[ steps back" [behind] 2
    key bracketright
    check "\] steps forward" [behind] 1
    click .app.tl.h.live
    check "Go live" [list [behind] [dict get $::da::ui::session paused]] {0 0}

    # The theme.
    set next [dict get {auto light light dark dark auto} [da::model::session::theme $::da::ui::session]]
    key T
    check "T selects the next theme" [da::model::session::theme $::da::ui::session] $next

    # The palette: Ctrl K, text, Return.
    key k 4
    check "Ctrl K opens the palette" [da::tk::palette::is_open] 1
    ztk::inject . text "sensors"
    update
    key Return
    check "Return runs the palette item" [list [da::tk::palette::is_open] [view]] {0 sensors}

    # Paused at the first sample, the card says so, and ] moves on (da#66).
    key 1
    for {set i 0} {$i < 20} {incr i} { key bracketleft }
    update
    check {[ to the first sample shows the card of a paused view} $::da::tk::states::shown first
    key bracketright
    update
    check {] to the second sample hides the card} $::da::tk::states::shown ""
    da::ui::intent live
    update

    # With --actions: k opens the confirm, Esc closes it, and the
    # default button sends TERM to the made-up source.
    if {[da::actions::enabled]} {
        key 2
        key Down
        set pid [lindex [split [da::ui::selected procs] :] 0]
        key k
        check "k opens the confirm" [da::tk::confirm::is_open] 1
        key 5
        check "a view key does nothing while the confirm is open" [view] procs
        key Escape
        check "Esc closes the confirm" [da::tk::confirm::is_open] 0
        key k
        click .confirm.a.b0
        check "the default button closes the confirm" [da::tk::confirm::is_open] 0
        check "the source got the signal" [lindex [da::sampler::call $::da::ui::sampler signals] end] [list $pid [expr {$::da::ui::os eq "windows" ? "KILL" : "TERM"}]]
    }

    puts "tk: [set ::da::tktest::pass] passed, $fail failed"
    exit [expr {min($fail, 100)}]
}

after 200 da::tktest::run
