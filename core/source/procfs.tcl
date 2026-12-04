# What this shows: a source of records from /proc and /sys, with channels
#   that stay open between samples.
# APIs: open, seek, gets, read, close, fconfigure (channels); glob, file exists,
#   file readlink (file). Tcl core: dict, array, lsort. No Tk, no clock.
# Platforms: Linux. ztcl needs the capabilities file and channels.
# SPDX-License-Identifier: MIT

# The procfs source (docs/dev/spec.md, sections 2.2, 3.1, 3.3, 5, and 12,
# items 9 to 12).
#
# The source reads the files of /proc and /sys, and the parsers of
# core/procfs/ turn the text into the fields of the record. It is the only
# file of core/ that opens a file (section 3.8, rule 2). The sampler sets
# the time `t` of each record, so a record of this source has no `t`.
#
# The cost of a sample is the read of /proc/PID/stat of each process. The
# source keeps one channel open for each process and reads it again with
# `seek 0` and `gets`, which costs half of an open, a read, and a close
# (section 5). The channel of a process that is gone closes at the next
# sample. The files of the system, such as /proc/stat and the hwmon
# inputs, also stay open.
#
# The user and the cgroup of a process come from /proc/PID/status and
# /proc/PID/cgroup once, at the first sample that has the process. The
# processes of -detail, the rows on the screen, get status, cgroup, and
# cmdline at each sample. The command line of another process is the one
# of its last read as a detail row, or empty.
#
# The scan of DRM fdinfo (-gpu 1) reads each open file of each process, so
# it runs at most once in 2 s of sample time: the source has no clock, so
# it counts samples of -interval ms. A record between two scans repeats
# the counters of the last scan.
#
# A process that ends during a read goes out of the record with no error.
# A part of /sys that is not there gives a reason in `missing`.
#
#   set h [da::source::procfs::open {-detail {1 2}}]
#   set record [da::source::procfs::sample $h]
#   da::source::procfs::configure $h {-detail {1 2 3}}
#   da::source::procfs::close $h

# A file that a test sources alone loads its parsers. The app and the
# sampler thread load the parsers first, with no file name.
if {[info script] ne "" && ![namespace exists ::da::procfs::stat]} {
    set _dir [file dirname [info script]]
    foreach _f {stat meminfo diskstats netdev psi hwmon drm cgroup fdinfo} {
        source [file join $_dir .. procfs $_f.tcl]
    }
    unset _dir _f
}

namespace eval da::source::procfs {
    variable next 0
    variable S

    # The defaults of `open`.
    variable defaults {-root / -gpu 0 -interval 1000 -detail {}}

    # The reasons of the fields that this source never gives.
    variable always {
        fs "disk space needs statvfs: ztcl#1413 (G1)"
        gpus.nvidia "NVML needs ztcl#1416 (G4)"
    }

    # The fdinfo scan runs at most once in this many ms of sample time.
    variable gpu_every_ms 2000

    namespace export open configure fields sample close
}

# ---- open, configure, fields, close ----

# da::source::procfs::open ?options?
#
# Returns a handle. The options are -root DIR (the folder that has proc,
# sys, and etc; "/" by default), -gpu 0|1 (the fdinfo scan), -interval MS
# (the time between two samples, for the pace of the scan), and -detail
# {PID ...} (the processes whose status and cmdline the source reads at
# each sample). Without a /proc/stat under the root, `open` is an error.
proc da::source::procfs::open {{options {}}} {
    variable next
    variable defaults
    variable always
    variable S
    set o [dict merge $defaults $options]
    dict for {k v} $o {
        if {$k ni {-root -gpu -interval -detail}} {
            error "da::source::procfs: unknown option \"$k\""
        }
    }
    set P [string trimright [dict get $o -root] /]
    if {[catch {file exists $P/proc/stat} ok] || !$ok} {
        error "dark-alley: the procfs source needs /proc/stat under \"[dict get $o -root]\""
    }
    set h procfs[incr next]
    foreach a {ch meta keep detail} {
        variable ${a}_$h
        array set ${a}_$h {}
    }
    set m [dict create P $P gpu 0 interval 1000 samples 0 scan_at "" gpu_procs {} \
        cap "" missing $always]
    set S($h) $m
    Configure $h $o
    set m $S($h)

    set users {}
    catch { set users [da::procfs::stat::passwd [ReadOnce $P/etc/passwd]] }
    dict set m users $users
    dict set m host [Host $P $users]
    Discover m
    set S($h) $m
    return $h
}

