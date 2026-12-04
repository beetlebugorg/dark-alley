# What this shows: a source of made-up records from a seed, for each OS.
# APIs: Tcl core only: dict, expr, format, namespace variables. No Tk, no clock,
#   no file, no random: a linear congruential generator gives the numbers.
# Platforms: each, the web, and the tests.
# SPDX-License-Identifier: MIT

# The made-up source (docs/dev/spec.md, sections 3.1 and 12, item 6).
#
# The source makes up one machine from a seed, as data.tcl of the observe
# mock-up of ztk does. The same seed gives the same records. With `-os`,
# it acts as Linux, macOS, or Windows, and gives the fields and the
# missing fields of that OS, so the site and the tests show each OS tab.
# Each name in it is made up.
#
# The time of a record is virtual: sample N has t = N * interval. The
# counters grow by the loads of the processes over that time, so the rates
# of core/rates.tcl give back the loads.
#
# The source also takes the signals of core/actions.tcl: `signal` writes
# the signal into a log, and TERM, KILL, and INT end the process at the
# next sample. A test reads the log with `signals`.
#
#   set h [da::source::fake::open {-os linux -seed 7 -procs 200}]
#   set record [da::source::fake::sample $h]
#   da::source::fake::close $h

namespace eval da::source::fake {
    variable next 0
    variable S

    # The defaults of `open`.
    variable defaults {-os linux -seed 1 -procs 160 -interval 1000 -host ""}

    # The programs of a desktop. Each name is made up.
    variable apps {
        {browser 6 9.0 420 2}
        {browser-tab 1 3.0 180 6}
        {editor 4 1.5 260 1}
        {terminal 2 0.4 60 2}
        {shell 1 0.0 6 3}
        {mail-sync 3 0.6 140 1}
        {music 3 1.2 120 1}
        {chat 5 2.0 310 1}
        {photo-tool 4 0.2 210 1}
        {indexer 2 4.0 90 1}
        {backup-agent 2 0.3 70 1}
        {build-worker 1 60.0 300 0}
        {db-server 8 2.5 520 1}
        {web-server 4 0.8 80 1}
        {notes 2 0.1 90 1}
    }

    # The processes of each OS: name, user, threads, load %, RSS MiB.
    variable system {
        linux {
            {init root 1 0.1 12} {kthreadd root 1 0.0 0} {kworker/0:1 root 1 0.3 0}
            {kworker/2:0 root 1 0.2 0} {journal-d root 1 0.2 40} {udev-d root 1 0.0 10}
            {net-manager root 3 0.1 18} {audio-server USER 4 0.9 24} {compositor USER 14 3.5 260}
            {session-bus USER 1 0.1 6} {portal-d USER 4 0.0 22} {container-d root 12 0.3 48}
        }
        macos {
            {kernel_task root 220 4.0 2 } {launchd root 4 0.1 16} {WindowServer _windowserver 18 5.0 380}
            {logd root 6 0.4 30} {spotlight-d USER 8 1.0 120} {cfprefs-d USER 3 0.0 8}
            {power-d root 2 0.0 6} {dock USER 5 0.2 70} {finder USER 7 0.1 110}
        }
        windows {
            {System SYSTEM 230 1.5 0} {Registry SYSTEM 4 0.0 70} {smss.exe SYSTEM 2 0.0 1}
            {csrss.exe SYSTEM 12 0.3 6} {wininit.exe SYSTEM 1 0.0 7} {services.exe SYSTEM 8 0.2 12}
            {svchost.exe SYSTEM 18 0.6 40} {svchost.exe {LOCAL SERVICE} 9 0.2 20}
            {dwm.exe {DWM-1} 16 2.5 140} {explorer.exe USER 60 0.8 160} {search-host.exe USER 22 0.5 90}
        }
    }

    namespace export open fields sample close signal signals
}

# da::source::fake::open ?options?
#
# Returns a handle. The options are -os linux|macos|windows, -seed N,
# -procs N (the count of processes, at least 40), -interval MS (the
# virtual time between samples), and -host NAME.
proc da::source::fake::open {{options {}}} {
    variable next
    variable defaults
    variable S
    set o [dict merge $defaults $options]
    dict for {k v} $o {
        if {$k ni {-os -seed -procs -interval -host}} {
            error "da::source::fake: unknown option \"$k\""
        }
    }
    if {[dict get $o -os] ni {linux macos windows}} {
        error "da::source::fake: -os is linux, macos, or windows"
    }
    set h fake[incr next]
    set S($h) [Machine $o]
    return $h
}

