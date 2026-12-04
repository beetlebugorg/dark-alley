# What this shows: screenshots of each view with no display: ztk::snapshot, base64, and a binary file.
# APIs: ztk::snapshot, binary decode base64, open -translation binary, update.
# Platforms: each with ztk; the docs workflow runs it on Linux.
# SPDX-License-Identifier: MIT

# The screenshots of the docs (docs/dev/spec.md, sections 6 and 12,
# item 40): each view and the OS tab, in light and dark, at 1280 x 800,
# from the made-up source with a frozen clock. One run of ztk makes the
# pictures of one OS in one theme:
#
#   for os in linux macos windows; do
#       for theme in light dark; do
#           ztk --headless --scale 2 main.tcl --source fake:$os --theme $theme \
#               --freeze 30 --test tools/shots.tcl
#       done
#   done
#
# Each run starts in its theme. In ztk 1.0.0-beta.8 a button keeps the
# colors of the theme it was made in (ztk#938), so a switch of the theme
# in one run gives buttons of the wrong colors.
#
# The pictures go to build/shots/OS-VIEW-THEME.png, and three more show
# the detail pane, the palette, and the state lost. They stay out of git.

namespace eval da::shots {
    variable dir [file join $::da::root build shots]
}

proc da::shots::save {name} {
    variable dir
    update
    set png [binary decode base64 [ztk::snapshot .]]
    set f [open [file join $dir $name.png] wb]
    puts -nonewline $f $png
    close $f
    puts "build/shots/$name.png"
}

proc da::shots::run {} {
    variable dir
    file mkdir $dir
    set os $::da::ui::os
    set theme [da::tk::theme::scheme]
    foreach v [da::model::session::views] {
        da::ui::intent view $v
        da::ui::Render
        save $os-$v-$theme
    }
    # The detail pane of the process with the most CPU, and its cgroup.
    da::ui::intent view procs
    da::ui::Render
    set key [lindex $::da::tk::views::procs::keys 0]
    set name [dict get [lindex [da::model::procs::view [da::model::procs::rows {*}[da::ring::at $::da::ui::ring 0]] {-count 1}] 1 0] name]
    da::ui::intent drill $key $name
    da::ui::intent part [expr {$os eq "linux" ? "cgroup" : "threads"}]
    da::ui::Render
    save $os-detail-$theme
    da::ui::intent up
    da::ui::intent up
    da::ui::intent view overview
    da::ui::Render
    da::tk::palette::open "brow"
    save $os-palette-$theme
    da::tk::palette::close
    set ::da::ui::lost "the source closed: a picture of the state"
    da::ui::Render
    save $os-lost-$theme
    exit 0
}

after 200 da::shots::run
