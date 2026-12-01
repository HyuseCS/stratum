#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

while IFS='|' read -r id file phrase; do
  check "$id $file" 'grep -qF -- "$phrase" "$root/$file"'
done <<'ROWS'
DL1|agents/st-plan.md|Mark each task that makes a page or view the app does not have yet `[screen]` (not a new part of an existing page, not a dialog). Return each one as an open decision: its Design lane mode, A: autonomous (existing look), B: new look. Offer custom design as a third option only when `skills/st-design/SKILL.md` names a custom mode. After the answer, write the mode in the task line: `[screen: autonomous]`, `[screen: new look]` or `[screen: custom]`.
DL2|agents/st-plan.md|Mark `[P]` every task that shares no file with another task in its phase and needs no other task's result. Each `[P]` task ends with `Owns:` and the files it owns. No two `[P]` tasks in one phase own the same file. Say in Dependencies which user stories share no files: those run at the same time. Mark `[lock]` each test that cannot run at the same time as another.
DL3|procedures/tasks.md|**[P] marker**: every task that shares no file with another task in its phase and needs no other task's result. It ends with `Owns:` and the files it owns. No two `[P]` tasks in one phase own the same file.
DL4|procedures/tasks.md|**[lock] marker**: a test that cannot run at the same time as another. Build runs it through `scripts/st-lock.sh`.
DL5|procedures/tasks.md|**[screen: <mode>] marker**: a task that makes a page or view the app does not have yet, with its Design lane mode.
DL6|templates/tasks.md|- **[lock]**: Test that cannot run at the same time as another; it runs through the test lock
DL7|templates/tasks.md|- **[screen: <mode>]**: New screen; Build sends it to the Design lane in that mode
DL8|templates/tasks.md|- [P] tasks = no shared file in the phase and no other task's result; each names the files it owns (`Owns:`)
DL9|skills/st-plan/SKILL.md|that every task names its exact test command (`Test:`), that every `[P]` task names the files it owns (`Owns:`) and no two `[P]` tasks in one phase own the same file, and that every `[screen]` task has its mode.
DL10|skills/st-plan/SKILL.md|A `[screen]` task's Design lane mode is an open decision like the others: the user picks autonomous or new look, and custom design only when `skills/st-design/SKILL.md` names a custom mode.
DL18|templates/tasks.md|- **[P]**: Can run in parallel: no shared file in the phase and no other task's result; the task ends with `Owns:`
DL19|agents/st-plan.md|a task that names an operator check as a gate states the action it gates (the build or the first release)
DL20|templates/tasks.md|an operator check as a gate names its action
PG1|skills/st-define/SKILL.md|4. **Program.** Until this step settles the program, read no file under `specs/programs/`; listing its folder names is fine. In a redo (step 0.2), ask no program question: keep the line of the existing `spec.md` that starts with `Program: `, if it has one, and the program is the rest of that line; with no such line the feature has no program.
PG2|skills/st-define/SKILL.md|Else, if the description says the feature is a phase of a program (for example "phase 1 of program parasat-rebuild"), the program is the name it gives.
PG3|skills/st-define/SKILL.md|Else, if `specs/programs/` holds a folder, ask one question: is this feature part of a program, and which one? Show the folder names. A "no" means the feature has no program.
PG4|skills/st-define/SKILL.md|With no folder in `specs/programs/` and no program words, ask nothing: the feature has no program and Define runs as before.
PG5|skills/st-define/SKILL.md|A program name is lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`): put the description words or the answer in that form. If a `Program:` line holds a name not in that form, the feature has no program: write nothing under `specs/programs/`, read no program file, and say that the name is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`).
PG6|skills/st-define/SKILL.md|If the program has no folder, make `specs/programs/<name>/decisions.md` with the line `# Program decisions: <name>`, a blank line, and the line `A line that starts with "- CHANGED by" is history: follow the decision it names.` Then show the names of the other folders in `specs/programs/`, if any, so a typo shows.
PG7|skills/st-define/SKILL.md|For a feature with a program, a decision goes to `specs/programs/<name>/decisions.md` only when the user says it is for the program, or when you propose that and the user agrees. Every other decision goes to `<folder>/decisions.md`.
PG8|skills/st-define/SKILL.md|Write a program decision as `- P<n> (<YYYY-MM-DD>): <decision>. Your words: "<quote>". Rejected: <other>.`, with `<n>` one more than the highest `P` number in that file, `CHANGES` lines counted.
PG9|skills/st-define/SKILL.md|To change program decision `P<m>`, add `- P<n> (<YYYY-MM-DD>) CHANGES P<m>: <decision>. Your words: "<quote>". Rejected: <other>.`, and change the start of the `P<m>` line from `- P<m> ` to `- CHANGED by P<n>. P<m> `. Keep the rest of the `P<m>` line.
PG10|skills/st-define/SKILL.md|For a feature with a program, `spec.md` gets the line `Program: <name>` after its `**Input**` line, with a blank line before it. It is the only line in `spec.md` that starts with `Program: `.
PG11|skills/st-define/SKILL.md|For a feature with a program, the commit also has `specs/programs/<name>/decisions.md` when this run made or changed it.
PG12|skills/st-define/SKILL.md|5. **Program record.** For a feature with a program, before the first grill question, read `specs/programs/<name>/decisions.md` and each `specs/programs/<name>/*-report.md`.
PG13|skills/st-define/SKILL.md|Show each live `P` decision: each line that starts with `- P`. A line that starts with `- CHANGED by` is history and is not shown.
PG14|skills/st-define/SKILL.md|Show each open forward item with its ID and its report: a line `- <NNN>-F<n>: <item>` under `## Forward items` of a report, whose ID no report lists under `## Closed forward items`. An ID under `## Closed forward items` that no report has changes nothing.
PG15|skills/st-define/SKILL.md|With no open forward item, say "No open forward items."
PG16|skills/st-define/SKILL.md|Until this step settles the program, read no file under `specs/programs/`; listing its folder names is fine.
ROWS

while IFS='|' read -r file phrase; do
  check "Gone $file $phrase" '[ -f "$root/$file" ] && ! grep -qF -- "$phrase" "$root/$file"'
done <<'ROWS'
agents/st-plan.md|Mark tasks that touch no common file `[P]`.
procedures/tasks.md|**[P] marker**: Include ONLY if task is parallelizable
templates/tasks.md|- [P] tasks = different files, no dependencies
templates/tasks.md|Can run in parallel (different files, no dependencies)
ROWS

exit $fail