# da::source::fake::close handle
proc da::source::fake::close {h} {
    variable S
    unset -nocomplain S($h)
    return
}

# da::source::fake::fields handle
#
# Returns {present {FIELD ...} missing {FIELD REASON ...}} for the OS of
# the source.
proc da::source::fake::fields {h} {
    variable S
    set m $S($h)
    set missing [dict get $m missing]
    set present {}
    foreach f [dict keys [da::record::fields]] {
        if {$f ni {missing} && ![dict exists $missing $f]} { lappend present $f }
    }
    return [dict create present $present missing $missing]
}

# da::source::fake::signal handle pid sig
#
# Writes a signal into the log of the source. TERM, KILL, and INT end the
# process at the next sample. An unknown PID is an error, as kill(2) gives
# ESRCH.
proc da::source::fake::signal {h pid sig} {
    variable S
    set m $S($h)
    if {![dict exists $m procs $pid]} {
        error "no such process: $pid" "" [list POSIX ESRCH]
    }
    dict lappend m log [list $pid $sig]
    if {$sig in {TERM KILL INT}} {
        dict set m procs $pid dying 1
    }
    set S($h) $m
    return
}

# da::source::fake::signals handle
#
# Returns the log of signals: a list of {PID SIGNAL}.
proc da::source::fake::signals {h} {
    variable S
    return [dict get $S($h) log]
}

# ---- the generator ----

# The next number of the generator of a machine, from 0 to below 1.
proc da::source::fake::Rand {mvar} {
    upvar 1 $mvar m
    set s [expr {([dict get $m seed] * 1103515245 + 12345) % 2147483648}]
    dict set m seed $s
    return [expr {$s / 2147483648.0}]
}

# A number from LO to below HI.
proc da::source::fake::Between {mvar lo hi} {
    upvar 1 $mvar m
    return [expr {$lo + [Rand m] * ($hi - $lo)}]
}

# A whole number from LO to HI.
proc da::source::fake::Int {mvar lo hi} {
    upvar 1 $mvar m
    return [expr {$lo + int([Rand m] * ($hi - $lo + 1))}]
}

# A hex id of N digits.
proc da::source::fake::Hex {mvar n} {
    upvar 1 $mvar m
    set out ""
    for {set i 0} {$i < $n} {incr i} {
        append out [string index 0123456789abcdef [Int m 0 15]]
    }
    return $out
}

# ---- the machine ----