# da::source::procfs::configure handle options
#
# Changes -detail, -gpu, or -interval of an open source. The sampler calls
# it when the rows on the screen change.
proc da::source::procfs::configure {h options} {
    dict for {k v} $options {
        if {$k ni {-gpu -interval -detail}} {
            error "da::source::procfs: unknown option of configure \"$k\": -gpu, -interval, or -detail"
        }
    }
    Configure $h $options
}

proc da::source::procfs::Configure {h o} {
    variable S
    variable detail_$h
    if {[dict exists $o -gpu]} {
        dict set S($h) gpu [expr {[dict get $o -gpu] ? 1 : 0}]
    }
    if {[dict exists $o -interval]} {
        set ms [dict get $o -interval]
        if {![string is entier -strict $ms] || $ms <= 0} {
            error "da::source::procfs: -interval is a count of ms above 0"
        }
        dict set S($h) interval $ms
    }
    if {[dict exists $o -detail]} {
        array unset detail_$h
        foreach pid [dict get $o -detail] { set detail_${h}($pid) 1 }
    }
    return
}

# da::source::procfs::fields handle
#
# Returns {present {FIELD ...} missing {FIELD REASON ...}}.
proc da::source::procfs::fields {h} {
    variable S
    set missing [dict get $S($h) missing]
    set present {}
    foreach f [dict keys [da::record::fields]] {
        if {$f ne "missing" && ![dict exists $missing $f]} { lappend present $f }
    }
    return [dict create present $present missing $missing]
}

# da::source::procfs::close handle
#
# Closes each channel of the source.
proc da::source::procfs::close {h} {
    variable S
    foreach a {ch keep} {
        variable ${a}_$h
        foreach {key c} [array get ${a}_$h] {
            catch {::close $c}
        }
    }
    foreach a {ch meta keep detail} {
        unset -nocomplain [namespace current]::${a}_$h
    }
    unset -nocomplain S($h)
    return
}

# ---- reads ----

# Opens a file of /proc or /sys for reads.
proc da::source::procfs::Open {path} {
    set c [::open $path r]
    fconfigure $c -translation lf -profile replace
    return $c
}

# The text of a file, with an open, a read, and a close.
proc da::source::procfs::ReadOnce {path} {
    set c [Open $path]
    try {
        return [read $c]
    } finally {
        ::close $c
    }
}

# The text of a file of the system, with a channel that stays open. A
# file that gives an error closes, and the error goes to the caller.
proc da::source::procfs::Keep {h path} {
    variable keep_$h
    upvar 0 keep_$h keep
    if {![info exists keep($path)]} {
        set keep($path) [Open $path]
    }
    set c $keep($path)
    if {[catch {seek $c 0; read $c} text opts]} {
        catch {::close $c}
        unset keep($path)
        return -options $opts $text
    }
    return $text
}

# The text of a file, or the empty string when it cannot be read.
proc da::source::procfs::Try {path} {
    if {[catch {ReadOnce $path} text]} { return "" }
    return [string trim $text]
}

# The folders of a glob pattern, sorted by the number in each name.
proc da::source::procfs::Dirs {pattern} {
    return [lsort -dictionary [glob -nocomplain -- $pattern]]
}

# ---- the static parts ----

