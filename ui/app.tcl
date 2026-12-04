# What this shows: the start of the GUI and the event loop: a sampler thread, a ring, and a render with after idle.
# APIs: after idle, after, wm, thread::create through core/sampler.tcl, ztk::style through ui/tk/theme.tcl.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The start of the GUI (docs/dev/spec.md, sections 3.3 to 3.5).
#
# `start` reads the flags, builds the window, and starts the sampler. The
# sampler runs in its own thread when the capability `thread` is on, and
# sends each record to `on_record`. `on_record` computes the rates, puts
# the sample into the ring, and asks for a render. A render draws the
# sample of the view: the newest one when live, or one of the ring when
# paused. Each user action is an intent: `intent` changes the session or
# the options and asks for a render.
#
# The flags of the GUI are the flags of the CLI that apply, and a few for
# the tests and the screenshots:
#
#   --source S --interval MS --actions
#   --theme auto|light|dark   --size WxH   --view NAME
#   --freeze N     take N samples at the start with no thread, and stop
#   --select NAME  select the first process with this name and open it
#   --part NAME    with --select: open a part (threads, files, cgroup, gpu)
#   --behind N     pause the view N samples behind live
#   --palette TEXT open the palette with the text (an underscore is a space)
#   --lost         end the source after the samples of --freeze
#   --test FILE    source FILE after the start (tests/tk/run.tcl)

namespace eval da::ui {
    variable o
    variable session
    variable ring ""
    variable sampler ""
    variable source_label ""
    variable prev ""
    variable lost ""
    # The reason when no source reads this machine (a gap of section 11).
    variable gap ""
    # {NAME PART} of --select and --part until a sample has the process.
    variable pending_select ""
    variable pending 0
    variable os linux
    variable hint_timer ""
    # The options of the processes view.
    variable procs_options {-sort cpu -desc "" -filter "" -me "" -tree 0}
    # The keys of the processes on the screen, for the ring.
    variable visible {}

    namespace export start intent on_record redraw selected palette_items send_signal host_os
}

# Reads the GUI flags. Returns a dict, or an error with code {DA CLI ...}.
proc da::ui::Parse {argv} {
    set o [dict create source auto interval 1000 actions 0 theme auto size 1280x800 view overview \
        freeze "" select "" part "" behind 0 palette "" lost 0 test ""]
    set args $argv
    while {[llength $args]} {
        set args [lassign $args flag]
        switch -- $flag {
            --actions { dict set o actions 1 }
            --lost { dict set o lost 1 }
            --source - --interval - --theme - --size - --view - --freeze - --select - --part - --behind - --palette - --test {
                if {![llength $args]} {
                    return -code error -errorcode {DA CLI USAGE} "$flag needs a value"
                }
                set args [lassign $args v]
                dict set o [string range $flag 2 end] $v
            }
            default {
                return -code error -errorcode {DA CLI FLAG} "unknown flag $flag"
            }
        }
    }
    if {![da::sampler::interval_ok [dict get $o interval]]} {
        return -code error -errorcode {DA CLI USAGE} "bad --interval \"[dict get $o interval]\": use 250 to 60,000 ms"
    }
    return $o
}

# da::ui::host_os
#
# Returns the OS of the host: linux, macos, or windows. The GUI asks ztk
# first, because `file` of an app of `ztk bundle` sees only the files of
# the app, so the probe of core/sampler.tcl finds no file of the host
# (da#55). `tk windowingsystem` gives aqua or win32 from ztk
# 1.0.0-beta.9, and `ztk::platform` gives the backend where it exists.
# ztk 1.0.0-beta.8 gives `ztk` for each OS, so the probe stays.
proc da::ui::host_os {} {
    switch -- [tk windowingsystem] {
        aqua { return macos }
        win32 { return windows }
    }
    if {[llength [info commands ::ztk::platform]] && ![catch {ztk::platform} p]} {
        if {$p in {macos windows}} { return $p }
    }
    return [da::sampler::host_os]
}

