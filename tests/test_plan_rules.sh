#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

while IFS='|' read -r id file phrase; do
  check "$id $file" 'has "$root/$file" "$phrase"'
done <<'ROWS'
DL1|agents/st-plan.md|does not have yet `[screen]`
DL2|agents/st-plan.md|Mark `[P]` every task that
DL2|agents/st-plan.md|shares no file
DL2|agents/st-plan.md|needs no other task's result.
DL3|procedures/tasks.md|shares no file with another
DL4|procedures/tasks.md|runs it through `scripts/st-lock.sh`.
DL5|procedures/tasks.md|**[screen: <mode>] marker**: a task
DL6|templates/tasks.md|runs through the test lock
DL7|templates/tasks.md|**[screen: <mode>]**: New screen;
DL8|templates/tasks.md|files it owns (`Owns:`)
DL9|skills/st-plan/SKILL.md|its exact test command (`Test:`),
DL10|skills/st-plan/SKILL.md|mode is an open decision
DL18|templates/tasks.md|the task ends with `Owns:`
DL19|agents/st-plan.md|states the action it gates
DL20|templates/tasks.md|gate names its action
PG1|skills/st-define/SKILL.md|ask no program question:
PG2|skills/st-define/SKILL.md|feature is a phase of
PG2|skills/st-define/SKILL.md|a phase of a program
PG3|skills/st-define/SKILL.md|a folder, ask one question:
PG4|skills/st-define/SKILL.md|no program words, ask nothing:
PG5|skills/st-define/SKILL.md|A program name is lower-case
PG6|skills/st-define/SKILL.md|no folder, make `specs/programs/<name>/decisions.md`
PG7|skills/st-define/SKILL.md|decision goes to `specs/programs/<name>/decisions.md` only
PG7|skills/st-define/SKILL.md|it is for the program,
PG7|skills/st-define/SKILL.md|and the user agrees.
PG8|skills/st-define/SKILL.md|Write a program decision as
PG9|skills/st-define/SKILL.md|change program decision `P<m>`, add
PG10|skills/st-define/SKILL.md|gets the line `Program: <name>`
PG11|skills/st-define/SKILL.md|commit also has `specs/programs/<name>/decisions.md`
PG12|skills/st-define/SKILL.md|first grill question, read `specs/programs/<name>/decisions.md`
PG12b|skills/st-define/SKILL.md|`specs/programs/<name>/*-report.md`
PG13|skills/st-define/SKILL.md|Show each live `P` decision:
PG14|skills/st-define/SKILL.md|Show each open forward item
PG15|skills/st-define/SKILL.md|say "No open forward items."
PG16|skills/st-define/SKILL.md|read no file under `specs/programs/`;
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
