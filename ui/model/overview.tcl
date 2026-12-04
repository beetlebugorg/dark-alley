# What this shows: the view model of the overview: the tiles, the top processes, and the charts.
# APIs: Tcl core only: dict, core/units.tcl, ui/model/procs.tcl.
#   No Tk, no clock, no file, no random.
# Platforms: each.
# SPDX-License-Identifier: MIT

# The overview (docs/dev/spec.md, sections 3.5, view 1, and 12, item 19).
#
# `tiles` returns the six summary tiles of the window: CPU, memory, disk
# I/O, network, GPU, and temperature. A tile is a dict: id, caption,
# value, sub (the line under the value), reason (why the value is a dash,
# or ""), spark (the series of the small chart, or empty), level (ok,
# warn, bad, or ""), and target (the view of a click).
#
# `top` returns the 10 processes with the most CPU, and `toolbar` the
# lines of the toolbar.

namespace eval da::model::overview {
    namespace export tiles top toolbar
}

# The level of a percent: warn from 70, bad from 90.
proc da::model::overview::Level {pct} {
    if {$pct eq ""} { return "" }
    if {$pct >= 90} { return bad }
    if {$pct >= 70} { return warn }
    return ok
}

# da::model::overview::tiles record rates series
#
# Returns the list of the tiles. SERIES is the dict of da::model::series.
proc da::model::overview::tiles {r rates series} {
    set out {}

    # CPU.
    set cpu [da::model::get $rates cpu total]
    lassign [da::model::cell $cpu {da::units::pct} $r cpu] value reason
    set cores [da::model::get $r host cores]
    set load [da::model::get $r cpu load]
    set sub "$cores cores"
    if {$load ne ""} { append sub "  ·  load [format %.2f [lindex $load 0]]" }
    lappend out [dict create id cpu caption CPU value $value sub $sub reason $reason \
        spark [dict get $series cpu] max 100 level [Level $cpu] target cpu]

    # Memory.
    set used [da::model::get $r mem used]
    set total [da::model::get $r mem total]
    lassign [da::model::cell $used {da::units::bytes} $r mem] value reason
    set sub [expr {$total eq "" ? "" : "of [da::units::bytes $total]"}]
    set pct [expr {$used ne "" && $total ne "" && $total > 0 ? 100.0 * $used / $total : ""}]
    if {[da::model::get $r mem swap_used] ne "" && [da::model::get $r mem swap_used] > 0} {
        append sub "  ·  swap [da::units::bytes [dict get $r mem swap_used]]"
    }
    lappend out [dict create id memory caption MEMORY value $value sub $sub reason $reason \
        spark [dict get $series mem] max $total level [Level $pct] target memory]

    # Disk I/O.
    set rd [lindex [dict get $series dread] end]
    set wr [lindex [dict get $series dwrite] end]
    set both [expr {$rd eq "" && $wr eq "" ? "" : ($rd eq "" ? 0 : $rd) + ($wr eq "" ? 0 : $wr)}]
    lassign [da::model::cell $both {da::units::rate} $r disks] value reason
    set sub [expr {$both eq "" ? "" : "read [da::units::rate $rd]  ·  write [da::units::rate $wr]"}]
    set spark {}
    foreach a [dict get $series dread] b [dict get $series dwrite] {
        lappend spark [expr {($a eq "" ? 0 : $a) + ($b eq "" ? 0 : $b)}]
    }
    lappend out [dict create id disk caption "DISK I/O" value $value sub $sub reason $reason \
        spark $spark max "" level "" target disks]

    # Network.
    set rx [lindex [dict get $series rx] end]
    set tx [lindex [dict get $series tx] end]
    set both [expr {$rx eq "" && $tx eq "" ? "" : ($rx eq "" ? 0 : $rx) + ($tx eq "" ? 0 : $tx)}]
    lassign [da::model::cell $both {da::units::rate} $r net] value reason
    set sub [expr {$both eq "" ? "" : "in [da::units::rate $rx]  ·  out [da::units::rate $tx]"}]
    lappend out [dict create id net caption NETWORK value $value sub $sub reason $reason \
        spark [dict get $series rx] max "" level "" target network]

    # GPU: the first GPU.
    set gpus [da::model::get $r gpus]
    if {[dict size $gpus]} {
        set id [lindex [dict keys $gpus] 0]
        set g [dict get $gpus $id]
        set busy [da::model::get $g busy_pct]
        lassign [da::model::cell $busy {da::units::pct} $r gpus] value reason
        set sub [da::model::get $g name]
        if {[da::model::get $g mem_used] ne ""} {
            set sub "[da::units::bytes [dict get $g mem_used]] used"
        }
        if {[dict size $gpus] > 1} { append sub "  ·  [dict size $gpus] GPUs" }
        lappend out [dict create id gpu caption GPU value $value sub $sub reason $reason \
            spark [dict get $series gpu] max 100 level [Level $busy] target gpu]
    } else {
        set reason [da::model::reason $r gpus gpus.nvidia]
        if {$reason eq ""} { set reason "the source found no GPU" }
        lappend out [dict create id gpu caption GPU value - sub "" reason $reason \
            spark {} max 100 level "" target gpu]
    }

    # Temperature: the hottest sensor.
    set hot ""
    set label ""
    dict for {k s} [da::model::get $r sensors] {
        if {[dict get $s kind] eq "temp" && ($hot eq "" || [dict get $s value] > $hot)} {
            set hot [dict get $s value]
            set label [expr {[dict exists $s label] ? [dict get $s label] : $k}]
        }
    }
    lassign [da::model::cell $hot {da::units::temp} $r sensors] value reason
    set extra [da::model::get $r os_extra macos thermal]
    set sub $label
    if {$extra ne ""} { append sub "  ·  pressure $extra" }
    set level [expr {$hot eq "" ? "" : ($hot >= 90000 ? "bad" : ($hot >= 80000 ? "warn" : "ok"))}]
    lappend out [dict create id temp caption TEMPERATURE value $value sub $sub reason $reason \
        spark [dict get $series temp] max 100000 level $level target sensors]
    return $out
}

# da::model::overview::top record rates ?count?
#
# Returns the rows of the COUNT processes with the most CPU (default 10).
proc da::model::overview::top {r rates {count 10}} {
    set rows [da::model::procs::rows $r $rates]
    return [dict get [da::model::procs::view $rows [list -sort cpu -count $count]] rows]
}

# da::model::overview::toolbar record source ?state?
#
# Returns {title T sub S status STATUS} for the toolbar. STATUS is live,
# paused, or lost.
proc da::model::overview::toolbar {r source {state live}} {
    set host [da::model::get $r host]
    set title [expr {[da::model::get $host name] eq "" ? "this machine" : [dict get $host name]}]
    set parts {}
    lappend parts [da::model::os_name [da::model::get $r os]]
    if {[da::model::get $host kernel] ne ""} { lappend parts [dict get $host kernel] }
    if {[da::model::get $r uptime] ne ""} { lappend parts "up [da::units::uptime [dict get $r uptime]]" }
    lappend parts "source $source"
    return [dict create title $title sub [join $parts "  ·  "] status $state]
}

# The name of an OS for a person.
proc da::model::os_name {os} {
    if {$os eq ""} { return "-" }
    return [dict get {linux Linux macos macOS windows Windows} $os]
}
