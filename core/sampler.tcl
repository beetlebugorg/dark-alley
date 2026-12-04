# What this shows: a sampler thread with a memory limit that sends records with thread::send -async.
# APIs: thread::create -memory, thread::send -async, thread::release, after, clock milliseconds.
# Platforms: each. The web build and the CLI run the sampler with no thread.
# SPDX-License-Identifier: MIT

# The sampler (docs/dev/spec.md, sections 3.3 and 12, item 14).
#
# The sampler runs a source each interval and gives each record to a
# callback. In the GUI it runs in its own thread with a memory limit of
# 256 MiB, because a sample of 2,000 processes lasts about 40 ms, more
# than two frames. A thread that samples 2,000 processes needs more than
# 32 MiB in ztcl 1.0.0-beta.8. The thread sends each record to the UI thread
# with `thread::send -async`. The CLI and the tests run it with no thread.
#
# This is the one file of core/ that reads the clock: the time of a record
# of `procfs` and `sysinfo` is the clock of the sampler, in ms since its
# start. The sources `fake` and `replay` give their own time.
#
# A source error does not stop the sampler. The callback gets a record
# with the time, the OS, and `missing {source REASON}`, and the UI shows
# the state "source lost". After the end of a trace, the sampler stops.
#
#   set s [da::sampler::create {-source fake:linux -interval 1000 -on on_record}]
#   da::sampler::start $s

namespace eval da::sampler {
    variable next 0
    variable S

    # The files of the core that a source needs, from the root of the app.
    variable files {
        core/record.tcl core/units.tcl core/rates.tcl core/trace.tcl
        core/procfs/stat.tcl core/procfs/meminfo.tcl core/procfs/diskstats.tcl
        core/procfs/netdev.tcl core/procfs/psi.tcl core/procfs/hwmon.tcl
        core/procfs/drm.tcl core/procfs/cgroup.tcl core/procfs/fdinfo.tcl
        core/source/fake.tcl core/source/replay.tcl core/source/procfs.tcl
        core/source/sysinfo.tcl core/sampler.tcl
    }

    namespace export resolve create start stop destroy step call configure \
        interval_ok files source_name host_os
}

# da::sampler::host_os
#
# Returns the OS of the host: linux, macos, or windows. ztcl gives the
# fixed value `ztcl` in tcl_platform(os), so a script reads no fact of
# the host there. With the capability file, a file of each OS names it.
proc da::sampler::host_os {} {
    foreach {probe os} {/System/Library/CoreServices/SystemVersion.plist macos C:/Windows/System32 windows} {
        if {![catch {file exists $probe} yes] && $yes} { return $os }
    }
    return linux
}

# da::sampler::interval_ok ms
#
# True for an interval from 250 ms to 60 s.
proc da::sampler::interval_ok {ms} {
    expr {[string is entier -strict $ms] && $ms >= 250 && $ms <= 60000}
}

# 1 when ztcl::sysinfo exists and its backend reads this OS, else 0. A
# ztcl with no backend for the OS gives a sample with `os` and a reason
# for each other part, so the probe asks for the CPU and checks that the
# sample has it. On Linux with no backend, auto then picks procfs.
proc da::sampler::sysinfo_reads {} {
    if {![llength [info commands ::ztcl::sysinfo::sample]]} { return 0 }
    if {[catch {::ztcl::sysinfo::sample -parts cpu} s]} { return 0 }
    return [dict exists $s cpu]
}

