# Install

Dark Alley is a ztcl project with no build step of its own. You need the programs `ztcl` and `ztk` and a clone of the repository.

## Get ztcl and ztk

Use ztcl 1.0.0-beta.8 and ztk 1.0.0-beta.8, or later. Each release of [ztcl](https://github.com/beetlebugorg/ztcl/releases) and [ztk](https://github.com/beetlebugorg/ztk/releases) has an archive for Linux (x86-64 and arm64), macOS (x86-64 and arm64), and Windows (x86-64), and a file `SHA256SUMS` with the checksum of each archive. On Linux x86-64:

```sh
v=1.0.0-beta.8
curl -LO https://github.com/beetlebugorg/ztcl/releases/download/v$v/ztcl-$v-x86_64-linux-musl.tar.gz
curl -L -o SHA256SUMS https://github.com/beetlebugorg/ztcl/releases/download/v$v/SHA256SUMS
grep " ztcl-$v-x86_64-linux-musl.tar.gz\$" SHA256SUMS | sha256sum -c
tar -xzf ztcl-$v-x86_64-linux-musl.tar.gz
```

The check prints `ztcl-1.0.0-beta.8-x86_64-linux-musl.tar.gz: OK`. Get ztk the same way, with `ztk` in place of `ztcl`. Put the folders `ztcl-1.0.0-beta.8-x86_64-linux-musl` and `ztk-1.0.0-beta.8-x86_64-linux-musl` on your PATH, then check the versions:

```sh
ztcl version
ztk version
```

```text
ztcl 1.0.0-beta.8 (9.1.0) x86_64-linux-musl fast 5945090
ztk 1.0.0-beta.8 (9.1.0) x86_64-linux-musl fast e9441ff
```

## Clone

```sh
git clone https://github.com/beetlebugorg/dark-alley
cd dark-alley
```

## Run the CLI

`ztcl run` runs the project of the current folder with the capabilities of `ztcl.project`. With no terminal for a question, give the capabilities with `--allow`. The words after the flags go to the app:

```sh
ztcl run --allow clock,channels,file,event,thread --once
```

On Linux, the CLI reads `/proc` and `/sys` and prints one sample. On macOS and Windows, use `--source fake` or `--source replay:FILE`: [the platform pages](platforms/linux.md) give the reason.

The same run with `ztcl --tclsh` names each capability that the CLI uses:

```sh
ztcl --allow file,channels,clock,event --tclsh main.tcl --source fake:linux --once
```

## Run the GUI

`ztk` runs `main.tcl`, and `main.tcl` starts the GUI when Tk is present. ztk gives `file`, `channels`, and `clock` with no flag. The sampler thread needs `thread`, and the interval needs `event`:

```sh
ztk --allow thread,event main.tcl
```

To draw the GUI with no window, as the tests and the screenshots do, use `--headless`. `--freeze 8` reads 8 samples at the start with no thread, then stops the sampler:

```sh
ztk --headless --scale 1 --exit-after-frames 3 --screenshot procs.png main.tcl --source fake:linux --freeze 8 --view procs
```

The command prints `frames: 3` and writes `procs.png`.

`ztk run` reads `ztcl.project` and runs the same GUI with the capabilities of the project:

```sh
ztk run
```

## Build one program

`ztcl build` makes `build/dark-alley` from `ztcl.project`, with the capabilities of the project. The program is the CLI:

```sh
ztcl build
build/dark-alley --source fake:linux --once
```

## Run the tests

```sh
ztcl test
tools/test.sh
```

`ztcl test` runs the tests with no capability, and a test that needs one skips. `tools/test.sh` runs them again with capabilities, and runs the Tk UI tests when `ztk` is on the PATH.
