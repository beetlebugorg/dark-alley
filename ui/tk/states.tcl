# What this shows: the designed states: empty, paused, source lost, and a field with a reason.
# APIs: place over a frame, raise, ztk::class.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The designed states (docs/dev/spec.md, sections 3.5 and 12, item 37).
#
# The states of the mock-up stay. "Waiting" shows a card over the content
# until the first sample with rates. "Source lost" shows a card over the
# content with the reason of the source, and the view keeps the last
# data. "Paused" is the pill of the toolbar and of the timeline. A field
# with a reason is the dash of each view with the line of the reason.

namespace eval da::tk::states {
    variable shown ""
    namespace export build show
}

proc da::tk::states::build {} {
    da::tk::w frame .st_wait empty
    da::tk::L .st_wait.g emptyglyph "○"
    da::tk::L .st_wait.t h2 "Waiting for the second sample"
    da::tk::L .st_wait.h muted "A rate needs two samples. The first one is in; the next one comes after one interval."
    .st_wait.h configure -wraplength 360 -justify center

    da::tk::w frame .st_lost banner
    da::tk::w frame .st_lost.h row
    da::tk::L .st_lost.h.g {pill lost} "× Source lost"
    da::tk::L .st_lost.h.t h2 "The source gives no more samples"
    da::tk::L .st_lost.b muted ""
    .st_lost.b configure -wraplength 380 -justify left
    da::tk::L .st_lost.n faint "The view shows the last data. Step back with \[ to see the samples of the ring."
    .st_lost.n configure -wraplength 380 -justify left
}

# da::tk::states::show state ?reason?
#
# Shows the card of a state over the content: waiting, lost, or "" for none.
proc da::tk::states::show {state {reason ""}} {
    variable shown
    if {$state eq $shown && $state ne "lost"} return
    place forget .st_wait
    place forget .st_lost
    set content $::da::tk::M.content
    switch -- $state {
        waiting {
            place .st_wait -in $content -x 0 -y 0 -relwidth 1 -relheight 1
            raise .st_wait
        }
        lost {
            .st_lost.b configure -text $reason
            place .st_lost -in $content -relx 0.5 -rely 0.38 -anchor center
            raise .st_lost
        }
    }
    set shown $state
}