# The host: the name, the kernel, the count of cores, the model, and the
# user of the app, from the Uid of /proc/self/status.
proc da::source::procfs::Host {P users} {
    set cores [llength [dict get [da::procfs::stat::cpu [ReadOnce $P/proc/stat]] cores]]
    set model ""
    catch { set model [da::procfs::stat::model [ReadOnce $P/proc/cpuinfo]] }
    set user ""
    catch {
        set uid [dict get [da::procfs::stat::status [ReadOnce $P/proc/self/status]] uid]
        set user [expr {[dict exists $users $uid] ? [dict get $users $uid] : $uid}]
    }
    return [dict create name [Try $P/proc/sys/kernel/hostname] \
        kernel [Try $P/proc/sys/kernel/osrelease] cores $cores model $model user $user]
}

# Finds the files of /sys once: the CPU kinds and frequencies, the
# sensors, the battery, RAPL, the cards, PSI, and the cgroup tree. Each
# part that is not there gives a reason in `missing`.
proc da::source::procfs::Discover {mvar} {
    upvar 1 $mvar m
    set P [dict get $m P]

    # Hybrid cores: the P cores and the E cores of Intel.
    set kinds [dict create]
    foreach {k dir} {p cpu_core e cpu_atom} {
        set t [Try $P/sys/devices/$dir/cpus]
        if {$t ne ""} { dict set kinds $k [da::procfs::stat::cpulist $t] }
    }
    dict set m kinds $kinds

    set freq {}
    for {set i 0} {$i < [dict get $m host cores]} {incr i} {
        set f $P/sys/devices/system/cpu/cpu$i/cpufreq/scaling_cur_freq
        if {![file exists $f]} { set freq {}; break }
        lappend freq $f
    }
    dict set m freq $freq
    if {![llength $freq]} {
        dict set m missing cpu.freq "no cpufreq in /sys/devices/system/cpu"
    }

    # The sensors: hwmon chips and thermal zones.
    set chips {}
    set names {}
    foreach dir [Dirs $P/sys/class/hwmon/hwmon*] {
        set chip [Try $dir/name]
        if {$chip eq ""} { set chip [file tail $dir] }
        if {$chip in $names} { set chip $chip-[file tail $dir] }
        lappend names $chip
        set labels [dict create]
        set inputs {}
        foreach f [lsort -dictionary [glob -nocomplain -directory $dir -tails *]] {
            if {[regexp {^(temp|fan|power)[0-9]+_label$} $f]} {
                dict set labels $f [Try $dir/$f]
            } elseif {[regexp {^(temp[0-9]+_input|fan[0-9]+_input|power[0-9]+_(average|input))$} $f]} {
                lappend inputs $f
            }
        }
        if {[llength $inputs]} { lappend chips [list $chip $dir $labels $inputs] }
    }
    dict set m chips $chips
    set zones {}
    foreach dir [Dirs $P/sys/class/thermal/thermal_zone*] {
        if {[file exists $dir/temp]} {
            lappend zones [list [file tail $dir] $dir [Try $dir/type]]
        }
    }
    dict set m zones $zones
    if {![llength $chips] && ![llength $zones]} {
        dict set m missing sensors "no hwmon chip or thermal zone in /sys/class"
    }

    # The battery: the first supply of the type Battery that powers the
    # system. A supply of the scope Device is the battery of a mouse or a
    # pad, so the source skips it.
    dict set m battery ""
    foreach dir [Dirs $P/sys/class/power_supply/*] {
        if {[Try $dir/type] eq "Battery" && [Try $dir/scope] ne "Device"} {
            dict set m battery $dir
            break
        }
    }
    if {[dict get $m battery] eq ""} {
        dict set m missing power.battery "no battery in /sys/class/power_supply"
    }

    # RAPL: each zone with energy_uj. A zone with the same name as one
    # before, such as the core of a second package, gets the zone folder.
    set rapl {}
    set names {}
    set denied 0
    foreach dir [Dirs $P/sys/class/powercap/intel-rapl:*] {
        if {![file exists $dir/energy_uj]} continue
        if {[catch {ReadOnce $dir/energy_uj} err opts]} {
            if {[lindex [dict get $opts -errorcode] 1] eq "EACCES"} { set denied 1 }
            continue
        }
        set name [Try $dir/name]
        if {$name eq "" || $name in $names} { set name [file tail $dir] }
        lappend names $name
        lappend rapl [list $name $dir [Try $dir/max_energy_range_uj]]
    }
    dict set m rapl $rapl
    if {$denied} {
        dict set m missing power.energy "energy_uj needs read access: a udev rule (docs/platforms/linux.md)"
    } elseif {![llength $rapl]} {
        dict set m missing power.energy "no RAPL counter in /sys/class/powercap"
    }
    if {[dict get $m battery] eq "" && ![llength $rapl]} {
        dict set m missing power "no battery and no RAPL counter in /sys/class"
    }

    # The cards of /sys/class/drm. An NVIDIA card is in the list with its
    # name and the reason, because its numbers need NVML.
    set cards {}
    foreach dir [Dirs $P/sys/class/drm/card*] {
        if {![regexp {^card[0-9]+$} [file tail $dir]]} continue
        set dev $dir/device
        set static [dict create]
        foreach f {vendor device uevent product_name mem_info_vram_total} {
            set t [Try $dev/$f]
            if {$t ne ""} { dict set static $f $t }
        }
        set hw [lindex [Dirs $dev/hwmon/hwmon*] 0]
        lappend cards [list [file tail $dir] $dev $static $hw]
    }
    dict set m cards $cards
    if {![llength $cards]} {
        dict set m missing gpus "no card in /sys/class/drm"
    }

    # PSI and the cgroup v2 tree.
    dict set m psi [file exists $P/proc/pressure/cpu]
    if {![dict get $m psi]} {
        dict set m missing os_extra.psi "no /proc/pressure: the kernel has no PSI"
    }
    dict set m cgroot ""
    foreach dir [list $P/sys/fs/cgroup $P/sys/fs/cgroup/unified] {
        if {[file exists $dir/cgroup.controllers]} { dict set m cgroot $dir; break }
    }
    if {[dict get $m cgroot] eq ""} {
        dict set m missing os_extra.cgroups "no cgroup v2 tree in /sys/fs/cgroup"
        dict set m missing os_extra.units "the units come from the cgroup v2 tree, and it is not there"
    } else {
        dict set m missing units.state "the state of a unit needs D-Bus: ztcl#1417 (G5)"
    }
}

# ---- a sample ----

# da::source::procfs::sample handle
#
# Returns the next record, with no `t`.
proc da::source::procfs::sample {h} {
    variable S
    set m $S($h)
    dict incr m samples
    set P [dict get $m P]
    set missing [dict get $m missing]
    set r [dict create os linux host [dict get $m host]]

    set procs {}
    foreach {field script} {
        uptime {da::procfs::stat::uptime [Keep $h $P/proc/uptime]}
        cpu {Cpu $h m}
        mem {da::procfs::meminfo::parse [Keep $h $P/proc/meminfo]}
        procs {set procs [Procs $h m]}
        disks {da::procfs::diskstats::parse [Keep $h $P/proc/diskstats]}
        net {da::procfs::netdev::parse [Keep $h $P/proc/net/dev]}
        gpus {Gpus $h m $procs}
        sensors {Sensors $h m}
        power {Power $h m}
        os_extra {OsExtra $h m $procs}
    } {
        if {[dict exists $missing $field]} continue
        if {[catch $script v]} {
            dict set missing $field "read error: [lindex [split $v \n] 0]"
        } elseif {$v ne ""} {
            dict set r $field $v
        }
    }
    dict set r missing $missing
    set S($h) $m
    return $r
}

# The CPU: the counters, the kinds, the frequencies, and the load.
proc da::source::procfs::Cpu {h mvar} {
    upvar 1 $mvar m
    set P [dict get $m P]
    set cpu [da::procfs::stat::cpu [Keep $h $P/proc/stat]]
    if {[dict size [dict get $m kinds]]} {
        dict set cpu kinds [dict get $m kinds]
    }
    set freq {}
    foreach f [dict get $m freq] {
        if {[catch {Keep $h $f} t]} { set freq {}; break }
        lappend freq [expr {[string trim $t] / 1000}]
    }
    if {[llength $freq]} { dict set cpu freq $freq }
    if {![catch {Keep $h $P/proc/loadavg} t]} {
        dict set cpu load [da::procfs::stat::loadavg $t]
    }
    return $cpu
}

# The table of the processes. The channels of the processes are in the
# array ch_HANDLE, and the user, the cgroup, and the command line of each
# process are in meta_HANDLE as {start user cgroup cmd}. The marks of the
# processes of this sample go into a new array, so the loop has no unset
# (an unset of an array element costs about 4 us in ztcl 1.0.0-beta.8).
proc da::source::procfs::Procs {h mvar} {
    upvar 1 $mvar m
    variable ch_$h
    variable meta_$h
    variable detail_$h
    upvar 0 ch_$h ch meta_$h meta detail_$h detail
    set P [dict get $m P]
    set cap [dict get $m cap]
    set nch [array size ch]
    array set seen {}
    set rows {}
    foreach pid [glob -nocomplain -directory $P/proc -tails {[0-9]*}] {
        set path $P/proc/$pid/stat
        if {[info exists ch($pid)]} {
            set c $ch($pid)
            # The file is one line, and `gets` reads it with one read of
            # the kernel, where `read` needs a second read to find the end.
            if {[catch {seek $c 0; gets $c} text] || $text eq ""} {
                # The process ended, or its PID came back for a new one:
                # the channel of the old process gives an error.
                catch {::close $c}
                unset ch($pid)
                incr nch -1
                if {[catch {ReadOnce $path} text]} continue
            }
        } elseif {$cap ne "" && $nch >= $cap} {
            if {[catch {ReadOnce $path} text]} continue
        } elseif {[catch {Open $path} c opts]} {
            if {[lindex [dict get $opts -errorcode] 1] eq "EMFILE"} {
                # No file descriptor is left: keep fewer channels, and read
                # the other processes with an open each time.
                set cap [expr {max(0, $nch - 64)}]
                dict set m cap $cap
                foreach pid2 [lrange [array names ch] 0 63] {
                    catch {::close $ch($pid2)}
                    unset ch($pid2)
                    incr nch -1
                }
                if {[catch {ReadOnce $path} text]} continue
            } else {
                continue
            }
        } else {
            if {[catch {read $c} text] || $text eq ""} {
                catch {::close $c}
                continue
            }
            set ch($pid) $c
            incr nch
        }
        set p [da::procfs::stat::proc $text]
        if {$p eq ""} {
            # A name with a line break: read the whole file.
            if {[catch {ReadOnce $path} text]} continue
            set p [da::procfs::stat::proc $text]
            if {$p eq ""} continue
        }
        lassign $p - ppid name state cpu threads nice start vsz rss
        set seen($pid) 1
        if {![info exists meta($pid)] || [lindex $meta($pid) 0] != $start
                || [info exists detail($pid)]} {
            set meta($pid) [Meta $h m $pid $start]
        }
        lassign $meta($pid) - user cg cmd
        lappend rows [list $pid $ppid $name $user $state $cpu $rss $vsz $threads \
            $nice $start $cg $cmd]
    }
    # Close the channels of the processes that are gone.
    foreach pid [array names ch] {
        if {![info exists seen($pid)]} {
            catch {::close $ch($pid)}
            unset ch($pid)
        }
    }
    foreach pid [array names meta] {
        if {![info exists seen($pid)]} { unset meta($pid) }
    }
    set cols [concat [da::record::proc_cols] {cgroup cmd}]
    return [dict create cols $cols rows $rows]
}

# The details of a process: {start user cgroup cmd}. The command line is
# read for a process of -detail only; else the one of the last read stays.
proc da::source::procfs::Meta {h mvar pid start} {
    upvar 1 $mvar m
    variable meta_$h
    variable detail_$h
    upvar 0 meta_$h meta detail_$h detail
    set P [dict get $m P]
    set cmd ""
    if {[info exists meta($pid)] && [lindex $meta($pid) 0] == $start} {
        set cmd [lindex $meta($pid) 3]
    }
    set user ""
    if {![catch {ReadOnce $P/proc/$pid/status} t]} {
        set st [da::procfs::stat::status $t]
        if {[dict exists $st uid]} {
            set uid [dict get $st uid]
            set users [dict get $m users]
            set user [expr {[dict exists $users $uid] ? [dict get $users $uid] : $uid}]
        }
    }
    set cg ""
    if {![catch {ReadOnce $P/proc/$pid/cgroup} t]} {
        set cg [da::procfs::cgroup::path $t]
    }
    if {[info exists detail($pid)] && ![catch {ReadOnce $P/proc/$pid/cmdline} t]} {
        set cmd [da::procfs::stat::cmdline $t]
    }
    return [list $start $user $cg $cmd]
}

# The sensors of the hwmon chips and the thermal zones.
proc da::source::procfs::Sensors {h mvar} {
    upvar 1 $mvar m
    set out [dict create]
    foreach chip [dict get $m chips] {
        lassign $chip name dir labels inputs
        set files $labels
        foreach f $inputs {
            if {![catch {Keep $h $dir/$f} t]} { dict set files $f $t }
        }
        set out [dict merge $out [da::procfs::hwmon::sensors $name $files]]
    }
    foreach zone [dict get $m zones] {
        lassign $zone name dir type
        if {[catch {Keep $h $dir/temp} t]} continue
        set out [dict merge $out [da::procfs::hwmon::thermal $name [dict create type $type temp $t]]]
    }
    return $out
}

# The battery and the RAPL counters.
proc da::source::procfs::Power {h mvar} {
    upvar 1 $mvar m
    set out [dict create]
    set dir [dict get $m battery]
    if {$dir ne ""} {
        set files [dict create type Battery]
        foreach f {capacity status power_now current_now voltage_now} {
            if {[file exists $dir/$f] && ![catch {Keep $h $dir/$f} t]} {
                dict set files $f $t
            }
        }
        set b [da::procfs::hwmon::battery $files]
        if {[dict size $b]} { dict set out battery $b }
    }
    set energy [dict create]
    foreach zone [dict get $m rapl] {
        lassign $zone name dir max
        if {[catch {Keep $h $dir/energy_uj} t]} continue
        set e [da::procfs::hwmon::energy [dict create energy_uj $t max_energy_range_uj $max]]
        dict set energy $name $e
    }
    if {[dict size $energy]} { dict set out energy $energy }
    return $out
}

# The cards, with the GPU use of each process from the fdinfo scan.
proc da::source::procfs::Gpus {h mvar procs} {
    upvar 1 $mvar m
    variable gpu_every_ms
    if {[dict get $m gpu] && [llength $procs]} {
        set every [expr {max(1, ($gpu_every_ms + [dict get $m interval] - 1) / [dict get $m interval])}]
        set at [dict get $m scan_at]
        if {$at eq "" || [dict get $m samples] - $at >= $every} {
            dict set m gpu_procs [Fdinfo $h m $procs]
            dict set m scan_at [dict get $m samples]
        }
    }
    set out [dict create]
    foreach card [dict get $m cards] {
        lassign $card id dev static hw
        set device $static
        foreach f {gpu_busy_percent mem_info_vram_used} {
            if {[file exists $dev/$f] && ![catch {Keep $h $dev/$f} t]} {
                dict set device $f $t
            }
        }
        set hwmon [dict create]
        if {$hw ne ""} {
            foreach f {temp1_input power1_average power1_input} {
                if {[file exists $hw/$f] && ![catch {Keep $h $hw/$f} t]} {
                    dict set hwmon $f $t
                }
            }
        }
        set g [da::procfs::drm::card $device $hwmon]
        if {[dict get $g vendor] eq "nvidia"} {
            # The driver of NVIDIA gives no busy, memory, or fdinfo in
            # /sys: each number needs NVML.
            dict unset g pdev
            variable always
            dict set g reason [dict get $always gpus.nvidia]
            dict set out $id $g
            continue
        }
        if {[dict get $m gpu] && [dict exists $g pdev]} {
            set all [dict get $m gpu_procs]
            set pdev [dict get $g pdev]
            dict set g procs [expr {[dict exists $all $pdev] ? [dict get $all $pdev] : {}}]
        }
        dict unset g pdev
        dict set out $id $g
    }
    return $out
}

# The fdinfo scan: each open file of /dev/dri of each process. A process
# of another user gives an error, and the scan skips it.
proc da::source::procfs::Fdinfo {h mvar procs} {
    upvar 1 $mvar m
    set P [dict get $m P]
    set ipid [lsearch -exact [dict get $procs cols] pid]
    set clients {}
    foreach row [dict get $procs rows] {
        set pid [lindex $row $ipid]
        if {[catch {glob -nocomplain -directory $P/proc/$pid/fd -tails *} fds]} continue
        foreach fd $fds {
            if {[catch {file readlink $P/proc/$pid/fd/$fd} target]} continue
            if {![string match /dev/dri/* $target]} continue
            if {[catch {ReadOnce $P/proc/$pid/fdinfo/$fd} t]} continue
            set info [da::procfs::fdinfo::parse $t]
            if {[dict size $info]} { lappend clients $pid $info }
        }
    }
    return [da::procfs::fdinfo::merge $clients]
}

# The numbers of Linux only: PSI, the cgroups, and the units.
proc da::source::procfs::OsExtra {h mvar procs} {
    upvar 1 $mvar m
    set P [dict get $m P]
    set out [dict create]
    if {[dict get $m psi]} {
        set psi [dict create]
        foreach k {cpu memory io} {
            if {![catch {Keep $h $P/proc/pressure/$k} t]} {
                dict set psi $k [da::procfs::psi::parse $t]
            }
        }
        dict set out psi $psi
    }
    set root [dict get $m cgroot]
    if {$root ne "" && [llength $procs]} {
        lassign [Cgroups $h $root $procs] cgroups units
        dict set out cgroups $cgroups
        dict set out units $units
    }
    return [dict create linux $out]
}

# The cgroups of the processes and each parent, and the units: a list of
# two dicts. The count of processes of a cgroup has the processes of its
# children.
proc da::source::procfs::Cgroups {h root procs} {
    set icg [lsearch -exact [dict get $procs cols] cgroup]
    array set own {}
    foreach row [dict get $procs rows] {
        set path [lindex $row $icg]
        if {[info exists own($path)]} { incr own($path) } else { set own($path) 1 }
    }
    array set count {}
    foreach path [array names own] {
        if {$path eq ""} continue
        foreach p [da::procfs::cgroup::parents $path] {
            if {[info exists count($p)]} {
                incr count($p) $own($path)
            } else {
                set count($p) $own($path)
            }
        }
    }
    set cgroups [dict create]
    set units [dict create]
    foreach path [lsort [array names count]] {
        set dir [expr {$path eq "/" ? $root : "$root$path"}]
        set e [dict create]
        if {![catch {Keep $h $dir/cpu.stat} t]} {
            set ns [da::procfs::cgroup::cpu_stat $t]
            if {$ns ne ""} { dict set e cpu_ns $ns }
        }
        if {[file exists $dir/memory.current] && ![catch {Keep $h $dir/memory.current} t]} {
            set b [da::procfs::cgroup::memory_current $t]
            if {$b ne ""} { dict set e mem $b }
        }
        if {[file exists $dir/io.stat] && ![catch {Keep $h $dir/io.stat} t]} {
            set e [dict merge $e [da::procfs::cgroup::io_stat $t]]
        }
        dict set e procs $count($path)
        set unit [da::procfs::cgroup::unit $path]
        if {$unit ne ""} {
            dict set e unit $unit
            set u [dict create]
            foreach k {cpu_ns mem procs} {
                if {[dict exists $e $k]} { dict set u $k [dict get $e $k] }
            }
            dict set units $unit $u
        }
        set id [da::procfs::cgroup::container $path]
        if {$id ne ""} { dict set e container $id }
        dict set cgroups $path $e
    }
    return [list $cgroups $units]
}
