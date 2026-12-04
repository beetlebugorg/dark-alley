#!/bin/sh
# What this shows: the release files of one target from one project: the CLI of ztcl build and the GUI of ztk bundle.
# APIs: ztcl build, ztk bundle (-o, --target, --icon, --allow, --desktop), tools/icon.tcl.
# Platforms: each. A target builds on its own OS: Linux and wasm on Linux, macOS on the Mac, Windows on Windows.
# SPDX-License-Identifier: MIT
#
# Usage: tools/bundle.sh TARGET VERSION [OUT]
#        tools/bundle.sh wasm
#
# TARGET is x86_64-linux, aarch64-linux, x86_64-macos, aarch64-macos, or
# x86_64-windows, and it must be the target of this machine. OUT is dist
# by default. The files (docs/dev/spec.md, section 8, ticket 49):
#
#   Linux    dark-alley-VERSION-TARGET.tar.gz: dark-alley (the CLI),
#            dark-alley-gui (the GUI), with its .desktop file and icon
#   macOS    dark-alley-VERSION-TARGET.tar.gz: dark-alley (the CLI)
#            dark-alley-VERSION-TARGET-app.tar.gz: Dark Alley.app
#   Windows  dark-alley-VERSION-TARGET.zip: dark-alley.exe (the GUI, with
#            no console window), dark-alley-cli.exe (the CLI)
#
# Each archive has README.md and LICENSE too. `wasm` writes
# build/web/dark-alley.wasm and build/web/fonts/, the GUI of docs/try.md
# with the fake source of web.tcl. It needs the ztk.wasm of `zig build
# wasm` of ztk: the path in ZTK_WASM, or web/ztk.wasm next to the ztk
# program. The release of ztk 1.0.0-beta.8 has no ztk.wasm (ztk#760). The GUI has
# the capabilities of ztcl.project.
set -eu
cd "$(dirname "$0")/.."

usage() {
    echo "usage: tools/bundle.sh TARGET VERSION [OUT] | tools/bundle.sh wasm" >&2
    exit 2
}

[ $# -ge 1 ] || usage
target=$1
files="core cli ui assets"
allow=$(sed -n 's/^allow *{\(.*\)}/\1/p' ztcl.project | tr ' ' ,)
[ -n "$allow" ] || { echo "bundle.sh: no allow line in ztcl.project" >&2; exit 1; }

if [ "$target" = wasm ]; then
    runner=${ZTK_WASM:-$(dirname "$(command -v ztk)")/../web/ztk.wasm}
    if [ ! -f "$runner" ]; then
        echo "bundle.sh: no ztk.wasm at $runner: build it with zig build wasm of ztk, and set ZTK_WASM" >&2
        exit 1
    fi
    mkdir -p build/web
    ztk bundle -o build/web/dark-alley.wasm --target wasm --runner "$runner" --allow "$allow" \
        web.tcl main.tcl $files
    echo "bundle.sh: wrote build/web/dark-alley.wasm"
    exit 0
fi

[ $# -ge 2 ] || usage
version=$2
out=${3:-dist}
case "$target" in
    x86_64-linux|aarch64-linux|x86_64-macos|aarch64-macos|x86_64-windows) ;;
    *) echo "bundle.sh: bad target \"$target\": use x86_64-linux, aarch64-linux, x86_64-macos, aarch64-macos, x86_64-windows, or wasm" >&2; exit 2 ;;
esac
case "$version" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) echo "bundle.sh: bad version \"$version\": use X.Y.Z" >&2; exit 2 ;;
esac

name=dark-alley-$version-$target
stage=build/stage/$name
rm -rf "$stage"
mkdir -p "$stage" "$out"
out=$(cd "$out" && pwd)
cp README.md LICENSE "$stage/"

# The icon of 1024 pixels, and of 256 for Windows.
ztk --headless --scale 1 --exit-after-frames 2 tools/icon.tcl
# The CLI, with the capabilities of the project.
ztcl build

case "$target" in
    *-linux)
        cp build/dark-alley "$stage/dark-alley"
        ztk bundle -o "$stage/dark-alley-gui" --name dark-alley-gui --version "$version" \
            --icon build/icon.png --allow "$allow" --desktop main.tcl $files
        tar -C build/stage -czf "$out/$name.tar.gz" "$name"
        echo "bundle.sh: wrote $out/$name.tar.gz"
        ;;
    *-macos)
        cp build/dark-alley "$stage/dark-alley"
        tar -C build/stage -czf "$out/$name.tar.gz" "$name"
        echo "bundle.sh: wrote $out/$name.tar.gz"
        app=build/stage/$name-app
        rm -rf "$app"
        mkdir -p "$app"
        ztk bundle -o "$app/Dark Alley.app" --target "$target" --name "Dark Alley" \
            --id org.beetlebug.dark-alley --version "$version" \
            --icon build/icon.png --allow "$allow" main.tcl $files
        cp README.md LICENSE "$app/"
        tar -C build/stage -czf "$out/$name-app.tar.gz" "$name-app"
        echo "bundle.sh: wrote $out/$name-app.tar.gz"
        ;;
    *-windows)
        cp build/dark-alley.exe "$stage/dark-alley-cli.exe"
        ztk --headless --scale 1 --exit-after-frames 2 tools/icon.tcl 256
        ztk bundle -o "$stage/dark-alley.exe" --name "Dark Alley" --version "$version" \
            --icon build/icon-256.png --allow "$allow" main.tcl $files
        (
            cd build/stage
            if command -v zip >/dev/null; then
                zip -qr "$out/$name.zip" "$name"
            else
                7z a -tzip -bd "$out/$name.zip" "$name" >/dev/null
            fi
        )
        echo "bundle.sh: wrote $out/$name.zip"
        ;;
esac
