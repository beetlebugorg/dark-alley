# What this shows: the keys of the window: views 1 to 9, the palette, pause, step, filter, and tree.
# APIs: bind on the toplevel with key names and modifiers, focus, winfo class.
# Platforms: each with ztk.
# SPDX-License-Identifier: MIT

# The keys (docs/dev/spec.md, sections 3.4, 3.5, and 12, item 36).
#
#   1 to 9      a view             Ctrl K     the palette
#   P, space    pause or resume    [ and ]    one sample older or newer
#   /           the filter         T          the next theme
#   t           tree mode          k          end the selected process
#   Up, Down    the selection      Return     open the selected process
#   Esc         up one level       Backspace  back
#
# A key that is text goes to an entry with the focus, so a key of the
# table does nothing while the filter has the focus, except Esc.

namespace eval da::tk::keys {
    namespace export bind_all in_entry
}

# da::tk::keys::in_entry
#
# True when an entry has the focus.
proc da::tk::keys::in_entry {} {
    set f [focus]
    expr {$f ne "" && [winfo exists $f] && [winfo class $f] in {Entry TEntry}}
}

# Runs the intent of a key.
proc da::tk::keys::Key {k} {
    if {[da::tk::palette::is_open] || [da::tk::confirm::is_open]} return
    set entry [in_entry]
    switch -- $k {
        palette { da::tk::palette::open; return }
        esc {
            if {$entry} {
                da::ui::intent clear_filter
                focus .
            } else {
                da::ui::intent up
            }
            return
        }
        down { if {!$entry} { da::ui::intent move 1 } }
        up { if {!$entry} { da::ui::intent move -1 } }
        enter { da::ui::intent open }
        back { if {!$entry} { da::ui::intent back } }
        fwd { da::ui::intent forward }
        default {
            if {$entry} return
            switch -- $k {
                pause { da::ui::intent pause }
                older { da::ui::intent step -1 }
                newer { da::ui::intent step 1 }
                filter { focus $::da::tk::M.crumbs.filter }
                theme { da::ui::intent theme }
                tree { da::ui::intent tree }
                kill { da::ui::intent kill TERM }
                default {
                    if {[string is digit -strict $k]} {
                        da::ui::intent view [da::model::session::view_of_key $k]
                    }
                }
            }
        }
    }
}

# da::tk::keys::bind_all
proc da::tk::keys::bind_all {} {
    bind . <Control-k> { da::tk::keys::Key palette; break }
    catch { bind . <Command-k> { da::tk::keys::Key palette; break } }
    foreach {seq k} {
        <Down> down <Up> up <Return> enter <Escape> esc <BackSpace> back
        <Alt-Left> back <Alt-Right> fwd
        <Key-p> pause <Key-P> pause <space> pause <bracketleft> older <bracketright> newer
        <slash> filter <Key-T> theme <Key-t> tree <Key-k> kill
        <Key-1> 1 <Key-2> 2 <Key-3> 3 <Key-4> 4 <Key-5> 5 <Key-6> 6 <Key-7> 7 <Key-8> 8 <Key-9> 9
    } {
        bind . $seq [list da::tk::keys::Key $k]
    }
}