# Makes up a machine: the static parts and the first counters.
proc da::source::fake::Machine {o} {
    variable apps
    variable system
    set os [dict get $o -os]
    set m [dict create os $os seed [expr {([dict get $o -seed] * 7919 + 17) % 2147483648}] \
        step 0 interval [dict get $o -interval] log {} nextpid 0]
    # Warm the generator, so two near seeds give two different machines.
    for {set i 0} {$i < 5} {incr i} { Rand m }

    switch -- $os {
        linux {
            set name [expr {[dict get $o -host] ne "" ? [dict get $o -host] : "lantern"}]
            set host [dict create name $name kernel "6.12.4-fake" cores 12 \
                model "Made-up x86-64 CPU, 4 P cores and 8 E cores"]
            set kinds [dict create p {0 1 2 3} e {4 5 6 7 8 9 10 11}]
            set user kit
            dict set m mem_total [expr {32 * 1024 ** 3}]
            dict set m swap_total [expr {8 * 1024 ** 3}]
            dict set m pidbase 300
        }
        macos {
            set name [expr {[dict get $o -host] ne "" ? [dict get $o -host] : "harbor"}]
            set host [dict create name $name kernel "Darwin 24.1.0 (fake)" cores 10 \
                model "Made-up arm64 SoC, 6 P cores and 4 E cores"]
            set kinds [dict create p {4 5 6 7 8 9} e {0 1 2 3}]
            set user kit
            dict set m mem_total [expr {16 * 1024 ** 3}]
            dict set m swap_total [expr {2 * 1024 ** 3}]
            dict set m pidbase 80
        }
        windows {
            set name [expr {[dict get $o -host] ne "" ? [dict get $o -host] : "QUAY"}]
            set host [dict create name $name kernel "10.0.26100 (fake)" cores 8 \
                model "Made-up x86-64 CPU, 8 cores"]
            set kinds {}
            set user kit
            dict set m mem_total [expr {16 * 1024 ** 3}]
            dict set m swap_total [expr {4 * 1024 ** 3}]
            dict set m pidbase 4
        }
    }
    dict set host user $user
    dict set m host $host
    dict set m kinds $kinds
    dict set m user $user
    dict set m boot_s [Int m 3600 400000]

    # The processes: the system ones, the apps, and workers up to -procs.
    set want [expr {max(40, [dict get $o -procs])}]
    dict set m procs [dict create]
    set pid [dict get $m pidbase]
    dict set m nextpid $pid
    set first 1
    foreach p [dict get $system $os] {
        lassign $p pname puser threads load rss
        if {$puser eq "USER"} { set puser $user }
        set ppid [expr {$first ? 0 : [dict get $m pidbase]}]
        AddProc m $pname $puser $threads $load $rss $ppid sys
        set first 0
    }
    set session [dict get $m nextpid]
    AddProc m [dict get {linux session-d macos loginwindow windows sihost.exe} $os] $user 3 0.1 30 [dict get $m pidbase] sys
    set napps 0
    while {[dict size [dict get $m procs]] < $want} {
        set a [lindex $apps [expr {$napps % [llength $apps]}]]
        lassign $a aname threads load rss count
        if {$napps >= [llength $apps]} {
            set aname "worker-[expr {$napps - [llength $apps] + 1}]"
            set threads 1
            set load [Between m 0.0 0.5]
            set rss [Int m 4 40]
            set count 1
        }
        if {$os eq "windows" && ![string match *.exe $aname]} { append aname .exe }
        if {$count == 0} { set count 1 }
        set parent [AddProc m $aname $user $threads $load $rss $session app]
        for {set k 1} {$k < $count && [dict size [dict get $m procs]] < $want} {incr k} {
            AddProc m $aname $user [expr {max(1, $threads / 2)}] [expr {$load / 3.0}] \
                [expr {$rss / 2}] $parent app
        }
        incr napps
    }

    # The counters of the system, from a plausible start.
    set ncores [dict get $host cores]
    set cores {}
    for {set i 0} {$i < $ncores} {incr i} {
        set up [expr {[dict get $m boot_s] * 1000000000}]
        lappend cores [dict create user [expr {$up / 20}] system [expr {$up / 50}] \
            idle [expr {$up - $up / 20 - $up / 50 - $up / 200 - $up / 400}] iowait [expr {$up / 200}] other [expr {$up / 400}]]
    }
    dict set m cores $cores

    set disks [dict get {
        linux {nvme0n1 {r 0.6 w 0.4} sda {r 0.05 w 0.02}}
        macos {disk0 {r 0.8 w 0.5}}
        windows {{0 C:} {r 0.7 w 0.5} {1 D:} {r 0.05 w 0.01}}
    } $os]
    dict set m disks [dict create]
    dict for {d v} $disks {
        dict set m disks $d [dict create read_b [Int m 1000000000 90000000000] write_b [Int m 1000000000 60000000000] \
            read_ops [Int m 100000 9000000] write_ops [Int m 100000 6000000] busy_ns [Int m 1000000000 900000000000] \
            r [dict get $v r] w [dict get $v w]]
    }
    set nets [dict get {
        linux {lo 0.2 wlp2s0 1.0 enp0s31f6 0.0 docker0 0.05}
        macos {lo0 0.2 en0 1.0 utun3 0.1}
        windows {Loopback 0.1 Wi-Fi 1.0 Ethernet 0.0}
    } $os]
    dict set m net [dict create]
    dict for {i act} $nets {
        set rx [expr {$act > 0 ? [Int m 100000000 9000000000] : 0}]
        set tx [expr {$act > 0 ? [Int m 10000000 900000000] : 0}]
        dict set m net $i [dict create rx_b $rx tx_b $tx rx_pk [expr {$rx / 900}] tx_pk [expr {$tx / 300}] act $act]
    }
    dict set m fs [dict get {
        linux {/ {size 512110190592 used 201326592000 type ext4 dev nvme0n1p2}
               /home {size 1000204886016 used 612032839680 type ext4 dev nvme0n1p3}
               /boot/efi {size 1071644672 used 66060288 type vfat dev nvme0n1p1}
               /mnt/backup {size 2000398934016 used 1300000000000 type ext4 dev sda1}}
        macos {/ {size 994662584320 used 11811160064 type apfs dev disk3s1s1}
               /System/Volumes/Data {size 994662584320 used 401231544320 type apfs dev disk3s5}}
        windows {C:\\ {size 1022870155264 used 512000000000 type NTFS dev {0 C:}}
                 D:\\ {size 2000396746752 used 300000000000 type NTFS dev {1 D:}}}
    } $os]
    dict set m energy_uj [Int m 1000000 200000000]
    dict set m gpu_busy_ns [dict create]
    dict set m thermal nominal
    dict set m battery [Between m 40 95]
    dict set m psi [dict create cpu 0.0 memory 0.0 io 0.0]
    if {$os eq "linux"} {
        dict set m containers [list [Hex m 12] [Hex m 12]]
    }

    dict set m missing [Missing $os]
    return $m
}

