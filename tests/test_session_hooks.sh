#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

proj="$tmp/proj"
mkdir -p "$proj/.stratum" "$proj/specs/001-x"
git -C "$proj" init -q
git -C "$proj" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "first commit"
echo '{"phase":"implement","lane":"full","feature_directory":"specs/001-x"}' > "$proj/.stratum/state.json"
printf -- '- [x] T001 a\n- [X] T002 b\n- [ ] T003 c\nnot a task\n' > "$proj/specs/001-x/tasks.md"
printf '# Handoff\n\nNext step: write tests.\n' > "$proj/.stratum/handoff.md"
touch "$proj/dirty.txt"

export CLAUDE_PROJECT_DIR="$proj" CLAUDE_PLUGIN_ROOT="$root"
bash "$root/hooks/st-handoff-facts.sh"
bash "$root/hooks/st-handoff-facts.sh"
h="$proj/.stratum/handoff.md"
check "one facts block" '[ "$(grep -c "st-facts:start" "$h")" = 1 ] && [ "$(grep -c "st-facts:end" "$h")" = 1 ]'
check "user text kept" 'grep -q "Next step: write tests." "$h"'
check "tasks 2/3" 'grep -q "Tasks: 2/3" "$h"'
check "phase and lane" 'grep -q "Phase: implement | Lane: full | Feature: 001-x" "$h"'
check "commit listed" 'grep -q "first commit" "$h"'
check "dirty file listed" 'grep -q "dirty.txt" "$h"'

noproj="$tmp/plain"; mkdir -p "$noproj"
CLAUDE_PROJECT_DIR="$noproj" bash "$root/hooks/st-handoff-facts.sh"
check "no .stratum, no file" '[ ! -e "$noproj/.stratum" ]'

