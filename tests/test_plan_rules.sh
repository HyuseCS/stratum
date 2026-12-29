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
DL1|agents/st-plan.md|not a dialog).
DL1|agents/st-plan.md|After the answer, write
DL1|agents/st-plan.md|Return each one as
DL1|agents/st-plan.md|third option only when
DL2|agents/st-plan.md|Mark `[P]` every task that
DL2|agents/st-plan.md|shares no file
DL2|agents/st-plan.md|needs no other task's result.
DL2|agents/st-plan.md|stories share no files:
DL2|agents/st-plan.md|`[lock]` each test that
DL2|agents/st-plan.md|Each `[P]` task ends
DL2|agents/st-plan.md|No two `[P]` tasks
DL3|procedures/tasks.md|shares no file with another
DL3|procedures/tasks.md|needs no other task's result.
DL3|procedures/tasks.md|No two `[P]` tasks
DL4|procedures/tasks.md|runs it through `scripts/st-lock.sh`.
DL5|procedures/tasks.md|**[screen: <mode>] marker**: a task
DL5|procedures/tasks.md|not have yet, with
DL6|templates/tasks.md|runs through the test lock
DL7|templates/tasks.md|**[screen: <mode>]**: New screen;
DL8|templates/tasks.md|files it owns (`Owns:`)
DL8|templates/tasks.md|= no shared file
DL8|templates/tasks.md|no other task's result; each
DL9|skills/st-plan/SKILL.md|its exact test command (`Test:`),
DL10|skills/st-plan/SKILL.md|mode is an open decision
DL10|skills/st-plan/SKILL.md|the user picks autonomous
DL10|skills/st-plan/SKILL.md|custom design only when
DL18|templates/tasks.md|the task ends with `Owns:`
DL18|templates/tasks.md|parallel: no shared file
DL18|templates/tasks.md|no other task's result; the
DL19|agents/st-plan.md|states the action it gates
DL20|templates/tasks.md|gate names its action
DL21|procedures/tasks.md|**Tests are REQUIRED**:
DL21|templates/tasks.md|Every FR has a test
DL22|procedures/tasks.md|Cite each constrained field explicitly
PG1|skills/st-define/SKILL.md|ask no program question:
PG1|skills/st-define/SKILL.md|with no such line the
PG1|skills/st-define/SKILL.md|line the feature has no
PG2|skills/st-define/SKILL.md|feature is a phase of
PG2|skills/st-define/SKILL.md|a phase of a program
PG2|skills/st-define/SKILL.md|example "phase 1 of
PG3|skills/st-define/SKILL.md|a folder, ask one question:
PG3|skills/st-define/SKILL.md|means the feature has no
PG4|skills/st-define/SKILL.md|no program words, ask nothing:
PG4|skills/st-define/SKILL.md|With no folder in
PG4|skills/st-define/SKILL.md|feature has no program and
PG5|skills/st-define/SKILL.md|A program name is lower-case
PG5|skills/st-define/SKILL.md|name not in that
PG5|skills/st-define/SKILL.md|has no program: write
PG5|skills/st-define/SKILL.md|read no program file, and
PG5|skills/st-define/SKILL.md|the name is not lower-case
PG6|skills/st-define/SKILL.md|no folder, make `specs/programs/<name>/decisions.md`
PG7|skills/st-define/SKILL.md|decision goes to `specs/programs/<name>/decisions.md` only
PG7|skills/st-define/SKILL.md|it is for the program,
PG7|skills/st-define/SKILL.md|and the user agrees.
PG7|skills/st-define/SKILL.md|when the user says it
PG7|skills/st-define/SKILL.md|Every other decision
PG8|skills/st-define/SKILL.md|Write a program decision as
PG9|skills/st-define/SKILL.md|change program decision `P<m>`, add
PG10|skills/st-define/SKILL.md|gets the line `Program: <name>`
PG10|skills/st-define/SKILL.md|after its `**Input**` line,
PG10|skills/st-define/SKILL.md|blank line before it.
PG10|skills/st-define/SKILL.md|the only line in
PG11|skills/st-define/SKILL.md|commit also has `specs/programs/<name>/decisions.md`
PG12|skills/st-define/SKILL.md|first grill question, read `specs/programs/<name>/decisions.md`
PG12|skills/st-define/SKILL.md|program, before the first
PG12b|skills/st-define/SKILL.md|`specs/programs/<name>/*-report.md`
PG12b|skills/st-define/SKILL.md|and each `specs/programs/<name>/*-report.md`.
PG13|skills/st-define/SKILL.md|Show each live `P` decision:
PG13|skills/st-define/SKILL.md|each line that starts
PG13|skills/st-define/SKILL.md|is not shown.
PG14|skills/st-define/SKILL.md|Show each open forward item
PG14|skills/st-define/SKILL.md|ID no report lists
PG14|skills/st-define/SKILL.md|no report has changes
PG15|skills/st-define/SKILL.md|say "No open forward items."
PG15|skills/st-define/SKILL.md|With no open forward item,
PG16|skills/st-define/SKILL.md|read no file under `specs/programs/`;
ROWS

while IFS='|' read -r file phrase; do
  check "Gone $file $phrase" '[ -f "$root/$file" ] && ! grep -qF -- "$phrase" "$root/$file"'
done <<'ROWS'
agents/st-plan.md|Mark tasks that touch no common file `[P]`.
procedures/tasks.md|**[P] marker**: Include ONLY if task is parallelizable
templates/tasks.md|- [P] tasks = different files, no dependencies
templates/tasks.md|Can run in parallel (different files, no dependencies)
procedures/tasks.md|Tests are OPTIONAL
procedures/tasks.md|If tests requested
procedures/tasks.md|(if requested)
procedures/tasks.md|quote the constraint verbatim
templates/tasks.md|Tests are OPTIONAL
templates/tasks.md|only if tests requested
templates/tasks.md|(if requested)
templates/tasks.md|(if tests requested)
templates/tasks.md|(if included)
ROWS

check "FR-001 CORRECT examples have Test:" 'grep -qF "✅ CORRECT:" "$root/procedures/tasks.md" && ! grep -F "✅ CORRECT:" "$root/procedures/tasks.md" | grep -qvF "Test:"'
check "FR-001 template tasks have Test:" 'grep -qE "^- \[ \] T" "$root/templates/tasks.md" && ! grep -E "^- \[ \] T" "$root/templates/tasks.md" | grep -qvF "Test:"'
check "SC-001 no optional tests" '! grep -rqiF "tests are optional" "$root/skills" "$root/agents" "$root/procedures" "$root/templates"'

exit $fail