# Adds a process; returns its PID.
proc da::source::fake::AddProc {mvar name user threads load rss ppid kind} {
    upvar 1 $mvar m
    set pid [dict get $m nextpid]
    dict set m nextpid [expr {$pid + [Int m 1 37]}]
    set start [expr {([dict get $m boot_s] - [Int m 60 3000]) * 1000000000 + [Int m 0 999] * 1000000}]
    if {$start < 0} { set start [Int m 1 99999] }
    set cpu [expr {wide($load * 1e7 * [Int m 100 3000])}]
    dict set m procs $pid [dict create name $name user $user ppid $ppid threads $threads \
        load $load rss [expr {$rss * 1048576 + [Int m 0 1048575]}] vsz [expr {($rss + 200) * 1048576 * 4}] \
        nice [expr {$kind eq "sys" && $user eq "root" ? [lindex {0 0 -20 0} [Int m 0 3]] : [lindex {0 0 0 10} [Int m 0 3]]}] \
        start $start cpu_ns $cpu kind $kind phase [Between m 0 6.28] dying 0 \
        state [expr {$load > 5 ? "R" : "S"}]]
    return $pid
}

# The reasons of the fields that the OS of the source cannot give. They
# are the reasons that the real source of the OS gives.
proc da::source::fake::Missing {os} {
    switch -- $os {
        linux {
            return [dict create \
                units.state "the state of a unit needs D-Bus: ztcl#1417 (G5)" \
                gpus.nvidia "NVML needs ztcl#1416 (G4)" \
                power.battery "no battery in /sys/class/power_supply"]
        }
        macos {
            return [dict create \
                os_extra.launchd "no public API lists the launchd jobs" \
                power.energy "the power of each part needs powermetrics, which needs root"]
        }
        windows {
            return [dict create \
                sensors "Windows has no public API for sensors with no driver" \
                cpu.load "Windows has no load average" \
                power.energy "no energy counter with no driver" \
                power.battery "no battery"]
        }
    }
}

# ---- a sample ----

