# Contract: rule text

The exact text the build writes. The new rows in `tests/test_plan_rules.sh` and `tests/test_inspect.sh` grep these strings, so copy them byte for byte. Each line in a `text` block is one line in the target file, with no wrap. Every line of the target files that this contract does not name stays as it is.

## C1. `skills/st-define/SKILL.md`, section `## 0. Start`, new steps 4 and 5

Place: right after the line `3. If `lane` is not set, it is `full`.`

Step 4 (US1):

```text
4. **Program.** Until this step settles the program, read no file under `specs/programs/`; listing its folder names is fine. In a redo (step 0.2), ask no program question: keep the line of the existing `spec.md` that starts with `Program: `, if it has one, and the program is the rest of that line; with no such line the feature has no program.
   Else, if the description says the feature is a phase of a program (for example "phase 1 of program parasat-rebuild"), the program is the name it gives.
   Else, if `specs/programs/` holds a folder, ask one question: is this feature part of a program, and which one? Show the folder names. A "no" means the feature has no program.
   With no folder in `specs/programs/` and no program words, ask nothing: the feature has no program and Define runs as before.
   A program name is lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`): put the description words or the answer in that form. If a `Program:` line holds a name not in that form, the feature has no program: write nothing under `specs/programs/`, read no program file, and say that the name is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`).
   If the program has no folder, make `specs/programs/<name>/decisions.md` with the line `# Program decisions: <name>`, a blank line, and the line `A line that starts with "- CHANGED by" is history: follow the decision it names.` Then show the names of the other folders in `specs/programs/`, if any, so a typo shows.
```

Step 5 (US4):

```text
5. **Program record.** For a feature with a program, before the first grill question, read `specs/programs/<name>/decisions.md` and each `specs/programs/<name>/*-report.md`.
   Show each live `P` decision: each line that starts with `- P`. A line that starts with `- CHANGED by` is history and is not shown.
   Show each open forward item with its ID and its report: a line `- <NNN>-F<n>: <item>` under `## Forward items` of a report, whose ID no report lists under `## Closed forward items`. An ID under `## Closed forward items` that no report has changes nothing.
   With no open forward item, say "No open forward items."
```

## C2. `skills/st-define/SKILL.md`, step 1 (Grill), program decisions (US1)

Place: right after the line `   From the time the folder exists, the grill writes its decisions to `<folder>/decisions.md`.`

```text
   For a feature with a program, a decision goes to `specs/programs/<name>/decisions.md` only when the user says it is for the program, or when you propose that and the user agrees. Every other decision goes to `<folder>/decisions.md`.
   Write a program decision as `- P<n> (<YYYY-MM-DD>): <decision>. Your words: "<quote>". Rejected: <other>.`, with `<n>` one more than the highest `P` number in that file, `CHANGES` lines counted.
   To change program decision `P<m>`, add `- P<n> (<YYYY-MM-DD>) CHANGES P<m>: <decision>. Your words: "<quote>". Rejected: <other>.`, and change the start of the `P<m>` line from `- P<m> ` to `- CHANGED by P<n>. P<m> `. Keep the rest of the `P<m>` line.
```

## C3. `skills/st-define/SKILL.md`, step 2 (Specify), the program line (US1)

Place: right after the line `   If step 1 made a feature folder, put its path in the input.`

```text
   For a feature with a program, `spec.md` gets the line `Program: <name>` after its `**Input**` line, with a blank line before it. It is the only line in `spec.md` that starts with `Program: `.
