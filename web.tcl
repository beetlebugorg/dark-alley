# What this shows: a second entry file that sets the arguments of the web build, which has no command line.
# APIs: set argv, info script, source.
# Platforms: Web (ztk --target wasm).
# SPDX-License-Identifier: MIT

# The web build of docs/try.md (docs/dev/spec.md, section 9). A page has
# no /proc and no command line, so the build starts the GUI with the
# made-up source of Linux. tools/bundle.sh wasm uses this file as main.

set argv {--source fake:linux}
set argc [llength $argv]
source [file join [file dirname [info script]] main.tcl]