# da::source::fake::sample handle
#
# Returns the next record.
proc da::source::fake::sample {h} {
    variable S
    set m $S($h)
    dict incr m step
    set step [dict get $m step]
    set dt [dict get $m interval]
    set t [expr {$step * $dt}]
    set os [dict get $m os]

    Churn m $step

    # The processes: the load moves on a slow wave, with noise and bursts.
    set total_load 0.0
    set rows {}
    set procs [dict get $m procs]
    set cols [concat [da::record::proc_cols] [dict get {
        linux {cgroup cmd}
        macos {energy_nj cmd}
        windows {handles cmd}
    } $os]]
    dict for {pid p} $procs {
        if {[dict get $p dying]} {
            dict unset procs $pid
            continue
        }
        set base [dict get $p load]
        set wave [expr {1.0 + 0.6 * sin($step / 9.0 + [dict get $p phase])}]
        set load [expr {$base * $wave * (0.7 + 0.6 * [Rand m])}]
        if {[dict get $p name] in {browser compositor WindowServer indexer dwm.exe} && [Rand m] < 0.06} {
            set load [expr {$load + [Between m 20 90]}]
        }
        set load [expr {min($load, 100.0 * [dict get $p threads])}]
        set total_load [expr {$total_load + $load}]
        dict set p cpu_ns [expr {[dict get $p cpu_ns] + wide($load * $dt * 10000)}]
        set rss [expr {max(0, [dict get $p rss] + wide(([Rand m] - 0.48) * 262144))}]
        dict set p rss $rss
        dict set p state [expr {$load > 30 ? "R" : ([Rand m] < 0.01 ? "D" : "S")}]
        if {$pid < [dict get $m pidbase] + 200 && [dict get $p kind] eq "sys" && [string match k* [dict get $p name]]} {
            dict set p state I
        }
        dict set procs $pid $p
        set row [list $pid [dict get $p ppid] [dict get $p name] [dict get $p user] [dict get $p state] \
            [dict get $p cpu_ns] [dict get $p rss] [dict get $p vsz] [dict get $p threads] [dict get $p nice] \
            [dict get $p start]]
        switch -- $os {
            linux { lappend row [CgroupOf m $pid $p] [CmdOf $p] }
            macos { lappend row [expr {[dict get $p cpu_ns] * 5}] [CmdOf $p] }
            windows { lappend row [expr {40 + [dict get $p threads] * 11 + $pid % 97}] [CmdOf $p] }
        }
        lappend rows $row
    }
    dict set m procs $procs

    # The cores share the load of the processes.
    set ncores [llength [dict get $m cores]]
    set cores {}
    set i 0
    set per [expr {$total_load / $ncores}]
    set tot [dict create user 0 system 0 idle 0 iowait 0 other 0]
    foreach c [dict get $m cores] {
        set e [expr {[dict exists $m kinds e] && $i in [dict get $m kinds e]}]
        set busy [expr {min(99.0, max(0.5, $per * ($e ? 0.7 : 1.3) * (0.6 + 0.8 * [Rand m])))}]
        set span [expr {$dt * 1000000}]
        set b [expr {wide($busy / 100.0 * $span)}]
        set u [expr {wide($b * 0.72)}]
        set s [expr {wide($b * 0.22)}]
        set o [expr {$b - $u - $s}]
        set io [expr {wide($span * 0.004 * [Rand m])}]
        set idle [expr {$span - $b - $io}]
        foreach {k v} [list user $u system $s other $o iowait $io idle $idle] {
            dict incr c $k $v
            dict incr tot $k [dict get $c $k]
        }
        lappend cores $c
        incr i
    }
    dict set m cores $cores

    # The record.
    set r [dict create t $t os $os host [dict get $m host] \
        uptime [expr {[dict get $m boot_s] + $t / 1000}]]
    set freq {}
    for {set i 0} {$i < $ncores} {incr i} {
        set e [expr {[dict exists $m kinds e] && $i in [dict get $m kinds e]}]
        lappend freq [expr {$e ? [Int m 800 3200] : [Int m 1200 5100]}]
    }
    set cpu [dict create total $tot cores $cores freq $freq]
    if {[dict size [dict get $m kinds]]} {
        dict set cpu kinds [dict get $m kinds]
    }
    if {$os ne "windows"} {
        set l1 [expr {$total_load / 100.0}]
        dict set cpu load [list [format %.2f $l1] [format %.2f [expr {$l1 * 0.9 + 0.3}]] [format %.2f [expr {$l1 * 0.8 + 0.5}]]]
    }
    dict set r cpu $cpu

    set used 0
    foreach row $rows { incr used [lindex $row 6] }
    set total [dict get $m mem_total]
    set used [expr {min($total - 1073741824, wide($used * 0.55) + 2147483648)}]
    set cached [expr {wide(($total - $used) * 0.45)}]
    set mem [dict create total $total used $used avail [expr {$total - $used}] cached $cached \
        swap_total [dict get $m swap_total] swap_used [expr {wide([dict get $m swap_total] * 0.07)}]]
    if {$os eq "macos"} {
        dict set mem compressed [expr {wide($used * 0.12)}]
    }
    dict set r mem $mem
    dict set r procs [dict create cols $cols rows $rows]

    # Disks, mounts, and the network.
    set disks [dict create]
    dict for {d v} [dict get $m disks] {
        set rb [expr {wide([dict get $v r] * [Between m 0 8] * 1048576 * $dt / 1000)}]
        set wb [expr {wide([dict get $v w] * [Between m 0 6] * 1048576 * $dt / 1000)}]
        dict incr v read_b $rb
        dict incr v write_b $wb
        dict incr v read_ops [expr {$rb / 16384}]
        dict incr v write_ops [expr {$wb / 8192}]
        dict incr v busy_ns [expr {wide(min(1.0, ($rb + $wb) / 400000000.0) * $dt * 1000000)}]
        dict set m disks $d $v
        dict set disks $d [dict create read_b [dict get $v read_b] write_b [dict get $v write_b] \
            read_ops [dict get $v read_ops] write_ops [dict get $v write_ops] busy_ns [dict get $v busy_ns]]
    }
    dict set r disks $disks
    set fs [dict create]
    dict for {mount v} [dict get $m fs] {
        set used [expr {[dict get $v used] + $step * 4096}]
        dict set fs $mount [dict create size [dict get $v size] free [expr {[dict get $v size] - $used}] \
            type [dict get $v type] dev [dict get $v dev]]
    }
    dict set r fs $fs
    set net [dict create]
    dict for {i v} [dict get $m net] {
        set act [dict get $v act]
        set rx [expr {wide($act * [Between m 0 2] * 1048576 * $dt / 1000)}]
        set tx [expr {wide($act * [Between m 0 0.3] * 1048576 * $dt / 1000)}]
        if {$act > 0 && [Rand m] < 0.05} { set rx [expr {$rx * 8}] }
        dict incr v rx_b $rx
        dict incr v tx_b $tx
        dict incr v rx_pk [expr {$rx / 1200}]
        dict incr v tx_pk [expr {$tx / 400}]
        dict set m net $i $v
        dict set net $i [dict create rx_b [dict get $v rx_b] tx_b [dict get $v tx_b] \
            rx_pk [dict get $v rx_pk] tx_pk [dict get $v tx_pk]]
    }
    dict set r net $net

    dict set r gpus [Gpus m $rows $cols $dt]
    if {$os ne "windows"} {
        dict set r sensors [Sensors m $total_load]
    }
    set power [dict create]
    if {$os eq "linux"} {
        set pkg_mw [expr {3000 + $total_load * 120}]
        dict set m energy_uj [expr {([dict get $m energy_uj] + wide($pkg_mw * $dt)) % 262143328850}]
        dict set power energy [dict create package-0 [dict create uj [dict get $m energy_uj] max_uj 262143328850]]
    }
    if {$os eq "macos"} {
        set b [expr {max(5.0, [dict get $m battery] - 0.01)}]
        dict set m battery $b
        dict set power battery [dict create pct [format %.0f $b] state discharging power_mw [expr {wide(4000 + $total_load * 60)}]]
    }
    if {[dict size $power]} { dict set r power $power }
    dict set r os_extra [OsExtra m $rows $cols $total_load]
    dict set r missing [dict get $m missing]
    set S($h) $m
    return $r
}