```

## C4. `skills/st-define/SKILL.md`, gate commit (US1, FR-001)

Place: right after the line `On yes: have `st-git` commit the spec files with exact paths.`

```text
For a feature with a program, the commit also has `specs/programs/<name>/decisions.md` when this run made or changed it.
```

## C5. Program line rule, in `agents/st-plan.md` and `agents/st-inspect.md` (US2)

`agents/st-plan.md` place: in `Read first:`, right after the line `- `<feature>/spec.md``.
`agents/st-inspect.md` place: in `Read:`, right after the line that starts `- `<feature>/spec.md`, `plan.md``.

The same line in both files:

```text
- `<project>/specs/programs/<name>/decisions.md`, when `<feature>/spec.md` has a line that starts with `Program: `; `<name>` is the rest of that line. If `<name>` is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`), read no program file and say so. Take the program from that line only, never from `.stratum/state.json`. With no such line, read no program file.
```

## C6. `agents/st-plan.md`, `## Rules` (US2)

Place: right after the line `- Respect the constitution and the app ordinances. A plan that breaks a rule is an open decision, not a silent choice.`

```text
- For a feature with a program, follow each live `P` decision, a line that starts with `- P`. A line that starts with `- CHANGED by P<n>` is history: follow `P<n>`, not its text. Only for a feature with a program, under `## Constitution Check` in plan.md, write one line `Program decisions followed: <P codes>`, or `Program decisions followed: none`. A plan that breaks a live `P` decision is an open decision. If the program `decisions.md` is missing, say so as a finding and go on.
```

## C7. `agents/st-inspect.md`, `## Analysis`, `Look for at least:` (US2)

Place: right after the line that starts `- Gates: a task that names an operator check as a gate`.

```text
- Program decisions: a spec, plan or task line that goes against a live `P` decision, a line that starts with `- P`. Name the `P` code and quote the line. A line that starts with `- CHANGED by P<n>` is history: check against `P<n>`, never against its old text. Each such finding needs a user decision. If the program `decisions.md` is missing, report it as a low finding; it does not stop the lane.
```

## C8. `agents/st-close.md`, new step 5 (US3)

Place: right after the step `### 4. Shortcuts` and its paragraph, before `## Never`.

```text
### 5. Program report

Only when the orchestrator tells you to write the program report and `<feature>/spec.md` has a line that starts with `Program: `; `<name>` is the rest of that line. Take the program from that line only, never from `.stratum/state.json`. With no such instruction or no such line, write no report and read no file in `specs/programs/`.
If `<name>` is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`), read no file in `specs/programs/`, write no report file, and say in your report that the name is not in that form, with the form.
If `<project>/specs/programs/<name>/` is missing, say so in your report and write no report file.
Write `<project>/specs/programs/<name>/<feature folder name>-report.md` as a whole new file, also when it exists. Change no other file in `specs/programs/`.
Its parts, in this order: `## What was built`, `## Known differences from the plan`, `## Risks left`, `## Forward items`, `## Release status`. A part with nothing says `None`.
Each forward item is one line `- <NNN>-F<n>: <item>`, with `<NNN>` the feature number and `<n>` counted from 1 in this report.
On a rerun, keep the ID of each item that was already in the old report.
An open forward item is a line under `## Forward items` of another report of the program whose ID no report lists under `## Closed forward items`. For this check, ignore this feature's own old report. When the built code closes open forward items, add `## Closed forward items` right after `## Forward items`, with one line `- <ID>` for each.
Release status: the state of the feature's branch at Close, for example "not merged, PR open".
```

In `## Report`, right after the line `- Lessons as L1, L2... each: the rule, the target file, the reason.`:

```text
- Program report: its path, or `none`.
```

## C9. `skills/st-close/SKILL.md` (US3)

Step 2. Place: right after the line `   plugin root), steps 1 to 6 only.`

```text
   Also tell it: write the program report.
```

Only this Full-lane step gives that instruction. `skills/st-fast/SKILL.md` starts the same agent without it, so a Fast change never writes the report.

Step 3. Place: right after the line `3. **Verify.** Check each drift change against the code it names.`

```text
   For a feature with a program, check that the program report has the five parts in order, then show its path.
   If st-close reports `none` for a feature with a program, show its reason.
```

Step 8. Place: right after the line `   `.stratum/lessons.md`).`

```text
   For a feature with a program, the commit also has the program report.
```
