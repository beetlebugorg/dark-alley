# What this shows: a parser of a graphics card of /sys/class/drm.
# APIs: Tcl core only: dict, split, string, expr. No Tk, no clock, no file,
#   no random.
# Platforms: Linux. A caller gives the text of each file.
# SPDX-License-Identifier: MIT

# The parser of a card of /sys/class/drm (docs/dev/spec.md, sections 2.2
# and 12, item 10).
#
# An AMD card gives gpu_busy_percent, mem_info_vram_used, and
# mem_info_vram_total in its device folder, and a temperature and a power
# in the hwmon folder of the device. An Intel card gives none of these in
# sysfs, so its busy time comes from DRM fdinfo (core/procfs/fdinfo.tcl).
# An NVIDIA card needs NVML (ztcl#1416, G4).

namespace eval da::procfs::drm {
    # The PCI vendor ids.
    variable vendors {0x1002 amd 0x8086 intel 0x10de nvidia}

    namespace export card uevent
}

# da::procfs::drm::uevent text
#
# Returns the dict {KEY VALUE ...} of the text of a uevent file, such as
# {DRIVER amdgpu PCI_SLOT_NAME 0000:03:00.0}.
proc da::procfs::drm::uevent {text} {
    set out [dict create]
    foreach line [split $text \n] {
        set i [string first = $line]
        if {$i > 0} {
            dict set out [string range $line 0 $i-1] [string range $line $i+1 end]
        }
    }
    return $out
}

# da::procfs::drm::card device hwmon
#
# Returns {name vendor pdev busy_pct mem_used mem_total temp_mc power_mw}
# of one card. DEVICE is the dict {FILE TEXT ...} of the device folder,
# with the files vendor, device, uevent, gpu_busy_percent,
# mem_info_vram_used, and mem_info_vram_total. HWMON is the dict of the
# hwmon folder of the device. A key with no file is absent.
proc da::procfs::drm::card {device hwmon} {
    variable vendors
    set f [dict create]
    dict for {k v} $device { dict set f $k [string trim $v] }
    set out [dict create]
    set vendor [Get $vendors [Get $f vendor] other]
    set ev [uevent [Get $f uevent]]
    set driver [Get $ev DRIVER $vendor]
    set did [Get $f device]
    if {[dict exists $f product_name] && [dict get $f product_name] ne ""} {
        dict set out name [dict get $f product_name]
    } else {
        dict set out name [string trim "$driver $did"]
    }
    dict set out vendor $vendor
    if {[dict exists $ev PCI_SLOT_NAME]} {
        dict set out pdev [dict get $ev PCI_SLOT_NAME]
    }
    foreach {key file} {busy_pct gpu_busy_percent mem_used mem_info_vram_used mem_total mem_info_vram_total} {
        if {[dict exists $f $file] && [string is entier -strict [dict get $f $file]]} {
            dict set out $key [dict get $f $file]
        }
    }
    if {[string is entier -strict [string trim [Get $hwmon temp1_input]]]} {
        dict set out temp_mc [string trim [dict get $hwmon temp1_input]]
    }
    foreach file {power1_average power1_input} {
        if {[string is entier -strict [string trim [Get $hwmon $file]]]} {
            dict set out power_mw [expr {[string trim [dict get $hwmon $file]] / 1000}]
            break
        }
    }
    return $out
}

# A value of a dict, or the default. An expr with ?: turns the text "0x1002"
# into the number 4098, so the code uses no expr for text.
proc da::procfs::drm::Get {d key {default ""}} {
    if {[dict exists $d $key]} { return [dict get $d $key] }
    return $default
}