# Starts and ends the short processes: a build worker each 12 samples that
# lives for 5, and each 40 samples a PID that comes back with a new start.
proc da::source::fake::Churn {mvar step} {
    upvar 1 $mvar m
    if {$step % 12 == 3} {
        set pid [AddProc m [expr {[dict get $m os] eq "windows" ? "compile-job.exe" : "compile-job"}] \
            [dict get $m user] 1 85.0 120 [dict get $m pidbase] app]
        dict set m procs $pid state R
        dict set m procs $pid cpu_ns 0
        dict set m procs $pid life 5
    }
    dict for {pid p} [dict get $m procs] {
        if {[dict exists $p life]} {
            set life [expr {[dict get $p life] - 1}]
            if {$life <= 0} {
                dict set m procs $pid dying 1
            } else {
                dict set m procs $pid life $life
            }
        }
    }
    if {$step % 40 == 20} {
        # A PID comes back: the same number with a new start time.
        set pid [dict get $m pidbase]
        incr pid 7
        if {[dict exists $m procs $pid]} {
            set p [dict get $m procs $pid]
            dict set p start [expr {([dict get $m boot_s] * 1000000000) + [dict get $m step] * [dict get $m interval] * 1000000}]
            dict set p cpu_ns 0
            dict set m procs $pid $p
        }
    }
}

# The command line of a process.
proc da::source::fake::CmdOf {p} {
    set n [dict get $p name]
    switch -glob -- $n {
        browser-tab { return "/opt/browser/browser --type=renderer --lang=en-US" }
        browser { return "/opt/browser/browser --restore-last-session" }
        k* { if {[dict get $p user] eq "root"} { return "" } }
        *.exe { return "C:\\Program Files\\$n" }
    }
    return "/usr/bin/$n"
}

# The cgroup of a Linux process.
proc da::source::fake::CgroupOf {mvar pid p} {
    upvar 1 $mvar m
    set n [dict get $p name]
    if {[dict get $p user] eq "root"} {
        if {[string match k* $n]} { return "/" }
        if {$n eq "init"} { return "/init.scope" }
        return "/system.slice/$n.service"
    }
    switch -- $n {
        db-server { return "/system.slice/docker-[lindex [dict get $m containers] 0].scope" }
        web-server { return "/system.slice/docker-[lindex [dict get $m containers] 1].scope" }
    }
    if {$n in {audio-server session-bus portal-d compositor}} {
        return "/user.slice/user-1000.slice/user@1000.service/session.slice/$n.service"
    }
    return "/user.slice/user-1000.slice/user@1000.service/app.slice/app-$n.scope"
}

