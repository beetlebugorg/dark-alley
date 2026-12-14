# Contributing

<!-- shared: start -->
A contribution to Dark Alley starts with an issue of a form.

1. Open an [issue](https://github.com/beetlebugorg/dark-alley/issues/new/choose) with the form **Bug**, **Idea**, or **Question**. For a bug, give the facts that [ISSUES.md](https://github.com/beetlebugorg/dark-alley/blob/main/ISSUES.md) asks for, with the smallest input that shows the fault. For an idea, give the use that you have for it.
2. A maintainer reads the issue and asks questions there. When the work is clear, the owner approves it and the issue goes into a milestone.
3. An AI agent of the project does the work of the issue: the code, the tests, and the pull request. A maintainer reviews the pull request and merges it.

Do not open a pull request yourself. An issue is the start of each change, so that the maintainer and you agree on the work before the agent starts it.

Report a security problem in private, as [SECURITY.md](SECURITY.md) says. Do not file a public issue for it.

Text and scripts that you post in an issue can go into the project under the MIT license. Do not post code copied from a project with a copyleft license.
<!-- shared: end -->

## Rules for the work

These rules are for the agents and the maintainers.

1. Read [WRITING.md](WRITING.md) and [AGENTS.md](AGENTS.md).
2. Run the tests of the files that you change, and `ztcl test` before the commit. Each test must pass.
3. Use made-up names in tests and fixtures. Put no trace of a real machine in git: it has the process names of a person.
4. Put no binary file and no generated file in git.
5. Open a PR that names its issue. PRs merge by rebase.
