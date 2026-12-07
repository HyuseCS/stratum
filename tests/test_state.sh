#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

while IFS='|' read -r id file phrase; do
  check "$id" 'has "$root/$file" "$phrase"'
done <<'TABLE'
S1|skills/st-close/SKILL.md|`Phase: done`
S2|skills/st-fast/SKILL.md|`Phase: done`
S2|skills/st-fast/SKILL.md|After the last commit lands
S2|skills/st-fast/SKILL.md|or step 6 when
S2|skills/st-fast/SKILL.md|step 9 is skipped),
S3|skills/st/SKILL.md|`Lane:`
S4|procedures/specify.md|hook writes `feature_directory`
S5|skills/st-build/SKILL.md|`Build done.`
S6|skills/st-worker/SKILL.md|`Build done.`
S9|skills/st-define/SKILL.md|new folder as `feature_directory`
TABLE

check S7 '[ ! -e "$root/scripts/st-state.sh" ]'
check S8 '! grep -rqF st-state.sh "$root/skills" "$root/procedures" "$root/agents" "$root/hooks" "$root/scripts"'
check S10 '! grep -qF -- "and writes \`.stratum/state.json\` with" "$root/skills/st-define/SKILL.md"'

exit $fail
