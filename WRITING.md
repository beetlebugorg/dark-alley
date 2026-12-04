# Writing

These rules apply to commit messages, PR bodies, code comments, and docs.

Say what changed and why. Leave out summaries of the work, reflection on it, and statements of its significance.

## Avoid these constructions

- Reversals: "Pinned, not changed." State the thing and drop the contrast.
- Dramatic negatives: "And ran nothing."
- Aphorisms and figures of speech.
- Fragments for emphasis. Write the full sentence.
- Personified subjects: "The fix buys us."
- Filler verbs: carries, takes, brings, lands, sits. Use has, is, or goes in.
- Editorial asides: "Worth noting."
- Lists of three built for rhythm.
- Human verbs for code. Code does not know, say, want, decide, or refuse. Name the mechanism.

## Voice

Use US English. Write a number of five or more digits with commas between the groups of three digits: 10,000, 37,413, 1,000,000. Do not separate the groups with spaces. Leave numbers in code, in test data, and in program output as they are. Use present tense for what the code does and past tense for what it did. Keep sentences short and active, with one idea in each. Do not use em dashes. Do not join two clauses with a semicolon for effect.

## Terms

The limit of CPU work is the compute limit, and it counts compute units. Use these two terms in code, docs, and messages. Do not call the limit a step limit or fuel, and do not call a unit a step. [Limits](https://beetlebug.org/ztcl/limits/#the-compute-limit) of ztcl defines a compute unit.

## Commit messages

Keep the subject under 72 characters. Wrap the body at 72. Give what changed and the one fact a reviewer needs. Add no attribution trailers or session links, and no references to ignored paths.

## PR bodies

Do not hard wrap. Put one paragraph on each line.

## Before you publish

Search for these strings. Justify or remove each hit: `—`, `, not `, `nothing`, `would`, `carries`, `takes`, `worth`, `which is`.

## Scope

Do what the task asks. Ask before you fix an adjacent problem.

## Claims

Write only facts that you checked. If you cannot check a fact, say so in the sentence.

## Terms of this project

Use one name for one thing:

| Name | Meaning |
|---|---|
| record | One sample of a source: a Tcl dict with the fields of `core/record.tcl`. |
| field | A top key of a record, such as `cpu` or `procs`, or a path in it, such as `units.state`. |
| missing field | A field that a source cannot read. It is absent from the record, and `missing` gives the reason in one line. |
| counter | A raw number that grows, such as CPU time in ns or bytes. A record keeps counters. |
| rate | A number per second or a percent from two records. `core/rates.tcl` makes the rates. |
| source | A namespace with `open`, `fields`, `sample`, and `close` that gives records: `fake`, `replay`, `procfs`, or `sysinfo`. |
| the seam | The line between the sources and the rest of the app: each source gives the same record. |
| trace | A file of JSON lines, one record on each line. `--record FILE` writes one, and `replay:FILE` reads one. |
| sampler | The loop that runs a source each interval: a thread in the GUI, the main thread in the CLI. |
| ring | The history of samples for pause and the timeline: 600 system samples under a cap of 16 MiB. |
| view | One of the nine screens of keys 1 to 9. |
| OS tab | View 9: the Linux, macOS, or Windows tab, for the OS of the source. |
| view model | Pure Tcl in `ui/model/` that gives the data and the behavior of one view. It calls no Tk. |
| renderer | The Tk code in `ui/tk/` that draws a view model. |
| action | A signal to a process. It needs `--actions` and a confirm. |
| gap | A missing API of ztcl or ztk, with an id from G1 to G9 and an issue. Section 11 of the spec lists them. |
| the app | Dark Alley, the program `dark-alley`. |
