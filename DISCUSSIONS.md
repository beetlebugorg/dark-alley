# Discussions

A discussion goes into the work queue only with the approval of the owner. A discussion is a request. The owner makes it a task.

This page is for a person or an AI agent who starts a GitHub Discussion of Dark Alley to report a bug, give an idea, or ask a question.

## Before you write

- Search the Discussions and the issues first. If your topic is there, add to it, or link it from yours.
- Give each discussion one topic. Two bugs are two discussions.
- Pick the category: **Bug**, **Idea**, or **Question**. The form of each category has a field for each fact below.
- Do not report a security problem in a discussion. Report it in private, as [SECURITY.md](SECURITY.md) says.

## How to write

- Follow [WRITING.md](WRITING.md): short sentences, one fact each.
- Give facts that a reader can check: a version, a command, an output.
- Paste text as text. A picture is for a fault of a drawing or a layout only.
- Leave out private data: names of people, user names, host names, process names and command lines of your machine, paths of your home folder, tokens, and keys. Change them in the output that you paste. The output of `dark-alley` and a trace of `--record` show the processes of your machine.
- To show a fault of the numbers, use `--source fake:linux`, `fake:macos`, or `fake:windows` when the fault shows there. These sources make up each name.
- Do not post code copied from a project with a copyleft license. Text and scripts of a discussion can go into the project under the MIT license.

## A bug

The coordinator of the project must see the fault. Give:

| Field | What to give |
|---|---|
| Version | The commit of Dark Alley, the lines of `ztcl version` and `ztk version`, and the OS with its version. |
| Program | The GUI or the CLI, and the source: `auto`, `procfs`, `sysinfo`, `fake:OS`, or `replay:FILE`. |
| Steps | The commands or the actions from the start, with each flag. |
| Expected | The result that you expect, as text. |
| Got | The result that you got, as text: the output, the error message, and the exit status. |
| Fields | For a fault of a number: the output of `dark-alley fields --source S`. |

## An idea

The owner decides which ideas the project accepts. Give:

| Field | What to give |
|---|---|
| The problem | Who needs it, and what they do today in its place. Start with the problem. |
| The surface | The view, the flag, the field of the record, the API of ztk or ztcl, or the page that you propose, with one example. |
| What it must not break | The design rules of section 1 of the spec: one API for each feature, honest data, and read-only by default. Also the layers of section 3.8 and the capabilities of `ztcl.project`. |
| Size | Your guess: a small change, a new view, or a new API of ztcl. |
| Alternatives | What you tried, and why it does not solve the problem. |

A number that needs a new API of ztcl is a gap. Section 11 of the spec lists the gaps that have an issue.

## A question

Say what you read first: the README, the API map, a guide, or a platform page. Then ask the question. The answer can become a change of that page.

## What happens next

1. The coordinator reads the discussion and gives it one label: **needs-info**, **ready**, **duplicate**, or **declined**, with the reason.
2. For a discussion that is ready, the coordinator writes a summary for the queue: the scope and the checks that show the work is done.
3. The owner approves the summary or declines it. With the approval, the coordinator makes an issue and links it from the discussion.
4. An agent of the project does the work of the issue. The project gives no dates.