# da::sampler::resolve spec ?os? ?have_proc?
#
# Returns {NAMESPACE OPTIONS} of a source spec: auto, procfs, sysinfo,
# fake, fake:OS, or replay:FILE. OS is the OS of the host (linux, macos,
# or windows), for `fake` and `auto`. HAVE_PROC is true when the host has
# /proc/stat. An `auto` with no source gives an error that names the gap.
proc da::sampler::resolve {spec {os linux} {have_proc 0}} {
    switch -glob -- $spec {
        auto {
            if {[sysinfo_reads]} {
                return [list da::source::sysinfo {}]
            }
            if {$os eq "linux" && $have_proc} {
                return [list da::source::procfs {}]
            }
            set gap [dict get {
                linux "ztcl#1413 (G1)"
                macos "ztcl#1413 (G1) and ztcl#1414 (G2)"
                windows "ztcl#1413 (G1) and ztcl#1415 (G3)"
            } $os]
            return -code error -errorcode {DA SOURCE GAP} \
                "no source reads this $os machine: it needs $gap. Use --source fake or --source replay:FILE."
        }
        procfs { return [list da::source::procfs {}] }
        sysinfo { return [list da::source::sysinfo {}] }
        fake { return [list da::source::fake [list -os $os]] }
        fake:* {
            set fos [string range $spec 5 end]
            if {$fos ni {linux macos windows}} {
                return -code error -errorcode {DA SOURCE SPEC} "bad source \"$spec\": use fake:linux, fake:macos, or fake:windows"
            }
            return [list da::source::fake [list -os $fos]]
        }
        replay:* {
            set path [string range $spec 7 end]
            if {$path eq ""} {
                return -code error -errorcode {DA SOURCE SPEC} "replay:FILE needs a file"
            }
            return [list da::source::replay [list -file $path]]
        }
    }
    return -code error -errorcode {DA SOURCE SPEC} \
        "unknown source \"$spec\": use auto, procfs, sysinfo, fake, fake:OS, or replay:FILE"
}

# da::sampler::source_name namespace
#
# Returns the short name of a source namespace: fake, replay, procfs, or sysinfo.
proc da::sampler::source_name {ns} {
    return [namespace tail $ns]
}

# da::sampler::create options
#
# Returns a sampler. The options are -source {NAMESPACE OPTIONS} (from
# `resolve`), -interval MS, -on COMMAND (it gets each record as one more
# word), -thread 0|1, -root DIR (the folder of the app, for the files of
# the thread), and -memory BYTES (the limit of the thread, 256 MiB). The
# source opens at once, so a bad file or a missing command is an error
# here.
proc da::sampler::create {options} {
    variable next
    variable S
    set o [dict merge {-source {} -interval 1000 -on {} -thread 0 -root . -memory 268435456} $options]
    dict for {k v} $o {
        if {$k ni {-source -interval -on -thread -root -memory}} {
            error "da::sampler: unknown option \"$k\""
        }
    }
    if {![interval_ok [dict get $o -interval]]} {
        return -code error -errorcode {DA SAMPLER INTERVAL} \
            "bad interval \"[dict get $o -interval]\": use 250 to 60,000 ms"
    }
    lassign [dict get $o -source] ns sopts
    set h sampler[incr next]
    set s [dict create ns $ns options $o thread "" running 0]
    if {[dict get $o -thread]} {
        set root [dict get $o -root]
        set tid [thread::create -preserved -memory [dict get $o -memory] {thread::wait}]
        dict set s thread $tid
        # The thread gets the text of the files: a thread of ztk reads no
        # file of the app archive //zipfs:/app.
        foreach f [files_of $root] {
            set ch [open $f r]
            chan configure $ch -encoding utf-8
            set text [read $ch]
            close $ch
            thread::send $tid [list namespace eval :: $text]
        }
        set me [thread::id]
        thread::send $tid [list da::sampler::Engine::init $ns $sopts [dict get $o -interval] \
            [list thread $me [dict get $o -on]]]
    } else {
        Engine::init $ns $sopts [dict get $o -interval] [list local "" [dict get $o -on]]
    }
    set S($h) $s
    return $h
}

# The files of the thread that exist below the root.
proc da::sampler::files_of {root} {
    variable files
    set out {}
    foreach f $files {
        set p [file join $root $f]
        if {[file exists $p]} { lappend out $p }
    }
    return $out
}

# da::sampler::start sampler
#
# Takes the first sample now and then one each interval.
proc da::sampler::start {h} {
    variable S
    Run $h da::sampler::Engine::start
    dict set S($h) running 1
    return
}

# da::sampler::stop sampler
#
# Stops the samples. A start goes on.
proc da::sampler::stop {h} {
    variable S
    Run $h da::sampler::Engine::stop
    dict set S($h) running 0
    return
}

# da::sampler::destroy sampler
#
# Stops the samples, closes the source, and ends the thread.
proc da::sampler::destroy {h} {
    variable S
    if {![info exists S($h)]} return
    catch {Run $h da::sampler::Engine::close}
    set tid [dict get $S($h) thread]
    if {$tid ne ""} {
        catch {thread::release $tid}
    }
    unset S($h)
    return
}

