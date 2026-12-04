# 4. A view model and an OS tab

A view model is pure Tcl in `ui/model/` that turns a record and its rates into the data of one view. It calls no Tk, so `ztcl` runs it, and the tests check it with no window. The Tk renderer in `ui/tk/views/` draws it. In this step you call the view models of two OS tabs, then draw the tabs with ztk.

## The view models of the OS tabs

Key 9 opens the tab of the OS of the source. `ui/model/linux.tcl` gives the Linux tab: PSI, cgroups, containers, units, and GPU use per process. `ui/model/windows.tcl` gives the Windows tab: services, GPU engines per process, and handles. The fake source fills each tab on each OS.

Save this as `ostab.tcl` in the root of the clone:

```tcl
foreach f {core/units.tcl core/record.tcl core/source/fake.tcl
           ui/model/history.tcl ui/model/linux.tcl ui/model/windows.tcl} { source $f }

proc sample {os} {
    set h [da::source::fake::open [list -os $os -seed 1]]
    set r [da::source::fake::sample $h]
    da::source::fake::close $h
    return $r
}

foreach row [dict get [da::model::linux::psi [sample linux]] rows] {
    puts [format "%-7s some %7s %7s %7s" [dict get $row name] \
        [dict get $row some10] [dict get $row some60] [dict get $row some300]]
}
foreach s [lrange [da::model::windows::services [sample windows]] 0 2] {
    puts [format "%-20s %-8s %s" [dict get $s display] [dict get $s state] [dict get $s process]]
}
```

`da::model::linux::psi` returns the rows of the pressure of the CPU, the memory, and the I/O, with the text of each average over 10 s, 60 s, and 300 s. `da::model::windows::services` returns the services with the running ones first, and the name of the process of each from the procs table.

```sh
ztcl --allow channels --tclsh ostab.tcl
```

```text
CPU     some   2.03%   1.62%   1.22%
Memory  some   0.08%   0.07%   0.05%
I/O     some   0.52%   0.42%   0.31%
Audio                running  svchost.exe
DHCP Client          running  svchost.exe
Event Log            running  svchost.exe
```

A view model gives a dash and a reason for a number that the source cannot read. On a kernel with no PSI, `psi` returns no rows and the reason of `missing`.

## Draw the tab

ztk runs `main.tcl`, and `main.tcl` starts the GUI when Tk is present. `--view os` opens the OS tab, and `--freeze 8` reads 8 samples at the start and stops the sampler, so the picture is the same at each run. `--headless` draws with no window and writes the last frame:

```sh
ztk --headless --scale 1 --exit-after-frames 3 --screenshot windows-tab.png main.tcl --source fake:windows --freeze 8 --view os
```

The command prints `frames: 3` and writes `windows-tab.png`: the Windows tab with the services in a `ttk::treeview`, the GPU engines of each process, and the handles. Run it with `fake:linux` and `fake:macos` to draw the other tabs.

The renderer of the tab is `ui/tk/views/windows.tcl`. It calls the view model, and it calls no other view file. [The files](../reference/files.md) gives the layer of each file.
