# Changelog

## 0.1.0 (unreleased)

### Changed

- Issues with forms in place of Discussions: ISSUES.md, and the forms Bug, Idea, and Question in `.github/ISSUE_TEMPLATE/`.

- **The menu of the beetlebug projects comes from the site kit at run time:** the head loads `menu.js` from beetlebug.org/kit/, which puts the one menu of the kit in the header. The header keeps a short menu, the home link and the link of Dark Alley, for a page with no script.
- **The docs site uses the shared sizes of the beetlebug sites:** the copy of the site kit in `docs/style/` gets the size properties, and `docs/style/site.css` uses them for the side margin, the width of the text, the body text, and the headings. A click from another beetlebug site moves nothing. The colors and the fonts stay.
- **The repo front and the folder READMEs (issue #1):** AGENTS.md, WRITING.md, PROCESS.md, CONTRIBUTING.md, ISSUES.md, SECURITY.md, CHANGELOG.md, the issue forms, `.github/ISSUE_TEMPLATE/config.yml`, a README in each top folder, and the source mark `brand/mark.svg`.
- **The project and the start (issue #2):** `ztcl.project` as one app with the allow list of the CLI and the GUI until ztcl#1373 closes, and `main.tcl`, which starts the GUI when Tk is present and the CLI otherwise.
- **The core:** the record format and its JSON form, the units, rates from two records with no clock, the ring of 600 samples under a cap of 16 MiB, the process tree, the filter query, traces of JSON lines, actions behind `--actions`, and the sampler thread with a memory limit of 32 MiB.
- **The sources:** `fake` makes up a Linux, macOS, or Windows machine from a seed. `replay` reads a trace. `procfs` reads `/proc` and `/sys` on Linux with channels that stay open. `sysinfo` is a stub that names ztcl#1413 (G1).
- **The parsers of /proc and /sys:** `stat`, `meminfo`, `diskstats`, `net/dev`, PSI, hwmon, thermal, the battery, RAPL, DRM cards, DRM fdinfo, and the cgroup v2 tree with containers and units.
- **The CLI:** `--once`, `--count N`, `--json`, `--sort`, `--rows`, `--filter`, `--record`, the command `fields`, and the command `signal` behind `--actions`.
- **The GUI:** the window, the summary tiles, the nine views with the keys 1 to 9, the OS tabs of Linux, macOS, and Windows, the drill-down with a breadcrumb, the palette, pause and the timeline, the confirm dialog, the designed states, and light, dark, and Auto.
- **The docs site:** the start pages, the tutorial, the guides, the platform pages, and the reference of the CLI, the record, and the files.
- **CI and the release:** `ci.yml`, `docs.yml`, `release.yml`, and the hand checks of `docs/dev/release-checks.md`.

What does not work yet, and the gap of each: disk space (ztcl#1413, G1), macOS (ztcl#1414, G2), Windows (ztcl#1415, G3), NVIDIA (ztcl#1416, G4), the state of systemd units (ztcl#1417, G5), and a signal on a real source (ztcl#1418, G6).