mkdir -p "$tmp/home/.claude"
cp "$root/sr-opus-5.md" "$tmp/home/.claude/sr-opus-5.md"
marker=$(grep -m1 -v '^\s*$' "$root/sr-opus-5.md")
out=$(HOME="$tmp/home" bash "$root/hooks/st-session-start.sh")
check "handoff printed" 'grep -q "Session handoff" <<<"$out" && grep -q "Next step: write tests." <<<"$out"'
check "orchestrator label rule" 'grep -qF "Stratum rule: begin every reply with the label [Orchestrator]." <<<"$out"'
touch "$proj/.stratum/worker"
wk=$(HOME="$tmp/home" bash "$root/hooks/st-session-start.sh")
rm "$proj/.stratum/worker"
check "worker folder: worker label rule" 'grep -qF "Stratum rule: begin every reply with the label [Worker]." <<<"$wk" && ! grep -qF "[Orchestrator]" <<<"$wk"'
commitline="Commit with git commit -m 'subject' -m 'body': single quotes, no heredoc, no backticks and no \$(. The git guard denies other forms."
check "session text names the commit form" 'grep -qF -- "$commitline" <<<"$out"'
noai="The git guard denies other forms. Add no Co-Authored-By line. Full standard: $root/agents/st-git.md step 6."
check "no marker: session text has no subject rule, keeps the attribution rule" 'grep -qF -- "$noai" <<<"$out" && ! grep -qF "Write the subject as" <<<"$out"'
touch "$proj/.stratum/commit-standard"
std=$(HOME="$tmp/home" bash "$root/hooks/st-session-start.sh")
rm "$proj/.stratum/commit-standard"
commitrule="The git guard denies other forms. Write the subject as type(scope): what, like fix(019): handle empty list. Add no Co-Authored-By line. Full standard: $root/agents/st-git.md step 6."
check "marker: session text names the commit subject standard" 'grep -qF -- "$commitrule" <<<"$std"'
check "agent description is the task only" 'grep -qF "Set each Agent call'"'"'s description to only the task, like \"US1 review\" or \"T004 test\"." <<<"$out" && ! grep -qF "Full lane | Build ·" <<<"$out" && grep -qF "keep its [tag]" <<<"$out"'
for a in "$root"/agents/*.md; do
  n=$(basename "$a" .md)
  check "agents/$n.md starts its report with [$n]" 'grep -qF "Start your report with \`[$n]\` on its own line." "$a"'
done
check "sr-opus-5 skipped when identical" '! grep -qF -- "$marker" <<<"$out"'

echo "changed" >> "$tmp/home/.claude/sr-opus-5.md"
out=$(HOME="$tmp/home" bash "$root/hooks/st-session-start.sh")
check "sr-opus-5 printed when different" 'grep -qF -- "$marker" <<<"$out"'

out=$(HOME="$tmp/home" CLAUDE_PROJECT_DIR="$noproj" bash "$root/hooks/st-session-start.sh")
check "no .stratum, no label rule" '! grep -qF "[Orchestrator]" <<<"$out"'

mkdir -p "$proj/.stratum/templates"
printf 'rules\n' > "$proj/.stratum/constitution.md"
printf 'app rules\n' > "$proj/.stratum/crm-constitution.md"
printf 'lessons\n' > "$proj/.stratum/lessons.md"
wt="$tmp/wt"
git -C "$proj" worktree add -q --detach "$wt"
out=$(HOME="$tmp/home" CLAUDE_PROJECT_DIR="$wt" bash "$root/hooks/st-session-start.sh")
for f in constitution.md crm-constitution.md lessons.md templates; do
  check "worktree links $f from the main checkout" '[ "$(readlink "$wt/.stratum/$f")" = "$proj/.stratum/$f" ]'
done
check "worktree gets the label rule" 'grep -qF "[Orchestrator]" <<<"$out"'
check "worktree does not link state.json" '[ ! -e "$wt/.stratum/state.json" ]'
rm "$wt/.stratum/lessons.md"
printf 'own\n' > "$wt/.stratum/lessons.md"
HOME="$tmp/home" CLAUDE_PROJECT_DIR="$wt" bash "$root/hooks/st-session-start.sh" >/dev/null
check "worktree keeps its own file" '[ ! -L "$wt/.stratum/lessons.md" ] && [ "$(cat "$wt/.stratum/lessons.md")" = own ]'
HOME="$tmp/home" bash "$root/hooks/st-session-start.sh" >/dev/null
check "main checkout links nothing" '[ -z "$(find "$proj/.stratum" -type l)" ]'

hp="$tmp/hproj"
hf="$hp/.stratum/handoff.md"
old="$tmp/old-handoff.md"
printf '# Handoff\n\nNext step: write tests.\n' > "$old"

rm -rf "$hp"; mkdir -p "$hp/.stratum/handoff.md.tmp"
CLAUDE_PROJECT_DIR="$hp" bash "$root/hooks/st-handoff-facts.sh" >/dev/null 2>&1 </dev/null; rc=$?
check "stale handoff.md.tmp folder: exit 0" '[ "$rc" = 0 ]'
check "stale handoff.md.tmp folder: handoff.md is a file with the facts block" '[ -f "$hf" ] && grep -q "st-facts:start" "$hf"'

rm -rf "$hp"; mkdir -p "$hp/.stratum/handoff.md"
err=$(CLAUDE_PROJECT_DIR="$hp" bash "$root/hooks/st-handoff-facts.sh" 2>&1 >/dev/null </dev/null); rc=$?
check "handoff.md is a folder: exit 1" '[ "$rc" = 1 ]'
check "handoff.md is a folder: stderr starts with handoff:" '[[ "$err" == handoff:* ]]'
check "handoff.md is a folder: no handoff.md.* temp file" '[ -z "$(find "$hp/.stratum" -name "handoff.md.*")" ]'

rm -rf "$hp"; mkdir -p "$hp/.stratum"; cp "$old" "$hf"
chmod a-w "$hp/.stratum"
err=$(CLAUDE_PROJECT_DIR="$hp" bash "$root/hooks/st-handoff-facts.sh" 2>&1 >/dev/null </dev/null); rc=$?
chmod u+w "$hp/.stratum"
check "read-only .stratum: exit 1" '[ "$rc" = 1 ]'
check "read-only .stratum: stderr starts with handoff:" '[[ "$err" == handoff:* ]]'
check "read-only .stratum: old handoff.md kept" 'cmp -s "$hf" "$old"'

rm -rf "$hp"; mkdir -p "$hp/.stratum"; cp "$old" "$hf"; chmod 000 "$hf"
err=$(CLAUDE_PROJECT_DIR="$hp" bash "$root/hooks/st-handoff-facts.sh" 2>&1 >/dev/null </dev/null); rc=$?
chmod 644 "$hf"
check "unreadable handoff.md: exit 1" '[ "$rc" = 1 ]'
check "unreadable handoff.md: stderr starts with handoff:" '[[ "$err" == handoff:* ]]'
check "unreadable handoff.md: old bytes unchanged" 'cmp -s "$hf" "$old"'

rm -rf "$hp"; mkdir -p "$hp/.stratum" "$tmp/bin"; cp "$old" "$hf"
printf '#!/bin/sh\nexit 1\n' > "$tmp/bin/mv"; chmod +x "$tmp/bin/mv"
err=$(PATH="$tmp/bin:$PATH" CLAUDE_PROJECT_DIR="$hp" bash "$root/hooks/st-handoff-facts.sh" 2>&1 >/dev/null </dev/null); rc=$?
check "failing mv: exit 1" '[ "$rc" = 1 ]'
check "failing mv: stderr starts with handoff:" '[[ "$err" == handoff:* ]]'
check "failing mv: old bytes unchanged" 'cmp -s "$hf" "$old"'
check "failing mv: no handoff.md.* temp file left" '! ls "$hf".* >/dev/null 2>&1'

exit $fail
