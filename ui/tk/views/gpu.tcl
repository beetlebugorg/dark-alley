# What this shows: the GPU view: a card for each GPU with its stats, engines, and processes.
# APIs: frame, label, canvas, ui/tk/charts.tcl meter and lines.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The GPU view (docs/dev/spec.md, sections 3.5, view 7, and 12, item 32).
#
# Each GPU has a card: busy, memory, temperature, and power, each with
# the dash and the reason when the source cannot read it, a meter for
# each engine, and the processes that use the GPU.

namespace eval da::tk::views::gpu {
    namespace export build render
}

proc da::tk::views::gpu::build {path} {
    da::tk::w frame $path screen
    da::tk::w frame $path.chart card
    da::tk::L $path.chart.t section "BUSY, FIRST GPU, LAST 60 SAMPLES"
    da::tk::w canvas $path.chart.c spark -height 60 -width 300 -highlightthickness 0 -borderwidth 0
    da::tk::w frame $path.cards col
}

proc da::tk::views::gpu::Card {c} {
    da::tk::w frame $c card
    da::tk::w frame $c.h row
    da::tk::L $c.h.n h2 ""
    da::tk::L $c.h.v kind ""
    da::tk::w frame $c.stats stats
    da::tk::L $c.et section "ENGINES"
    da::tk::w frame $c.eng col
    da::tk::L $c.pt section "PROCESSES"
    da::tk::w frame $c.procs col
    da::tk::L $c.none reason ""
}

proc da::tk::views::gpu::Engine {e} {
    da::tk::w frame $e row
    da::tk::L $e.n mono "" -width 14
    da::tk::w canvas $e.m spark -width 160 -height 10 -highlightthickness 0 -borderwidth 0
    da::tk::L $e.v num "" -width 6 -anchor e
}

proc da::tk::views::gpu::Proc {p} {
    da::tk::w frame $p tr
    da::tk::L $p.pid num "" -width 7 -anchor e
    da::tk::L $p.name mono "" -width 22
    da::tk::L $p.pct num "" -width 6 -anchor e
    da::tk::L $p.mem {num muted} "" -width 10 -anchor e
}

proc da::tk::views::gpu::render {path ctx} {
    set r [dict get $ctx record]
    da::tk::chart::lines $path.chart.c [list [list s4 [dict get $ctx series gpu] "" 1]] -max 100 -legend 0 \
        -fmt {apply {v {format %.0f%% $v}}}
    set gpus [da::model::gpu::gpus $r [dict get $ctx rates]]
    if {![llength $gpus]} {
        da::tk::reason_card $path.none "NO GPU" [da::model::gpu::none $r]
    } elseif {[winfo exists $path.none]} {
        destroy $path.none
    }
    foreach c [da::tk::pool $path.cards g [llength $gpus] da::tk::views::gpu::Card] g $gpus {
        $c.h.n configure -text "[dict get $g id]  [dict get $g name]"
        $c.h.v configure -text [dict get $g vendor]
        da::tk::stats $c.stats [dict get $g stats]
        set engines [dict get $g engines]
        foreach e [da::tk::pool $c.eng e [llength $engines] da::tk::views::gpu::Engine] x $engines {
            $e.n configure -text [dict get $x name]
            $e.v configure -text [dict get $x text]
            set p [dict get $x pct]
            da::tk::chart::meter $e.m [expr {$p eq "" ? 0 : $p / 100.0}]
        }
        set procs [lrange [dict get $g procs] 0 9]
        foreach p [da::tk::pool $c.procs p [llength $procs] da::tk::views::gpu::Proc] x $procs {
            foreach k {pid name mem} { $p.$k configure -text [dict get $x $k] }
            $p.pct configure -text [dict get $x text]
        }
        $c.none configure -text [expr {[llength $procs] ? "" : "No process uses this GPU in this sample, or the source cannot read the use of each process."}]
    }
}
