# Release checks

The checks of each release of Dark Alley, before and after the tag `vX.Y.Z`. CI runs most of the checks on each pull request. This page lists what CI runs, and the hand checks on each OS that CI cannot run. The coordinator runs them when the owner asks for a release, and writes the result of each line in the pull request of the release, with the machine.

## Before the tag

1. `version` of `ztcl.project` and `da::cli::version` of `cli/cli.tcl` are the version of the tag. The workflow `release.yml` checks the first one.
2. CHANGELOG.md has a section `## X.Y.Z` with the changes of the release. `release.yml` makes the notes of the release from it.
3. The workflow "CI" is green on main on the four runners: Linux x86-64, Linux arm64, macOS arm64, and Windows x86-64.
4. The workflow "Docs" is green on main, and the site has the API map, the screenshots, and the web build of [Try it](../try.md).
5. The pins of ztcl and ztk in `ci.yml`, `docs.yml`, and `release.yml` are the same versions.

## Linux, by hand

On a Linux machine with a desktop session:

1. `ztcl build`, then `tools/help.sh build/dark-alley` passes.
2. `build/dark-alley --once` prints the machine, with no source flag.
3. `build/dark-alley fields` lists a reason for each missing field, and the reasons match [Linux](../platforms/linux.md).
4. `ztk --allow thread,event main.tcl` opens the window. Each view of the keys 1 to 9 shows the numbers of the machine, and the OS tab is "Linux".
5. The theme button goes from Auto to Light to Dark, and the colors of each part change.
6. The performance check of section 5 of the spec on the reference machine: `tools/perf.sh` shows under 1% of one core for the app, the median over 60 s, with 2,000 processes.
7. On a machine with RAPL: the udev rule of [Linux](../platforms/linux.md#rapl-energy) gives `power.energy`, and `fields` shows no reason for it.
8. The bundle of `tools/bundle.sh x86_64-linux` starts on a machine with no ztcl and no ztk.

## macOS, by hand (ticket 51)

On a Mac with Apple silicon:

1. `ztcl --allow file,channels,clock,event --tclsh main.tcl` with no source stops with a message that names ztcl#1414 (G2), and exits with 1.
2. `ztk --allow thread,event main.tcl --source fake:macos` opens the window. The OS tab is "macOS", with thermal pressure, the P and E clusters, and the energy impact.
3. Light and dark of the system: with the theme Auto, a change of the appearance of macOS changes the colors of the window.
4. The `.app` of `dark-alley-VERSION-aarch64-macos-app.tar.gz` opens from the Finder, with the card "No source reads this machine yet" that names ztcl#1414 (G2).

## Windows, by hand (ticket 52)

On Windows x86-64:

1. `ztcl --allow file,channels,clock,event --tclsh main.tcl` with no source stops with a message that names ztcl#1415 (G3), and exits with 1.
2. `ztk --allow thread,event main.tcl --source fake:windows` opens the window. The OS tab is "Windows", with the services, the GPU engines, and the handles.
3. With `--actions`, the key `k` on a process opens the dialog "End process PID?", with the one choice "End process" and the line about the missing TERM signal of Windows. Cancel sends no signal.
4. `dark-alley.exe` of `dark-alley-VERSION-x86_64-windows.zip` starts with a double click and opens no console window.

## After the tag

1. The release has the five archives of [release.yml](https://github.com/beetlebugorg/dark-alley/blob/main/.github/workflows/release.yml) and `SHA256SUMS`.
2. `sha256sum -c SHA256SUMS` passes on the downloaded files.
3. The notes of the release are the section of the version in CHANGELOG.md.
4. CHANGELOG.md gets a new section for the next version.
