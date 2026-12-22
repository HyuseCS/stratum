#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
items() { local f=$root/$1 lead=$2 ok=0 i; has "$f" "$lead" || ok=1; shift 2; for i; do log "$f" "$i" item; grep -F -- "$lead" "$f" | grep -qF -- "$i" || ok=1; done; return $ok; }

while IFS='|' read -r id file phrase; do
  check "$id" 'has "$root/$file" "$phrase"'
done <<'TABLE'
R1|skills/st/SKILL.md|`Lane: <lane>, risk <level> (<area>:
R1|skills/st/SKILL.md|args of the lane skill
R1|skills/st/SKILL.md|the prompt of the agent:
R2|skills/st/SKILL.md|Risk level: High for privacy
R5|skills/st-build/advisor.md|`advisors: both`: Codex runs,
R6|skills/st-build/advisor.md|tries | Codex, then both
R7|skills/st-build/advisor.md|the `st-codex-<workspace label>` agent
R8|skills/st-build/advisor.md|at most 3 rounds
R9|skills/st-build/advisor.md|each advisor proposes a compromise
R10|skills/st-build/advisor.md|one advisor has no answer
R11|skills/st-build/advisor.md|After the talk, record it:
R13|skills/st-build/SKILL.md|Send the story's small-decision list
R17|README.md|Inside herdr, Codex runs as the agent `st-codex-<workspace label>` (in a worker, `st-codex-worker-<id>`, in the worker's own workspace) in a `Codex` tab of your workspace, one per workspace, with your own Codex setup: your Codex home, config, login, history, skills, trust and approvals. You can watch each review there and use the tab yourself between points. Review prompts and the files Codex reads land in your own Codex history.
R18|README.md|With no file in either, the point prints `no advisor: mode not set. Write .stratum/advisor.json with "mode": "auto", "codex", "both" or "off".`
R22|skills/st-build/advisor.md|`codex: the Codex tab runs
R7|skills/st-build/advisor.md|the user can watch it
R5|skills/st-build/advisor.md|no advisor at this point,
R8|skills/st-build/advisor.md|each with `/advisor`'s answer
R9|skills/st-build/advisor.md|In round 3
R9|skills/st-build/advisor.md|for every open point.
R9|skills/st-build/advisor.md|A point with no
R9|skills/st-build/advisor.md|the user with both views,
R11|skills/st-build/advisor.md|sent to the user
R22|skills/st-build/advisor.md|values until the user closes
R22|skills/st-build/advisor.md|line to the user word
TABLE

check "R2 items" 'items skills/st/SKILL.md "Risk level: High for privacy" access "the data model" contracts secrets money "work that cannot be undone"'
check "R5 items" 'items skills/st-build/advisor.md "\`advisors: both\`: Codex runs," "\`advisors: /advisor\`" "\`advisors: none\`"'
check "R6 cells" 'f=$root/skills/st-build/advisor.md; has "$f" "test red after 2 tries" && IFS="|" read -r _ _ h n l z _ <<<"$(grep -F -- "test red after 2 tries" "$f")" && [ "$h" = " Codex, then both if still red " ] && [ "$n" = " Codex " ] && [ "$l" = " \`/advisor\` " ] && [ "$z" = " none " ]'
check "R11 items" 'items skills/st-build/advisor.md "After the talk, record it:" "st-advisor.sh talk"'
check "R13 items" 'items skills/st-build/SKILL.md "Send the story'\''s small-decision list" "st-advisor.sh decisions"'

while IFS='|' read -r id file phrase; do
  check "$id gone" '[ -f "$root/$file" ] && ! grep -qF -- "$phrase" "$root/$file"'
done <<'TABLE'
G6|skills/st-build/advisor.md|st-advisor.sh codex-home
TABLE

exit $fail
