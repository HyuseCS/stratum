#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
S1='Never run the full test'
S2='run no other tests'
S2t='`Needs a test choice: <why>`'
S3='a named list of tests'
S4='No task runs the full'
S5='Every task ends with `Test:`'
S6='`tests/` only when the user'
S7='more than 20 files'
S8='for each changed path'
S9='Run every test in'
S10='full test suite once'
A1='Test scope: run the tests of the changed files and of the files that import them (find the importers with grep). Never run the full test suite unless the user asks in their own words.'
A3='On `Needs a test choice: <why>`, ask the user: say why in short words, and offer a named list of tests or the full suite.'
A4='Every task names its exact test command. No task runs the full test suite.'
A5='Every task ends with `Test:` and its exact test command. No task runs the full test suite.'
A6='With `CI: no`, run the project'\''s full test suite once'
suite_lines() {
  grep -inE 'full (test )?suite' "$root"/skills/*/SKILL.md "$root"/agents/*.md "$root"/procedures/*.md "$root"/templates/*.md | grep -vE '/skills/st-(hallmark|impeccable|ui-ux)/SKILL\.md:'
}
suite_bad() {
  suite_lines | while IFS= read -r l; do
    case "$l" in *"$A1"*|*"$A3"*|*"$A4"*|*"$A5"*|"$root/skills/st-pr/SKILL.md:"*"$A6"*|*'Do not run the full suite'*) ;; *) echo "$l" ;; esac
  done
}
check "S1 agents/st-build.md" 'has "$root/agents/st-build.md" "$S1"'
check "S1 agents/st-debug.md" 'has "$root/agents/st-debug.md" "$S1"'
check "S2 agents/st-build.md" 'has "$root/agents/st-build.md" "$S2"'
check "S2 agents/st-debug.md" 'has "$root/agents/st-debug.md" "$S2"'
check "S2 token agents/st-build.md" 'log "$root/agents/st-build.md" "$S2t" item; grep -F -- "$S2" "$root/agents/st-build.md" | grep -qF -- "$S2t"'
check "S2 token agents/st-debug.md" 'log "$root/agents/st-debug.md" "$S2t" item; grep -F -- "$S2" "$root/agents/st-debug.md" | grep -qF -- "$S2t"'
check "S3 skills/st/SKILL.md" 'has "$root/skills/st/SKILL.md" "$S3"'
check "S4 agents/st-plan.md" 'has "$root/agents/st-plan.md" "$S4"'
check "S5 procedures/tasks.md" 'has "$root/procedures/tasks.md" "$S5"'
check "S6 skills/st-sync/SKILL.md" 'has "$root/skills/st-sync/SKILL.md" "$S6"'
check "S7 agents/st-build.md" 'has "$root/agents/st-build.md" "$S7"'
check "S7 agents/st-debug.md" 'has "$root/agents/st-debug.md" "$S7"'
check "S8 skills/st-sync/SKILL.md" 'has "$root/skills/st-sync/SKILL.md" "$S8"'
check "S9 skills/st-sync/SKILL.md" 'has "$root/skills/st-sync/SKILL.md" "$S9"'
check "S10 skills/st-pr/SKILL.md" 'has "$root/skills/st-pr/SKILL.md" "$S10"'
check "repo rule: every full suite line holds S1, S3, S4, S5 or Do not run the full suite" '[ -z "$(suite_bad)" ]'
exit $fail
