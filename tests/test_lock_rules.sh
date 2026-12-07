#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if has "$root/$2" "$3"; then echo "ok   $1 $2"; else echo "FAIL $1 $2"; fail=1; fi; }

L1='`[lock]` runs only through'
L1c='`bash <plugin root>/scripts/st-lock.sh -- <test command>`'
L2='Never write a wait loop'
L3='tell the user the line'
L4='timeout line, stop and report'

for f in agents/st-test.md agents/st-build.md agents/st-debug.md skills/st-build/SKILL.md; do check L1 "$f" "$L1"; check "L1 command" "$f" "$L1c"; done
for f in agents/st-test.md agents/st-build.md agents/st-debug.md; do check L2 "$f" "$L2"; check L4 "$f" "$L4"; done
check L3 skills/st-build/SKILL.md "$L3"

exit $fail
