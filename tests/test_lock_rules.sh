#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if has "$root/$2" "$3"; then echo "ok   $1 $2"; else echo "FAIL $1 $2"; fail=1; fi; }

L1='`[lock]` runs only through'
L1c="\`bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'\`"
L2='Never write a wait loop'
L3='tell the user the line'
R1='at most 2 more times'
R2='After the third timeout'
R3='is not a try'
R4='timeout 600000 ms'
R5='`FAIL test exited 75`'
R6='`lock: waited ... ran nothing`'
W1='is the locked command'

for f in agents/st-test.md agents/st-build.md skills/st-build/SKILL.md; do check L1 "$f" "$L1"; check "L1 command" "$f" "$L1c"; done
for f in agents/st-test.md agents/st-build.md; do check L2 "$f" "$L2"; done
check L3 skills/st-build/SKILL.md "$L3"

for f in skills/st/SKILL.md skills/st-worker/SKILL.md skills/st-test/SKILL.md; do check W1 "$f" "$W1"; check "L1 command" "$f" "$L1c"; done

for f in agents/st-test.md agents/st-build.md skills/st/SKILL.md skills/st-build/SKILL.md skills/st-fast/SKILL.md skills/st-test/SKILL.md skills/st-worker/SKILL.md; do check R1 "$f" "$R1"; done
for f in agents/st-test.md agents/st-build.md skills/st/SKILL.md skills/st-build/SKILL.md skills/st-fast/SKILL.md skills/st-test/SKILL.md skills/st-worker/SKILL.md; do check R2 "$f" "$R2"; done
for f in agents/st-test.md agents/st-build.md skills/st/SKILL.md skills/st-build/SKILL.md skills/st-fast/SKILL.md skills/st-test/SKILL.md skills/st-worker/SKILL.md; do check R4 "$f" "$R4"; done
for f in agents/st-test.md agents/st-build.md skills/st/SKILL.md skills/st-build/SKILL.md skills/st-fast/SKILL.md skills/st-test/SKILL.md skills/st-worker/SKILL.md; do check R6 "$f" "$R6"; done
for f in agents/st-test.md agents/st-build.md skills/st/SKILL.md skills/st-build/SKILL.md skills/st-build/debug.md skills/st-fast/SKILL.md; do check R3 "$f" "$R3"; done
for f in skills/st/SKILL.md skills/st-build/SKILL.md skills/st-fast/SKILL.md; do check R5 "$f" "$R5"; done

exit $fail
