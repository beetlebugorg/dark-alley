# What this shows: an SVG drawn by a photo image and saved as a PNG with no display.
# APIs: image create photo -format svg, label -image, wm geometry, ztk::snapshot, binary decode base64.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# Makes build/icon.png, the icon of 1024 x 1024 pixels of the bundles,
# from brand/mark.svg (docs/dev/spec.md, ticket 41). The mark is drawn on
# the paper color of the light theme, because the doorway of the mark is
# a hole that shows the background. The PNG is not in git.
#
# The PNG comes from ztk::snapshot of a window, because `photo data` and
# `photo write` fail in ztk 1.0.0-beta.8 (ztk#752).
#
#   ztk --headless --scale 1 --exit-after-frames 2 tools/icon.tcl [SIZE]
#
# SIZE is the side in pixels, 1024 by default. Another size writes
# build/icon-SIZE.png: the icon of a Windows program is 256 pixels or
# less. The program exits with 1 when the PNG has another size.

namespace eval icon {
    variable root [file dirname [file dirname [info script]]]
    variable paper #f8f4ea
}

# icon::svg
#
# Returns the text of brand/mark.svg.
proc icon::svg {} {
    variable root
    set ch [open [file join $root brand mark.svg] r]
    chan configure $ch -encoding utf-8
    set text [read $ch]
    close $ch
    return $text
}

# icon::png size
#
# Returns the bytes of a PNG of the mark, SIZE pixels on each side.
proc icon::png {size} {
    variable paper
    set img [image create photo -data [svg] -format [list svg -scaletoheight $size]]
    . configure -background $paper -borderwidth 0 -highlightthickness 0
    label .mark -image $img -background $paper -borderwidth 0 -highlightthickness 0 -padx 0 -pady 0
    place .mark -x 0 -y 0 -width $size -height $size
    wm geometry . ${size}x$size
    update
    return [binary decode base64 [ztk::snapshot .]]
}

# icon::size bytes
#
# Returns {WIDTH HEIGHT} from the IHDR chunk of a PNG.
proc icon::size {bytes} {
    binary scan $bytes @16IuIu w h
    return [list $w $h]
}

proc icon::main {argv} {
    variable root
    set size [expr {[llength $argv] ? [lindex $argv 0] : 1024}]
    if {![string is integer -strict $size] || $size < 16 || $size > 1024} {
        puts stderr "icon: bad size \"$size\": use 16 to 1024"
        return 2
    }
    set bytes [png $size]
    if {[size $bytes] ne [list $size $size]} {
        puts stderr "icon: the PNG is [join [size $bytes] x], and the size must be ${size}x$size"
        return 1
    }
    set name [expr {$size == 1024 ? "icon.png" : "icon-$size.png"}]
    file mkdir [file join $root build]
    set ch [open [file join $root build $name] wb]
    puts -nonewline $ch $bytes
    close $ch
    puts "icon: wrote build/$name, ${size}x$size"
    return 0
}

exit [icon::main $argv]
