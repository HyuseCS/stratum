---
name: st-define
description: Full-lane Define phase. Grill the user, write the feature spec, clarify gaps, run the checklist, and stop at the gate "user agrees the spec".
---

# /stratum:st-define <feature description>

You are the orchestrator and you run this phase yourself: grilling needs the user.
Plugin root (`<plugin root>`) is two levels up from this skill's base directory. Use absolute paths.
In every procedure file, `<PLUGIN_ROOT>` means this plugin root.

## 0. Start

1. If `<project>/.stratum/` does not exist, stop and tell the user to run `/stratum:st-init`.
2. Read `<project>/.stratum/state.json` if it exists. Define starts a feature, so it is never out
   of order. If no description is given and state.json names a feature, redo Define on that
   feature: skip step 2 of "Steps" and revise its existing `spec.md`.
3. If `lane` is not set, it is `full`.
4. **Program.** Until this step settles the program, read no file under `specs/programs/`; listing its folder names is fine. In a redo (step 0.2), ask no program question: keep the line of the existing `spec.md` that starts with `Program: `, if it has one, and the program is the rest of that line; with no such line the feature has no program.
   Else, if the description says the feature is a phase of a program (for example "phase 1 of program parasat-rebuild"), the program is the name it gives.
   Else, if `specs/programs/` holds a folder, ask one question: is this feature part of a program, and which one? Show the folder names. A "no" means the feature has no program.
   With no folder in `specs/programs/` and no program words, ask nothing: the feature has no program and Define runs as before.
   A program name is lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`): put the description words or the answer in that form. If a `Program:` line holds a name not in that form, the feature has no program: write nothing under `specs/programs/`, read no program file, and say that the name is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`).
   If the program has no folder, make `specs/programs/<name>/decisions.md` with the line `# Program decisions: <name>`, a blank line, and the line `A line that starts with "- CHANGED by" is history: follow the decision it names.` Then show the names of the other folders in `specs/programs/`, if any, so a typo shows.
5. **Program record.** For a feature with a program, before the first grill question, read `specs/programs/<name>/decisions.md` and each `specs/programs/<name>/*-report.md`.
   Show each live `P` decision: each line that starts with `- P`. A line that starts with `- CHANGED by` is history and is not shown.
   Show each open forward item with its ID and its report: a line `- <NNN>-F<n>: <item>` under `## Forward items` of a report, whose ID no report lists under `## Closed forward items`. An ID under `## Closed forward items` that no report has changes nothing.
   With no open forward item, say "No open forward items."

## Steps

1. **Grill.** Run the `st-grill` skill on the description. One question at a time, each with
   your recommended answer. Stop when scope, users, data, privacy, and done-criteria are clear.
   For a fact a grill question or the plan needs, take a quick look first (a file or two, or a search). When it does not find the fact, run `/stratum:st-research` (Skill tool) in the background with the fact as its scope, and ask the next question that does not need the fact. When a report comes in, show a short summary of its findings before the next question. These rules replace the research rule of `st-grill`.
   When the grill needs `/stratum:st-research`, make the feature folder first: `specs/<NNN>-<short-name>`, with the next free number and the short-name rule of `<plugin root>/procedures/specify.md` steps 1 and 2, made with `mkdir -p`. Make it once per run and use it again for later research in the same run. Pass `feature <folder>`, not a path. Outside a redo, never use the feature in `.stratum/state.json` for it. In a redo (step 0.2), make no folder: pass `feature <feature_directory>` for the feature in `.stratum/state.json` that step 0.2 redoes.
   At most 3 research runs at a time: put a further scope in a queue and start it, first in, first out, when one ends. Start no scope whose questions are in the brief of research that runs, waits in the queue, or is done.
   From the time the folder exists, the grill writes its decisions to `<folder>/decisions.md`.
   For a feature with a program, a decision goes to `specs/programs/<name>/decisions.md` only when the user says it is for the program, or when you propose that and the user agrees. Every other decision goes to `<folder>/decisions.md`.
   Write a program decision as `- P<n> (<YYYY-MM-DD>): <decision>. Your words: "<quote>". Rejected: <other>.`, with `<n>` one more than the highest `P` number in that file, `CHANGES` lines counted.
   To change program decision `P<m>`, add `- P<n> (<YYYY-MM-DD>) CHANGES P<m>: <decision>. Your words: "<quote>". Rejected: <other>.`, and change the start of the `P<m>` line from `- P<m> ` to `- CHANGED by P<n>. P<m> `. Keep the rest of the `P<m>` line.
   If the grill ran research (in a redo, `<folder>` is the `<feature_directory>` that step 0.2 redoes): when the grill ends, before step 2, wait for all research that runs and show each finding that changes a grill answer or the scope. Do not start the queue: under `## Queued research` at the end of `<folder>/decisions.md`, write one line `- <short-name>: <scope and questions>` for each queued scope and each research that stopped or failed, with a short name of 2 to 4 lowercase words joined by hyphens that no file in `<folder>/research/` and no other queue line uses. Then read `<folder>/decisions.md` and show the user every line in it that this Define run did not write.
   End the grill with a last question when an offer would take effect. Offer "auto gates" when the hook has not said `Stratum: auto gates on.`, unless `risk` in `.stratum/state.json` is `high` and `.stratum/st-gates.json` does not set `risk-high` to `false`. Offer "commit auto" when `.stratum/st-grant.json` has no `"commit": "on"` and the hook has not said `Stratum: commit mode is auto.` Ask `Last question: answer "auto gates", "commit auto", "auto gates commit auto" or "no".` with only the offers that apply. With no offer, skip it. The grill and the spec gate stop under auto gates too.
2. **Specify.** Follow `<plugin root>/procedures/specify.md`. Input: the description plus a short
   summary of the grilling answers. It creates `specs/NNN-short-name/spec.md` and the
   `checklists/requirements.md` quality checklist.
   If step 1 made a feature folder, put its path in the input.
   For a feature with a program, `spec.md` gets the line `Program: <name>` after its `**Input**` line, with a blank line before it. It is the only line in `spec.md` that starts with `Program: `.
   The Stratum hook records the new folder as `feature_directory` in `.stratum/state.json`.
3. **Clarify, only if gaps remain.** If the spec still has `[NEEDS CLARIFICATION]` markers or
   failing items in `checklists/requirements.md`, follow `<plugin root>/procedures/clarify.md`.
   Otherwise skip it and say so in one line.
4. **Checklist.** Follow `<plugin root>/procedures/checklist.md`. Input: the feature's highest
   impact areas (for example privacy, access, offline, screens).

## Gate: user agrees the spec

Show the spec in short form: user stories with priority, the FRs, success criteria, and open
assumptions. Name research that stopped or failed, and the queued scopes for Plan. Ask: "Do you agree the spec?" Edit and ask again until they say yes. Do not start
`/stratum:st-plan` before that.

On yes: have `st-git` commit the spec files with exact paths.
For a feature with a program, the commit also has `specs/programs/<name>/decisions.md` when this run made or changed it.

## Always

- Never skip the commit guard. If a commit is blocked, tell the user; do not work around it.
- Push only when the user says "push".