# da::sampler::step sampler
#
# Takes one sample now and returns the record. The callback gets it too.
proc da::sampler::step {h} {
    return [Run $h da::sampler::Engine::tick 0]
}

# da::sampler::call sampler proc ?arg ...?
#
# Runs a proc of the source, such as `fields` or `signal`, with the
# handle of the source first, and returns its result. A source with no
# such proc gives an error with the code {DA SOURCE NOPROC}.
proc da::sampler::call {h name args} {
    return [Run $h da::sampler::Engine::call $name {*}$args]
}

# da::sampler::configure sampler options
#
# Changes -interval, or the options of the source such as -detail and
# -gpu of `procfs`.
proc da::sampler::configure {h options} {
    if {[dict exists $options -interval] && ![interval_ok [dict get $options -interval]]} {
        return -code error -errorcode {DA SAMPLER INTERVAL} \
            "bad interval \"[dict get $options -interval]\": use 250 to 60,000 ms"
    }
    return [Run $h da::sampler::Engine::configure $options]
}

# Runs an engine command here or in the thread.
proc da::sampler::Run {h args} {
    variable S
    set tid [dict get $S($h) thread]
    if {$tid eq ""} {
        return [{*}$args]
    }
    return [thread::send $tid $args]
}

# ---- the engine: it runs in the thread, or here with no thread ----

namespace eval da::sampler::Engine {
    variable ns ""
    variable h ""
    variable os ""
    variable interval 1000
    variable target {}
    variable start_ms ""
    variable timer ""
    variable ended 0
}

proc da::sampler::Engine::init {source_ns sopts ms tgt} {
    variable ns
    variable h
    variable interval
    variable target
    variable os
    set ns $source_ns
    set h [${ns}::open $sopts]
    set interval $ms
    set target $tgt
    set os [expr {[dict exists $sopts -os] ? [dict get $sopts -os] : "linux"}]
    return $h
}

proc da::sampler::Engine::start {} {
    variable start_ms
    if {$start_ms eq ""} { set start_ms [clock milliseconds] }
    tick 1
    return
}

proc da::sampler::Engine::stop {} {
    variable timer
    if {$timer ne ""} {
        after cancel $timer
        set timer ""
    }
    return
}

proc da::sampler::Engine::close {} {
    variable ns
    variable h
    stop
    if {$h ne ""} {
        catch {${ns}::close $h}
        set h ""
    }
    return
}

# Takes one sample, gives it to the callback, and with LOOP sets the timer
# of the next one.
proc da::sampler::Engine::tick {loop} {
    variable ns
    variable h
    variable os
    variable interval
    variable target
    variable start_ms
    variable timer
    variable ended
    if {$start_ms eq ""} { set start_ms [clock milliseconds] }
    set now [expr {[clock milliseconds] - $start_ms}]
    if {[catch {${ns}::sample $h} record options]} {
        set code [dict get $options -errorcode]
        set record [dict create t $now os $os missing [dict create source $record]]
        if {[lrange $code 0 2] eq {DA SOURCE END}} {
            set ended 1
            set loop 0
        }
    } else {
        if {![dict exists $record t]} {
            dict set record t $now
        }
        if {[dict exists $record os]} { set os [dict get $record os] }
    }
    Deliver $record
    if {$loop} {
        set timer [after $interval [list da::sampler::Engine::tick 1]]
    }
    return $record
}

proc da::sampler::Engine::Deliver {record} {
    variable target
    lassign $target kind tid cmd
    if {$cmd eq ""} return
    if {$kind eq "thread"} {
        thread::send -async $tid [list {*}$cmd $record]
    } else {
        after 0 [list {*}$cmd $record]
    }
}

proc da::sampler::Engine::call {name args} {
    variable ns
    variable h
    if {![llength [info commands ${ns}::$name]]} {
        return -code error -errorcode {DA SOURCE NOPROC} \
            "the source [namespace tail $ns] has no $name"
    }
    return [${ns}::$name $h {*}$args]
}

proc da::sampler::Engine::configure {options} {
    variable ns
    variable h
    variable interval
    if {[dict exists $options -interval]} {
        set interval [dict get $options -interval]
    }
    set rest [dict remove $options -interval]
    if {[dict size $rest] && [llength [info commands ${ns}::configure]]} {
        ${ns}::configure $h $rest
    }
    return
}
