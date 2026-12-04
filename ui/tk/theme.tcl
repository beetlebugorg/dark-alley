# What this shows: dark and light from the tokens of one stylesheet, with Auto from the system.
# APIs: ztk::style load, add, remove, and scheme; the event <<SchemeChanged>>; regexp.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The theme and the tokens (docs/dev/spec.md, sections 3.5 and 12, item 25).
#
# assets/app.css has two :root blocks of tokens: the light set, and the
# dark set in the media query of the dark scheme. `load` reads both sets.
# The charts of ui/tk/charts.tcl draw on canvases, so they get the colors
# of the scheme from `tokens`. A theme of Light or Dark adds the :root
# block of that scheme again as the last stylesheet, so it wins over the
# media query. Auto removes that stylesheet and follows the system.

namespace eval da::tk::theme {
    variable tokens
    variable text
    variable forced ""
    variable theme auto

    namespace export load css apply scheme tokens current
}

# da::tk::theme::css path
#
# Returns the light and the dark tokens of a stylesheet text: {light
# DICT dark DICT}, and stores the text of each :root block.
proc da::tk::theme::css {css} {
    variable tokens
    variable text
    set i [string first ":root \{" $css]
    set light [string range $css [string first "\{" $css $i]+1 [string first "\}" $css $i]-1]
    set m [string first "prefers-color-scheme: dark" $css]
    set j [string first ":root \{" $css $m]
    set dark [string range $css [string first "\{" $css $j]+1 [string first "\}" $css $j]-1]
    set out {}
    foreach scheme {light dark} {
        set d {}
        foreach {- k v} [regexp -all -inline -- {--([a-z0-9-]+):\s*([^;]+);} [set $scheme]] {
            dict set d $k [string trim $v]
        }
        set tokens($scheme) $d
        set text($scheme) [set $scheme]
        dict set out $scheme $d
    }
    return $out
}

# da::tk::theme::load path
#
# Loads the stylesheet into ztk and reads its tokens. The web build gives
# the text of the stylesheet in ::da_app_css, because a page has no file.
proc da::tk::theme::load {path} {
    if {[info exists ::da_app_css]} {
        set css $::da_app_css
        ztk::style add $css
    } else {
        # `ztk::style load` reads only a file of the style folder, and the
        # files of a bundle are in //zipfs:/app. So the text goes in.
        set f [open $path r]
        chan configure $f -encoding utf-8
        set css [read $f]
        close $f
        ztk::style add $css
    }
    css $css
    return
}

# da::tk::theme::scheme
#
# Returns the scheme on the screen: light or dark.
proc da::tk::theme::scheme {} {
    variable theme
    if {$theme eq "auto"} {
        set s [ztk::style scheme]
        return [expr {$s eq "dark" ? "dark" : "light"}]
    }
    return $theme
}

# da::tk::theme::current
#
# Returns the theme: auto, light, or dark.
proc da::tk::theme::current {} {
    variable theme
    return $theme
}

# da::tk::theme::tokens
#
# Returns the tokens of the scheme on the screen.
proc da::tk::theme::tokens {} {
    variable tokens
    return $tokens([scheme])
}

# da::tk::theme::apply theme
#
# Sets the theme: auto, light, or dark. Returns the scheme on the screen.
proc da::tk::theme::apply {name} {
    variable forced
    variable theme
    variable text
    if {$name ni {auto light dark}} {
        error "da::tk::theme: the theme is auto, light, or dark"
    }
    set theme $name
    if {$forced ne ""} {
        ztk::style remove $forced
        set forced ""
    }
    if {$name ne "auto"} {
        set forced [ztk::style add ":root \{$text($name)\}"]
    }
    da::tk::chart::palette [tokens]
    return [scheme]
}