# The GPUs of the OS, with the processes that use them.
proc da::source::fake::Gpus {mvar rows cols dt} {
    upvar 1 $mvar m
    set os [dict get $m os]
    set users {}
    set ipid [lsearch -exact $cols pid]
    set iname [lsearch -exact $cols name]
    foreach row $rows {
        if {[lindex $row $iname] in {browser compositor WindowServer dwm.exe browser.exe photo-tool photo-tool.exe chat chat.exe}} {
            lappend users [lindex $row $ipid] [lindex $row $iname]
        }
    }
    set procs [dict create]
    set busy 0.0
    foreach {pid name} $users {
        set pct [expr {[string match *compositor* $name] || [string match dwm* $name] || $name eq "WindowServer" ? 6.0 : 2.0}]
        set pct [expr {$pct * (0.5 + [Rand m])}]
        if {[Rand m] < 0.05} { set pct [expr {$pct + 40}] }
        set busy [expr {$busy + $pct}]
        set ns [expr {([dict exists $m gpu_busy_ns $pid] ? [dict get $m gpu_busy_ns $pid] : 0) + wide($pct * $dt * 10000)}]
        dict set m gpu_busy_ns $pid $ns
        set p [dict create busy_ns $ns mem [expr {(64 + $pid % 300) * 1048576}]]
        if {$os eq "windows"} {
            dict set p engine [expr {[string match *dwm* $name] ? "3D" : ([string match chat* $name] ? "VideoDecode" : "3D")}]
        }
        dict set procs $pid $p
    }
    set busy [expr {min(100.0, $busy)}]
    switch -- $os {
        linux {
            return [dict create card0 [dict create name "Made-up discrete GPU" vendor amd \
                busy_pct [format %.0f $busy] mem_used [expr {wide(1.2e9 + $busy * 2e7)}] mem_total 8573157376 \
                temp_mc [expr {wide(45000 + $busy * 300)}] power_mw [expr {wide(12000 + $busy * 1500)}] \
                engines [dict create gfx [format %.0f $busy] compute [format %.0f [expr {$busy * 0.1}]] \
                    video [format %.0f [expr {$busy * 0.05}]]] procs $procs]]
        }
        macos {
            return [dict create gpu0 [dict create name "Made-up integrated GPU, 16 cores" vendor apple \
                busy_pct [format %.0f $busy] mem_used [expr {wide(9e8 + $busy * 1e7)}] \
                engines [dict create render [format %.0f $busy] tiler [format %.0f [expr {$busy * 0.6}]]] procs $procs]]
        }
        windows {
            return [dict create gpu0 [dict create name "Made-up discrete GPU" vendor nvidia \
                busy_pct [format %.0f $busy] mem_used [expr {wide(1.6e9 + $busy * 2e7)}] mem_total 12884901888 \
                engines [dict create 3D [format %.0f $busy] Copy [format %.0f [expr {$busy * 0.2}]] \
                    VideoDecode [format %.0f [expr {$busy * 0.08}]] VideoEncode 0 Compute [format %.0f [expr {$busy * 0.1}]]] \
                procs $procs]]
        }
    }
}

# The sensors of Linux and macOS.
proc da::source::fake::Sensors {mvar load} {
    upvar 1 $mvar m
    set pkg [expr {wide(42000 + min(50000, $load * 160) + [Int m -800 800])}]
    if {[dict get $m os] eq "linux"} {
        return [dict create \
            cpu-package [dict create kind temp value $pkg unit mC label "CPU package"] \
            cpu-core-0 [dict create kind temp value [expr {$pkg - [Int m 0 3000]}] unit mC label "Core 0"] \
            nvme-composite [dict create kind temp value [expr {38000 + [Int m 0 2000]}] unit mC label "NVMe composite"] \
            gpu-edge [dict create kind temp value [expr {44000 + [Int m 0 4000]}] unit mC label "GPU edge"] \
            fan1 [dict create kind fan value [expr {wide(900 + $load * 9)}] unit rpm label "CPU fan"]]
    }
    set t [expr {$pkg > 85000 ? "serious" : ($pkg > 72000 ? "fair" : "nominal")}]
    dict set m thermal $t
    return [dict create \
        soc-p-cluster [dict create kind temp value $pkg unit mC label "P cluster"] \
        soc-e-cluster [dict create kind temp value [expr {$pkg - 6000}] unit mC label "E cluster"] \
        battery [dict create kind temp value [expr {31000 + [Int m 0 1500]}] unit mC label "Battery"]]
}