# da::ui::start argv
proc da::ui::start {argv} {
    variable o
    variable session
    variable ring
    variable sampler
    variable source_label
    variable os
    variable procs_options
    if {[catch {Parse $argv} o]} {
        puts stderr "dark-alley: $o"
        exit 2
    }
    set root $::da::root
    foreach f {
        ui/model/history.tcl ui/model/session.tcl ui/model/procs.tcl ui/model/overview.tcl
        ui/model/cpu.tcl ui/model/memory.tcl ui/model/disks.tcl ui/model/network.tcl
        ui/model/gpu.tcl ui/model/sensors.tcl ui/model/linux.tcl ui/model/macos.tcl
        ui/model/windows.tcl ui/model/palette.tcl
        ui/tk/theme.tcl ui/tk/charts.tcl ui/tk/window.tcl ui/tk/tiles.tcl ui/tk/nav.tcl
        ui/tk/timeline.tcl ui/tk/detail.tcl ui/tk/palette.tcl ui/tk/keys.tcl
        ui/tk/confirm.tcl ui/tk/states.tcl
        ui/tk/views/overview.tcl ui/tk/views/procs.tcl ui/tk/views/cpu.tcl
        ui/tk/views/memory.tcl ui/tk/views/disks.tcl ui/tk/views/network.tcl
        ui/tk/views/gpu.tcl ui/tk/views/sensors.tcl ui/tk/views/linux.tcl
        ui/tk/views/macos.tcl ui/tk/views/windows.tcl
    } {
        uplevel #0 [list source [file join $root {*}[file split $f]]]
    }
    da::actions::enable [dict get $o actions]

    # The source.
    set host [host_os]
    set spec [dict get $o source]
    # A machine with no source opens the window with the card of the gap,
    # because a start from a launcher shows no stderr (section 9).
    variable gap
    if {[catch {da::sampler::resolve $spec $host [expr {![catch {file exists /proc/stat} yes] && $yes}]} source opts]} {
        if {[dict get $opts -errorcode] ne {DA SOURCE GAP}} {
            puts stderr "dark-alley: $source"
            exit 1
        }
        set gap $source
        set source {}
    }
    set source_label [expr {$gap ne "" ? "none" : $spec}]
    if {$gap eq "" && $spec eq "auto"} { set source_label [da::sampler::source_name [lindex $source 0]] }
    set os [expr {[dict exists [lindex $source 1] -os] ? [dict get [lindex $source 1] -os] : $host}]

    wm title . "Dark Alley"
    wm geometry . [dict get $o size]
    wm minsize . 900 600
    da::tk::theme::load [file join $root assets app.css]
    font create ChartFont -family Inter -size -10
    da::tk::theme::apply [dict get $o theme]
    da::tk::build_window
    foreach v [da::model::session::views] {
        set ns [expr {$v eq "os" ? $os : $v}]
        da::tk::views::${ns}::build $::da::tk::M.content.$v
    }
    da::tk::palette::build
    da::tk::confirm::build
    da::tk::states::build
    da::tk::keys::bind_all
    bind . <<SchemeChanged>> { if {[da::tk::theme::current] eq "auto"} { da::tk::theme::apply auto; da::ui::redraw } }

    set session [da::model::session::new $os]
    dict set session theme [dict get $o theme]
    set session [da::model::session::go_view $session [dict get $o view]]
    dict set session back {}
    set ring [da::ring::create]

    if {$gap ne ""} {
        ShowView
        update idletasks
        Render
        if {[dict get $o test] ne ""} { uplevel #0 [list source [dict get $o test]] }
        return
    }
    set freeze [dict get $o freeze]
    set threaded [expr {$freeze eq "" && [llength [info commands ::thread::create]]}]
    if {[catch {da::sampler::create [list -source $source -interval [dict get $o interval] \
        -on [expr {$freeze eq "" ? "da::ui::on_record" : ""}] -thread $threaded -root $root]} sampler]} {
        puts stderr "dark-alley: $sampler"
        exit 1
    }
    ShowView
    if {$freeze ne ""} {
        for {set i 0} {$i < $freeze} {incr i} {
            Take [da::sampler::step $sampler]
        }
        if {[dict get $o lost]} {
            Take [dict create t 0 os $os missing [dict create source "the source closed: a test of the state"]]
        }
    } else {
        da::sampler::start $sampler
    }
    if {[dict get $o select] ne ""} {
        variable pending_select [list [dict get $o select] [dict get $o part]]
        SelectPending
    }
    if {[dict get $o behind] > 0} {
        set session [da::model::session::step $session [expr {-[dict get $o behind]}] [da::ring::size $ring]]
    }
    update idletasks
    Render
    if {[dict get $o palette] ne ""} { da::tk::palette::open [string map {_ " "} [dict get $o palette]] }
    if {[dict get $o test] ne ""} { uplevel #0 [list source [dict get $o test]] }
}

# Applies --select and --part when a sample has the process. A live run
# starts with an empty ring, so each sample tries again until one has it
# (da#64).
proc da::ui::SelectPending {} {
    variable pending_select
    if {$pending_select eq ""} return
    if {[SelectByName {*}$pending_select]} { set pending_select "" }
}

# Selects the first process with a name, and opens it with a part.
# Returns 1 when a sample has the process, else 0.
proc da::ui::SelectByName {name part} {
    variable ring
    variable session
    if {[da::ring::size $ring] == 0} { return 0 }
    lassign [da::ring::at $ring 0] r rates
    foreach row [da::model::procs::rows $r $rates] {
        if {[dict get $row name] eq $name} {
            foreach v {procs overview} {
                set session [da::model::session::select $session $v [dict get $row key]]
            }
            set session [da::model::session::drill $session [dict create kind proc key [dict get $row key] label $name]]
            if {$part ne ""} {
                set session [da::model::session::drill $session [dict create kind part name $part]]
            }
            return 1
        }
    }
    return 0
}

# da::ui::on_record record
#
# Takes a record of the sampler, and asks for a render.
proc da::ui::on_record {record} {
    Take $record
    redraw
}

# Puts a record into the ring, with its rates.
proc da::ui::Take {record} {
    variable prev
    variable ring
    variable session
    variable lost
    variable visible
    if {[dict exists $record missing source]} {
        set lost [dict get $record missing source]
        return
    }
    set lost ""
    set rates [da::rates::compute $prev $record]
    set prev $record
    da::ring::push $ring $record $rates $visible
    set session [da::model::session::on_sample $session [da::ring::size $ring]]
    SelectPending
}

# da::ui::redraw
#
# Asks for one render at the next idle time.
proc da::ui::redraw {} {
    variable pending
    if {$pending} return
    set pending 1
    after idle da::ui::Render
}

# Shows the content frame of the view of the session.
proc da::ui::ShowView {} {
    variable session
    set view [da::model::session::view $session]
    foreach v [da::model::session::views] {
        pack forget $::da::tk::M.content.$v
    }
    pack $::da::tk::M.content.$view -fill both -expand 1
}

# da::ui::selected view
proc da::ui::selected {view} {
    variable session
    return [da::model::session::selected $session $view]
}

# The context of a render: the sample of the view and its parts.
proc da::ui::Context {} {
    variable ring
    variable session
    variable os
    variable procs_options
    set behind [dict get $session behind]
    lassign [da::ring::at $ring $behind] record rates
    set series [da::model::series $ring $behind 60]
    set rows [da::model::procs::rows $record $rates]
    set po $procs_options
    dict set po -me [da::model::get $record host user]
    return [dict create record $record rates $rates series $series ring $ring behind $behind \
        session $session os $os actions [da::actions::enabled] proc_rows $rows procs_options $po]
}

proc da::ui::Render {} {
    variable pending
    variable ring
    variable session
    variable source_label
    variable lost
    variable o
    variable visible
    set pending 0
    variable gap
    set state [expr {$gap ne "" ? "none" : $lost ne "" ? "lost" : ([dict get $session paused] ? "paused" : "live")}]
    da::tk::render_toolbar [dict create title "Dark Alley" sub "source $source_label" status $state] \
        $state [dict get $session theme]
    if {[da::ring::size $ring] == 0} {
        # The nav has the names of the views before the first sample, and
        # with no source (da#60).
        da::tk::nav::render .app.body.nav $session {} [list "source $source_label" ""]
        if {$gap ne ""} {
            da::tk::timeline::render .app.tl {} {} 0 none "" "" [dict get $o interval]
            da::tk::states::show nosource $gap
        } else {
            da::tk::states::show [expr {$lost ne "" ? "lost" : "waiting"}] $lost
        }
        return
    }
    set ctx [Context]
    set r [dict get $ctx record]
    set rates [dict get $ctx rates]
    da::tk::render_toolbar [da::model::overview::toolbar $r $source_label $state] $state [dict get $session theme]
    da::tk::tiles::render .app.sum [da::model::overview::tiles $r $rates [dict get $ctx series]]

    set counts [dict create procs [llength [dict get $ctx proc_rows]] \
        cpu [llength [da::model::get $r cpu cores]] disks [dict size [da::model::get $r disks]] \
        network [dict size [da::model::get $r net]] gpu [dict size [da::model::get $r gpus]] \
        sensors [dict size [da::model::get $r sensors]]]
    set interval [dict get $o interval]
    set foot [list "source $source_label  ·  [expr {$interval < 1000 ? "$interval ms" : "[expr {$interval / 1000.0}] s"}]" \
        "ring [da::ring::size $ring] of 600  ·  [da::units::bytes [da::ring::bytes $ring]]"]
    da::tk::nav::render .app.body.nav $session $counts $foot
    da::tk::render_crumbs [da::model::session::crumbs $session] \
        [da::model::session::can_back $session] [da::model::session::can_forward $session]

    set view [da::model::session::view $session]
    set ns [expr {$view eq "os" ? [dict get $ctx os] : $view}]
    if {[catch {da::tk::views::${ns}::render $::da::tk::M.content.$view $ctx} err opts]} {
        puts stderr "dark-alley: the render of the view $view failed: $err"
        puts stderr [dict get $opts -errorinfo]
    }
    da::tk::detail::render $ctx

    # The keys of the processes on the screen keep 600 samples of history.
    set visible {}
    if {$view eq "procs"} { set visible $::da::tk::views::procs::keys }
    if {$view eq "overview"} {
        foreach row [da::model::overview::top $r $rates 10] { lappend visible [dict get $row key] }
    }
    set sel [da::model::session::selected $session procs]
    if {$sel ne ""} { lappend visible $sel }

    set n [expr {min(150, [da::ring::size $ring])}]
    set tl [da::model::series $ring 0 $n]
    set newest [lindex [da::ring::at $ring 0] 0]
    da::tk::timeline::render .app.tl [dict get $tl cpu] [dict get $tl mem] [dict get $ctx behind] $state \
        [da::units::clock_hms [dict get $r t]] [da::units::clock_hms [dict get $newest t]] $interval
    if {$lost ne ""} {
        da::tk::states::show lost $lost
    } elseif {[dict get $rates dt_ms] eq ""} {
        # A paused view gets no new sample, so it gives the keys to move
        # on in place of the promise of the next sample (da#66).
        da::tk::states::show [expr {[dict get $session paused] ? "first" : "waiting"}]
    } else {
        da::tk::states::show ""
    }
}

# Shows a hint next to the filter for 4 s.
proc da::ui::Hint {text} {
    variable hint_timer
    $::da::tk::M.crumbs.hint configure -text $text
    if {$hint_timer ne ""} { after cancel $hint_timer }
    set hint_timer [after 4000 [list $::da::tk::M.crumbs.hint configure -text ""]]
}

# da::ui::palette_items
proc da::ui::palette_items {} {
    variable ring
    variable session
    if {[da::ring::size $ring] == 0} {
        return [da::model::palette::commands $session [da::actions::enabled]]
    }
    lassign [da::ring::at $ring [dict get $session behind]] r rates
    return [da::model::palette::items $r $rates $session [da::actions::enabled]]
}

# da::ui::send_signal pid sig
#
# Sends a signal through the source. The fake source writes it into its
# log. A real source needs the capability signal (G6), so the call gives
# the error of core/actions.tcl.
proc da::ui::send_signal {pid sig} {
    variable sampler
    variable source_label
    set sender {}
    if {[string match fake* $source_label]} {
        set sender [list da::sampler::call $sampler signal]
    }
    da::actions::request $pid $sig $sender
    Hint "Sent $sig to $pid."
    return
}

# The row of the selected process of the view, or "".
proc da::ui::SelectedRow {} {
    variable session
    variable ring
    set route [da::model::session::route $session]
    set key [expr {[llength $route] > 1 ? [dict get [lindex $route 1] key] : [da::model::session::selected $session procs]}]
    if {$key eq "" || [da::ring::size $ring] == 0} { return "" }
    lassign [da::ring::at $ring [dict get $session behind]] r rates
    foreach row [da::model::procs::rows $r $rates] {
        if {[dict get $row key] eq $key} { return $row }
    }
    return ""
}

# da::ui::intent name ?arg ...?
#
# Runs one action of the user.
proc da::ui::intent {name args} {
    variable session
    variable ring
    variable procs_options
    variable sampler
    variable o
    set before [da::model::session::view $session]
    switch -- $name {
        view {
            set v [lindex $args 0]
            if {$v eq ""} return
            set session [da::model::session::go_view $session $v]
        }
        select {
            lassign $args view key
            set session [da::model::session::select $session $view $key]
        }
        drill {
            lassign $args key label
            set session [da::model::session::select $session procs $key]
            set session [da::model::session::drill $session [dict create kind proc key $key label $label]]
        }
        open {
            set row [SelectedRow]
            if {$row ne ""} {
                set session [da::model::session::drill $session \
                    [dict create kind proc key [dict get $row key] label [dict get $row name]]]
            }
        }
        part {
            if {[llength [da::model::session::route $session]] >= 2} {
                set session [da::model::session::drill $session [dict create kind part name [lindex $args 0]]]
            }
        }
        up { set session [da::model::session::up $session] }
        back { set session [da::model::session::back $session] }
        forward { set session [da::model::session::forward $session] }
        crumb {
            set i [lindex $args 0]
            set route [da::model::session::route $session]
            if {$i < [llength $route] - 1} {
                while {[llength [da::model::session::route $session]] > $i + 1} {
                    set session [da::model::session::up $session]
                }
            }
        }
        pause { set session [da::model::session::toggle_pause $session] }
        live { set session [da::model::session::resume $session] }
        step {
            set session [da::model::session::step $session [lindex $args 0] [da::ring::size $ring]]
        }
        behind {
            set n [lindex $args 0]
            set session [da::model::session::resume $session]
            if {$n > 0} {
                set session [da::model::session::step $session [expr {-$n}] [da::ring::size $ring]]
            }
        }
        theme {
            set session [da::model::session::cycle_theme $session]
            da::tk::theme::apply [da::model::session::theme $session]
        }
        filter {
            dict set procs_options -filter [lindex $args 0]
            set ::da::tk::views::procs::first 0
            if {$before ni {procs}} {
                set session [da::model::session::go_view $session procs]
            }
        }
        clear_filter {
            dict set procs_options -filter ""
            $::da::tk::M.crumbs.filter delete 0 end
        }
        sort {
            set key [lindex $args 0]
            if {[dict get $procs_options -sort] eq $key} {
                set desc [dict get $procs_options -desc]
                if {$desc eq ""} { set desc [dict get [da::model::procs::sorts] $key] }
                dict set procs_options -desc [expr {!$desc}]
            } else {
                dict set procs_options -sort $key
                dict set procs_options -desc ""
            }
        }
        tree {
            dict set procs_options -tree [expr {![dict get $procs_options -tree]}]
            if {$before ne "procs"} {
                set session [da::model::session::go_view $session procs]
            }
        }
        move {
            if {$before eq "procs"} {
                da::tk::views::procs::move [lindex $args 0]
                return
            }
        }
        kill {
            set row [SelectedRow]
            if {$row eq ""} {
                Hint "Select a process first."
                return
            }
            set req [da::model::procs::kill_request $row [lindex $args 0] [da::actions::enabled] [dict get $session os]]
            if {[dict get $req kind] eq "hint"} {
                Hint [dict get $req text]
            } else {
                da::tk::confirm::show $req
            }
            return
        }
        interval {
            set ms [lindex $args 0]
            if {$sampler ne ""} { da::sampler::configure $sampler [list -interval $ms] }
            dict set o interval $ms
        }
        action {
            set a [lindex $args 0]
            switch -- [lindex $a 0] {
                view { return [intent view [lindex $a 1]] }
                proc {
                    set session [da::model::session::go_view $session procs]
                    return [intent drill [lindex $a 1] [lindex $a 2]]
                }
                cgroup - unit - service { return [intent view os] }
                command {
                    switch -- [lindex $a 1] {
                        pause { return [intent pause] }
                        step { return [intent step [lindex $a 2]] }
                        theme { return [intent theme] }
                        interval { return [intent interval [lindex $a 2]] }
                        tree { return [intent tree] }
                        kill { return [intent kill [lindex $a 2]] }
                    }
                }
            }
        }
        default {
            error "da::ui: unknown intent \"$name\""
        }
    }
    if {[da::model::session::view $session] ne $before} {
        ShowView
    }
    redraw
}
