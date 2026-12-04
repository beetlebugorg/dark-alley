# Development process

Dark Alley has the work model of ztcl: one owner, one coordinator, and workers. Each of them but the owner is an AI session. [PROCESS.md of ztcl](https://github.com/beetlebugorg/ztcl/blob/main/PROCESS.md) has the roles, the pace, and the loop of test and merge. This page gives what differs for Dark Alley.

## The owner

The owner sets the goals and the order of the work, and makes each decision that changes the design, the safety rules, the capabilities, or the public text of the project. The decisions are in section 13 of [the spec](docs/dev/spec.md).

## The tickets

The 52 rows of section 12 of the spec are the issues of milestone v0.1.0, in order. A worker does one row, makes one branch, and opens one pull request that names the issue. The row gives the files, the check, and the tickets that come first. A row with the label `machine: Linux`, `machine: Mac`, or `machine: Windows` needs that machine.

## The gaps

A number that needs a new API of ztcl or ztk is a gap. Section 11 of the spec lists the gaps G1 to G9 and their issues in the repositories of ztcl and ztk. A ticket that waits on a gap ships the stub and the reason that the app shows. The real path comes when the gap closes.

## The gate

Before each merge, the coordinator runs the gate on a tree with the open pull requests that are ready:

1. `ztcl test`.
2. `tools/test.sh`.
3. The check of the row of the issue, such as `tools/help.sh build/dark-alley` or a headless Tk test.
4. From ticket 42 on: the CI workflow on the pull request.
5. From ticket 43 on: `flight-manual build -strict` for each change of the docs.

A check that CI runs is also in the gate. The coordinator states in the pull request what ran and what did not run, for example "No Mac ran here."

## The merge

The coordinator reviews the diff, tests it, and merges by rebase. The merge deletes the branch. A worker does not merge and does not close an issue.

## Releases

A release has a tag `vX.Y.Z`, the notes from CHANGELOG.md, and the assets of section 8 of the spec. The coordinator makes the release when the owner asks. The hand checks of [docs/dev/release-checks.md](docs/dev/release-checks.md) run at each release, on Linux, on a Mac, and on Windows.