# The numbers that only one OS has.
proc da::source::fake::OsExtra {mvar rows cols load} {
    upvar 1 $mvar m
    set os [dict get $m os]
    switch -- $os {
        linux {
            set psi [dict create]
            foreach {k f} [list cpu [expr {$load / 30.0}] memory 0.4 io 1.2] {
                set v [expr {max(0.0, $f * (0.5 + [Rand m]))}]
                set old [dict get $m psi $k]
                set a10 [expr {$old * 0.6 + $v * 0.4}]
                dict set m psi $k $a10
                dict set psi $k [dict create some10 [format %.2f $a10] some60 [format %.2f [expr {$a10 * 0.8}]] \
                    some300 [format %.2f [expr {$a10 * 0.6}]] full10 [format %.2f [expr {$k eq "cpu" ? 0 : $a10 / 3}]] \
                    full60 [format %.2f [expr {$k eq "cpu" ? 0 : $a10 / 4}]] full300 [format %.2f [expr {$k eq "cpu" ? 0 : $a10 / 5}]]]
            }
            # The cgroups: the sum of the processes in each, and each parent.
            set icg [lsearch -exact $cols cgroup]
            set icpu [lsearch -exact $cols cpu_ns]
            set irss [lsearch -exact $cols rss]
            # The sums go into arrays first: a dict of dicts with one
            # update for each row and parent costs a copy each time.
            array set cpu {}
            array set mem {}
            array set nproc {}
            foreach row $rows {
                set path [lindex $row $icg]
                set c [lindex $row $icpu]
                set r [lindex $row $irss]
                while 1 {
                    if {[info exists cpu($path)]} {
                        set cpu($path) [expr {$cpu($path) + $c}]
                        set mem($path) [expr {$mem($path) + $r}]
                        incr nproc($path)
                    } else {
                        set cpu($path) $c
                        set mem($path) $r
                        set nproc($path) 1
                    }
                    if {$path eq "/"} break
                    set path [string range $path 0 [string last / $path]-1]
                    if {$path eq ""} { set path / }
                }
            }
            set cg [dict create]
            foreach path [lsort [array names cpu]] {
                dict set cg $path [dict create cpu_ns $cpu($path) mem $mem($path) \
                    io_r [expr {$cpu($path) / 1000}] io_w [expr {$cpu($path) / 3000}] procs $nproc($path)]
            }
            set units [dict create]
            dict for {path v} $cg {
                set leaf [string range $path [string last / $path]+1 end]
                if {[regexp {^docker-([0-9a-f]+)\.scope$} $leaf -> id]} {
                    dict set cg $path container $id
                }
                if {[string match *.service $leaf] || [string match *.scope $leaf]} {
                    dict set cg $path unit $leaf
                    if {[string match /system.slice/* $path] || [string match */user@1000.service/session.slice/* $path]} {
                        dict set units $leaf [dict create cpu_ns [dict get $v cpu_ns] mem [dict get $v mem] procs [dict get $v procs]]
                    }
                }
            }
            return [dict create linux [dict create psi $psi cgroups $cg units $units]]
        }
        macos {
            return [dict create macos [dict create thermal [dict get $m thermal]]]
        }
        windows {
            set services [dict create]
            set ipid [lsearch -exact $cols pid]
            set iname [lsearch -exact $cols name]
            set svchost {}
            foreach row $rows {
                if {[lindex $row $iname] eq "svchost.exe"} { lappend svchost [lindex $row $ipid] }
            }
            set i 0
            foreach {name display state start} {
                AudioSrv "Audio" running auto
                Dhcp "DHCP Client" running auto
                Spooler "Print Spooler" stopped manual
                WSearch "Search" running delayed
                wuauserv "Update" stopped manual
                EventLog "Event Log" running auto
                BITS "Background Transfer" stopped manual
                LanmanServer "File Sharing Server" running auto
            } {
                set pid [expr {$state eq "running" ? [lindex $svchost [expr {$i % max(1, [llength $svchost])}]] : 0}]
                dict set services $name [dict create display $display state $state start $start pid $pid]
                incr i
            }
            return [dict create windows [dict create services $services]]
        }
    }
}
