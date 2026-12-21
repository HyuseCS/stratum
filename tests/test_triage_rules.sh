#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
report() { if [ "$ok" = 1 ]; then echo "ok   $cur"; else echo "FAIL $cur"; fail=1; fi; }
phrases() {
  cur=""; ok=1
  while IFS=$'\t' read -r name target phrase; do
    if [ "$name" != "$cur" ]; then
      [ -n "$cur" ] && report
      cur=$name; ok=1
    fi
    has "$root/$target" "$phrase" || ok=0
  done
  report
}

phrases <<'EOF'
TP1	skills/st/SKILL.md	run `/stratum:st-triage` on them first
TP2	skills/st/SKILL.md	Make a GitHub issue only
TP2	skills/st/SKILL.md	only when the user asks
TP3	skills/st-plan/SKILL.md	grill the user on its
TP3	skills/st-plan/SKILL.md	on its open decisions.
TP4	skills/st-full/SKILL.md	user answers its open decisions)
TP5	skills/st/SKILL.md	go on to lane selection
TP5	skills/st/SKILL.md	drops out with no stop
TP5	skills/st/SKILL.md	For an `obsolete` issue,
TP5	skills/st/SKILL.md	If triage stops, tell
TP6	skills/st/SKILL.md	no `Lane:` line
TP6	skills/st/SKILL.md	Never write `Phase: done`
TP7	skills/st/SKILL.md	the Refused gate line
TP7	skills/st/SKILL.md	for your next task
TP8	skills/st/SKILL.md	Never close, label or comment
TP9	README.md	drops out with no stop
TP9	README.md	ends with no lane
TP10	skills/st/SKILL.md	no `unchecked` claim
TP10	skills/st/SKILL.md	with a checked cite
TP10	skills/st/SKILL.md	no cite dropped or corrected
TP10	skills/st/SKILL.md	step-5 check
TP10	skills/st/SKILL.md	and `Blocker: none`
TP11	agents/st-triage.md	With no blocker, write
EOF

check "gone issue question" '[ -z "$(grep -lF -- "Make GitHub issues from the tasks?" "$root"/skills/*/SKILL.md)" ]'
check "gone st-plan question" '! grep -qF -- "or at the \`st-plan\` question" "$root/skills/st/SKILL.md"'
check "gone offer issues" '! grep -qF -- "then offer GitHub issues" "$root/skills/st-plan/SKILL.md"'
check "gone asks issues" '! grep -qF -- "(asks: make GitHub issues?)" "$root/skills/st-full/SKILL.md"'
check "gone readme issues" '[ -f "$root/docs/commands.md" ] && ! grep -qF -- "Asked: make GitHub issues?" "$root/README.md" "$root/docs/commands.md"'
check "gone design issues" '! grep -qF -- "Orchestrator asks: make GitHub issues?" "$root/DESIGN.md"'
check "gone status issues" '! grep -qF -- "Plan → \"make GitHub issues?\"" "$root/skills/st-status/SKILL.md"'
check "gone triage wait" '! grep -qF -- "an issue is done or not valid" "$root/skills/st/SKILL.md" "$root/README.md"'

exit $fail
