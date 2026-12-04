# Contributing

A contribution to Dark Alley starts in GitHub Discussions.

1. Start a [Discussion](https://github.com/beetlebugorg/dark-alley/discussions). For a bug, give the steps, what Dark Alley does, and what you expect. For an idea, give the use that you have for it. [DISCUSSIONS.md](DISCUSSIONS.md) has the facts that each kind of discussion must give.
2. A maintainer reads the Discussion and asks questions there. When the work is clear, the maintainer makes an issue from it.
3. An AI agent of the project does the work of the issue: the code, the tests, the docs, and the pull request. A maintainer reviews the pull request and merges it.

Do not open an issue or a pull request yourself. A Discussion is the start of each change, so that the maintainer and you agree on the work before the agent starts it.

Report a security problem in private, as [SECURITY.md](SECURITY.md) says. Do not use a Discussion for it.

## Rules for the work

These rules are for the agents and the maintainers.

1. Read [WRITING.md](WRITING.md) and [AGENTS.md](AGENTS.md).
2. Run the tests of the files that you change, and `ztcl test` before the commit. Each test must pass.
3. Use made-up names in tests and fixtures. Put no trace of a real machine in git: it has the process names of a person.
4. Put no binary file and no generated file in git.
5. Open a PR that names its issue. PRs merge by rebase.

Text and files that you post in a Discussion can go into the project under the MIT license. Do not post code copied from a project with a copyleft license.
