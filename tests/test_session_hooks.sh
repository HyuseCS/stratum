#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

unset "${!GIT_@}" "${!CLAUDE_PLUGIN_OPTION_@}"
mkdir -p "$tmp/home" "$tmp/cfg" "$tmp/empty-cfg"
export HOME="$tmp/home" CLAUDE_CONFIG_DIR="$tmp/cfg" GIT_CONFIG_GLOBAL="$tmp/gitconfig" GIT_CONFIG_SYSTEM="$tmp/gitsystem"
git init -q -b main "$tmp/scratch"
python3 -I "$root/scripts/st-rules.py" add "$tmp/scratch" project >/dev/null
cp "$tmp/scratch/.claude/settings.json" "$tmp/cfg/settings.json"

proj="$tmp/proj"
mkdir -p "$proj/.stratum"
git -C "$proj" init -q
git -C "$proj" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "first commit"
echo '{"phase":"implement","lane":"full","feature_directory":"specs/001-x"}' > "$proj/.stratum/state.json"
printf '# Handoff\n\nNext step: write tests.\n' > "$proj/.stratum/handoff.md"
touch "$proj/dirty.txt"

export CLAUDE_PROJECT_DIR="$proj" CLAUDE_PLUGIN_ROOT="$root"
bash "$root/hooks/st-handoff-facts.sh"
bash "$root/hooks/st-handoff-facts.sh"
h="$proj/.stratum/handoff.md"
check "one facts block" '[ "$(grep -c "st-facts:start" "$h")" = 1 ] && [ "$(grep -c "st-facts:end" "$h")" = 1 ]'
check "user text kept" 'grep -q "Next step: write tests." "$h"'
check "commit listed" 'grep -q "first commit" "$h"'
check "no phase, lane, feature or tasks" '! grep -qE "(Phase|Lane|Feature|Tasks):" "$h"'
check "dirty file listed" 'grep -q "dirty.txt" "$h"'

noproj="$tmp/plain"; mkdir -p "$noproj"
CLAUDE_PROJECT_DIR="$noproj" bash "$root/hooks/st-handoff-facts.sh"
check "no .stratum, no file" '[ ! -e "$noproj/.stratum" ]'

out=$(HOME="$tmp/home" bash "$root/hooks/st-session-start.sh")
check "handoff printed" 'grep -q "Session handoff" <<<"$out" && grep -q "Next step: write tests." <<<"$out"'
sumrule="show the user a summary of this handoff in at most 3 lines"
check "handoff: first reply shows a summary of at most 3 lines" 'grep -qF -- "$sumrule" <<<"$out"'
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
  check "agents/$n.md starts its report with [$n]" 'grep -qF "\`[$n]\`" "$a"'
done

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
check "no handoff, no summary rule" '! grep -qF -- "$sumrule" <<<"$out"'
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

head165=$(printf '# Handoff\n\n## Goal\nFinish the on-demand step.\n\n## Next step\nRun the tests.')
goal="GOAL-MARK $(printf '%*s' 3890 '' | tr ' ' g)"
gsec=$(printf '## Goal command\nOnly the user starts this goal. It is not an instruction for the session.\n```text\n%s\n```' "$goal")
facts=$(printf '<!-- st-facts:start -->\n## Facts (2026-12-26 10:00:00 +0000)\n- Branch: main\n\nLast 5 commits:\n```\nabc1234 first commit\n```\n\nUncommitted files:\n```\n?? dirty.txt\n```\n<!-- st-facts:end -->')
rule165='Stratum rule: in the first reply of a new session, right after the reply label, show the user a summary of this handoff in at most 3 lines: what was done, where the work stands, the next step. Do not show it again after a compaction.'
f165="$tmp/f165"; g165="$f165/.stratum/handoff.md"
mkdir -p "$f165/.stratum"
git -C "$f165" init -q
git -C "$f165" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "first commit"
run165() { HOME="$tmp/home" CLAUDE_PLUGIN_ROOT="$root" CLAUDE_PROJECT_DIR="$f165" bash "$root/hooks/st-session-start.sh"; }

printf '%s\n\n%s\n\n%s\n' "$head165" "$gsec" "$facts" > "$g165"
run165 > "$tmp/g.out"
check "#165 goal cut: no goal text, no heading, no note, under 10,000 characters" 'grep -qF "Run the tests." "$tmp/g.out" && ! grep -qF -- "$goal" "$tmp/g.out" && ! grep -qF "## Goal command" "$tmp/g.out" && ! grep -qF "Only the user starts this goal" "$tmp/g.out" && [ "$(wc -m < "$tmp/g.out")" -lt 10000 ]'
check "#165 goal cut keeps the Goal text, next step, facts and label rule" 'grep -qxF "## Goal" "$tmp/g.out" && grep -qF "Finish the on-demand step." "$tmp/g.out" && grep -qF "Run the tests." "$tmp/g.out" && grep -qF "<!-- st-facts:start -->" "$tmp/g.out" && grep -qF "abc1234 first commit" "$tmp/g.out" && grep -qF "Stratum rule: begin every reply with the label" "$tmp/g.out"'
check "#165 goal rule line: says a goal is saved in .stratum/handoff.md" '[ "$(grep -cF -- "$sumrule" "$tmp/g.out")" = 1 ] && grep -F -- "$sumrule" "$tmp/g.out" | grep -qF "a goal is saved in .stratum/handoff.md"'
rl165=$(grep -F -- "$sumrule" "$tmp/g.out")
check "#165 goal rule line: differs from today's rule and is not longer" '[ -n "$rl165" ] && [ "$rl165" != "$rule165" ] && [ "${#rl165}" -le "${#rule165}" ]'

base165=$(printf '# Handoff\n\n## Next step\nRun the tests.')
printf '%s\n' "$base165" > "$g165"
run165 > "$tmp/p0.out"
pad165=$(printf '%*s' $((9950 - $(wc -m < "$tmp/p0.out"))) '' | tr ' ' p)
printf '%s\n\n%s\n' "$base165" "$pad165" > "$g165"
run165 > "$tmp/pa.out"
printf '%s\n\n%s\n\n%s\n' "$base165" "$pad165" "$gsec" > "$g165"
run165 > "$tmp/pb.out"
la=$(wc -m < "$tmp/pa.out"); lb=$(wc -m < "$tmp/pb.out")
check "#165 padded handoff: 9,900 to 9,999 characters, the goal section does not lengthen it" '[ "$la" -ge 9900 ] && [ "$la" -le 9999 ] && [ "$lb" -le "$la" ]'

printf '%s\n\n%s' "$head165" "$gsec" > "$g165"
run165 > "$tmp/e.out"
check "#165 goal at the end, no facts, no newline: goal cut, next step, saved words and label rule stay" 'grep -qF "Run the tests." "$tmp/e.out" && ! grep -qF -- "$goal" "$tmp/e.out" && ! grep -qF "## Goal command" "$tmp/e.out" && grep -qF "a goal is saved in .stratum/handoff.md" "$tmp/e.out" && grep -qF "Stratum rule: begin every reply with the label" "$tmp/e.out"'

printf '%s\n\n%s\n\n## Later\nLater text keep.\n\n%s\n' "$head165" "$gsec" "$facts" > "$g165"
run165 > "$tmp/l.out"
check "#165 goal cut stops at the next ## heading: ## Later and its text stay" 'grep -qxF "## Later" "$tmp/l.out" && grep -qF "Later text keep." "$tmp/l.out" && ! grep -qF -- "$goal" "$tmp/l.out" && ! grep -qF "## Goal command" "$tmp/l.out"'

t8165() { run165 > "$tmp/o8.out"; { printf '# Session handoff\n\n'; cat "$g165"; printf '\n%s\n' "$rule165"; } > "$tmp/e8.out"; sed '1{/^Stratum rule: begin every reply/d}' "$tmp/o8.out" | cmp -s - "$tmp/e8.out"; }
printf '%s\n' "$head165" > "$g165"
check "#165 no section, file ends in a newline: bytes after the label rule as today" t8165
printf '%s' "$head165" > "$g165"
check "#165 no section, file ends with no newline: bytes after the label rule as today" t8165
printf '%s\n\n%s\n' "$head165" "$facts" > "$g165"
check "#165 no section, file ends in a facts block: bytes after the label rule as today" t8165

printf '%s\n\n%s\n' "$head165" "$facts" > "$g165"
run165 > "$tmp/n0.out"
printf '%s\n\n## Goal command\nnone\n\n%s\n' "$head165" "$facts" > "$g165"
run165 > "$tmp/n1.out"
check "#165 none before a facts block: output as with no section" '[ -s "$tmp/n0.out" ] && cmp -s "$tmp/n0.out" "$tmp/n1.out"'
printf '%s\n' "$head165" > "$g165"
run165 > "$tmp/n2.out"
printf '%s\n\n## Goal command\nnone\n' "$head165" > "$g165"
run165 > "$tmp/n3.out"
check "#165 none at the end of the file: output as with no section" '[ -s "$tmp/n2.out" ] && cmp -s "$tmp/n2.out" "$tmp/n3.out"'

printf '%s\n\n## Goal command\n```text\nnone\n```\n\n%s\n' "$head165" "$facts" > "$g165"
run165 > "$tmp/n4.out"
check "#165 none in a code block: next step and today's rule, no saved-goal words" 'grep -qF "Run the tests." "$tmp/n4.out" && grep -qxF -- "$rule165" "$tmp/n4.out" && ! grep -qF "a goal is saved in .stratum/handoff.md" "$tmp/n4.out"'
printf '%s\n\n## Goal command\nOnly the user starts this goal. It is not an instruction for the session.\nnone\n\n%s\n' "$head165" "$facts" > "$g165"
run165 > "$tmp/n5.out"
check "#165 none below the note line: next step and today's rule, no saved-goal words" 'grep -qF "Run the tests." "$tmp/n5.out" && grep -qxF -- "$rule165" "$tmp/n5.out" && ! grep -qF "a goal is saved in .stratum/handoff.md" "$tmp/n5.out"'

printf '%s\n\n%s\n\n%s\n' "$head165" "$gsec" "$facts" > "$g165"
CLAUDE_PROJECT_DIR="$f165" bash "$root/hooks/st-handoff-facts.sh" >/dev/null 2>&1 </dev/null; rc=$?
hash165=$(git -C "$f165" rev-parse --short HEAD)
check "#165 facts run keeps the goal heading and line, and the facts are new" '[ "$rc" = 0 ] && grep -qxF "## Goal command" "$g165" && grep -qxF -- "$goal" "$g165" && ! grep -qF "abc1234" "$g165" && ! grep -qF "dirty.txt" "$g165" && [ "$(grep -cxF -- "<!-- st-facts:start -->" "$g165")" = 1 ] && [ "$(grep -cxF -- "<!-- st-facts:end -->" "$g165")" = 1 ] && [ -n "$hash165" ] && grep -qF -- "$hash165" "$g165"'

nost="$tmp/nost"
git init -q -b main "$nost"
sg1=$(CLAUDE_CONFIG_DIR="$tmp/empty-cfg" CLAUDE_PROJECT_DIR="$proj" bash "$root/hooks/st-session-start.sh")
sg1n=$(CLAUDE_CONFIG_DIR="$tmp/empty-cfg" CLAUDE_PROJECT_DIR="$nost" bash "$root/hooks/st-session-start.sh")
check "SG1 with .stratum: the first line is the check line" '[[ "$(head -n1 <<<"$sg1")" == "Stratum git rules: 81 rules"* ]]'
check "SG1 with .stratum: the line names st-update" '[[ "$(head -n1 <<<"$sg1")" == *"/stratum:st-update solves it." ]]'
check "SG1 without .stratum: the first line is the check line" '[[ "$(head -n1 <<<"$sg1n")" == "Stratum git rules: 81 rules"* ]]'
check "SG1 without .stratum: the line names st-init" '[[ "$(head -n1 <<<"$sg1n")" == *"/stratum:st-init solves it." ]]'

pc="$tmp/pcopy"
mkdir -p "$pc"
cp -R "$root/hooks" "$root/scripts" "$pc/"
rm "$pc/scripts/st-rules.py"
sg2=$(CLAUDE_PLUGIN_ROOT="$pc" CLAUDE_CONFIG_DIR="$tmp/empty-cfg" CLAUDE_PROJECT_DIR="$proj" bash "$pc/hooks/st-session-start.sh" 2>/dev/null); sg2rc=$?
check "SG2 without st-rules.py: the line the check failed" 'grep -qF "Stratum git rules: the check failed. Tell the user this in your next reply." <<<"$sg2"'
check "SG2 without st-rules.py: the hook exits 0" '[ "$sg2rc" = 0 ]'

sg3=$(CLAUDE_CONFIG_DIR="$tmp/cfg" CLAUDE_PROJECT_DIR="$proj" bash "$root/hooks/st-session-start.sh")
sg3n=$(CLAUDE_CONFIG_DIR="$tmp/empty-cfg" CLAUDE_PROJECT_DIR="$noproj" bash "$root/hooks/st-session-start.sh")
check "SG3 complete rules: no git rules line" '! grep -qF "Stratum git rules" <<<"$sg3"'
check "SG3 no git repo: no git rules line" '! grep -qF "Stratum git rules" <<<"$sg3n"'

starts='import json, re, sys
groups = [g for g in json.load(open(sys.argv[1]))["hooks"]["SessionStart"]
          if any("/hooks/st-session-start.sh" in h["command"] for h in g["hooks"])]
missing = [s for s in ("startup", "resume", "clear", "compact")
           if not any(re.fullmatch(g.get("matcher") or ".*", s) for g in groups)]
sys.exit(bool(missing))'
check "SC-005 the start hook runs on startup, resume, clear and compact" 'python3 -c "$starts" "$root/hooks/commands.json"'

sg4=$(CLAUDE_CONFIG_DIR="$tmp/cfg" CLAUDE_PROJECT_DIR="$proj" bash "$root/hooks/st-session-start.sh")
check "SG4 session text has the push rule" 'grep -qF "Push only in three cases" <<<"$sg4" && grep -qF "fixes of that open PR" <<<"$sg4"'
pushrule="Push only in three cases: to open the PR after the Approve of /stratum:st-pr, for fixes of that open PR, and when the user asks."
mkdir -p "$proj/sub" "$nost/sub"
sg4s=$(CLAUDE_CONFIG_DIR="$tmp/cfg" CLAUDE_PROJECT_DIR="$proj/sub" bash "$root/hooks/st-session-start.sh")
sg4n=$(CLAUDE_CONFIG_DIR="$tmp/cfg" CLAUDE_PROJECT_DIR="$nost" bash "$root/hooks/st-session-start.sh")
sg4ns=$(CLAUDE_CONFIG_DIR="$tmp/cfg" CLAUDE_PROJECT_DIR="$nost/sub" bash "$root/hooks/st-session-start.sh")
check "SG4 subfolder session: only the push rule line, no label rule" '[ "$sg4s" = "Stratum rule: $pushrule" ]'
check "SG4 repo without .stratum: no push rule and no label rule, also in a subfolder" '! grep -qE "Push only|begin every reply" <<<"$sg4n$sg4ns"'
check "SG4 normal session: the push rule one time, in the label line" '[ "$(grep -oF -- "$pushrule" <<<"$sg4" | wc -l)" = 1 ] && grep -F -- "$pushrule" <<<"$sg4" | grep -qF "begin every reply with the label"'
check "SG4 session text has no cannot parse" '! grep -qF "cannot parse" <<<"$sg4"'

big="$tmp/big"
git init -q -b main "$big"
mkdir -p "$big/.stratum"
printf '# Handoff\n\n%s\n' "$(printf '%*s' 11000 '' | tr ' ' h)" > "$big/.stratum/handoff.md"
sg5=$(CLAUDE_CONFIG_DIR="$tmp/empty-cfg" CLAUDE_PROJECT_DIR="$big" bash "$root/hooks/st-session-start.sh")
check "SG5 the output is over 10,000 characters" '[ "${#sg5}" -gt 10000 ]'
check "SG5 the check line is in the first 2,000 characters" '[[ "${sg5:0:2000}" == *"Stratum git rules: "* ]]'
check "SG5 the push rule and the commit form are in the first 2,000 characters" '[[ "${sg5:0:2000}" == *"Push only in three cases"*"$commitline"* ]]'

record="Each time the user answers a question in which you marked one option as recommended, in the chat or in a dialog, write one private record before you go on. $root/skills/st/record.md says how: read it before the first record, and again after a compaction. When you send your own choice as text to another main session, start it with \"Answer of an agent, not of the user:\"."
recordnext="$record Set each Agent call's description"
check "CS1 orchestrator: the record text one time, in the label line, before the description rule" '[ "$(grep -oF -- "$record" <<<"$sg4" | wc -l)" = 1 ] && grep -F "begin every reply with the label" <<<"$sg4" | grep -qF -- "$recordnext"'

ng="$tmp/nogit"
mkdir -p "$ng/.stratum"
touch "$ng/.stratum/worker"
cs2=$(CLAUDE_PROJECT_DIR="$ng" bash "$root/hooks/st-session-start.sh")
check "CS2 worker with no git repo: the label line and no record.md" '! git -C "$ng" rev-parse 2>/dev/null && grep -qF "begin every reply with the label [Worker]." <<<"$cs2" && ! grep -qF "record.md" <<<"$cs2"'

wkt="$tmp/wkt"
git -C "$proj" worktree add -q --detach "$wkt"
mkdir -p "$wkt/.stratum" "$wkt/sub"
touch "$wkt/.stratum/worker"
CLAUDE_PROJECT_DIR="$wkt" bash "$root/hooks/st-session-start.sh" >/dev/null
cs3=$(CLAUDE_PROJECT_DIR="$wkt/sub" bash "$root/hooks/st-session-start.sh")
check "CS3 subfolder of a worker worktree: the label line and no record.md" '[ -L "$wkt/.stratum/constitution.md" ] && grep -qF "begin every reply with the label" <<<"$cs3" && ! grep -qF "record.md" <<<"$cs3"'

check "CS4 no .stratum, and a subfolder of a normal project: no record.md" '[ ! -e "$noproj/.stratum" ] && [ ! -e "$nost/.stratum" ] && [ -n "$sg4s" ] && ! grep -qF "record.md" <<<"$sg3n$sg4n$sg4ns$sg4s"'
check "CS5 the record text is in the first 2,000 characters of a long output" '[[ "${sg5:0:2000}" == *"$record"* ]]'

nga="$tmp/nogit-approve"; wka="$tmp/wka"
git -C "$proj" worktree add -q --detach "$wka"
mkdir -p "$nga/.stratum/approve" "$wka/.stratum/approve" "$wka/sub"
cs6=$(CLAUDE_PROJECT_DIR="$nga" bash "$root/hooks/st-session-start.sh")
cs6s=$(CLAUDE_PROJECT_DIR="$wka/sub" bash "$root/hooks/st-session-start.sh")
check "CS6 only .stratum/approve, at the top with no git repo: the label line and no record.md" '! git -C "$nga" rev-parse 2>/dev/null && [ ! -e "$nga/.stratum/worker" ] && grep -qF "begin every reply with the label" <<<"$cs6" && ! grep -qF "record.md" <<<"$cs6"'
check "CS6 only .stratum/approve, subfolder of a worktree: the label line and no record.md" '[ ! -e "$wka/.stratum/worker" ] && grep -qF "begin every reply with the label" <<<"$cs6s" && ! grep -qF "record.md" <<<"$cs6s"'

pt="$tmp/pt"; ptc="$pt/xdg/ponytail/config.json"
mkdir -p "$pt/cfg" "$pt/xdg/ponytail"
track() { printf '{"prompt":"%s"}' "$1" | env -i PATH="$PATH" HOME="$pt" CLAUDE_CONFIG_DIR="$pt/cfg" XDG_CONFIG_HOME="$pt/xdg" "${@:2}" node "$root/hooks/ponytail/ponytail-mode-tracker.js"; }
echo banana > "$pt/cfg/.ponytail-active"
pt1=$(track "/st-ponytail")
check "ponytail: an unknown word in the mode flag counts as no mode" '[[ "$pt1" == "PONYTAIL MODE CHANGED"*"level: full"* ]] && ! grep -qF banana <<<"$pt1"'
printf '{"other":"keep",' > "$ptc"; cp "$ptc" "$pt/bad.json"
pt2=$(track "/st-ponytail default lite")
check "ponytail: invalid config.json is kept and the default is reported as not saved" 'cmp -s "$ptc" "$pt/bad.json" && grep -qF "PONYTAIL DEFAULT NOT SAVED" <<<"$pt2"'
echo '{"other":"keep"}' > "$ptc"
track "/st-ponytail default lite" >/dev/null
check "ponytail: a valid config.json keeps its other keys" 'python3 -c "import json,sys; sys.exit(json.load(open(sys.argv[1])) != {\"other\": \"keep\", \"defaultMode\": \"lite\"})" "$ptc"'
if [ "$(id -u)" = 0 ]; then
  echo "skip ponytail: config.json in a read-only folder (root can write there)"
else
  cp "$ptc" "$pt/good.json"
  chmod 555 "$pt/xdg/ponytail"
  pt3=$(track "/st-ponytail default ultra")
  pt4=$(track "/st-ponytail default ultra" QODER_SESSION_ID=s)
  chmod 755 "$pt/xdg/ponytail"
  check "ponytail: a read-only config folder reports the default as not saved, with no path" 'cmp -s "$ptc" "$pt/good.json" && grep -qF "PONYTAIL DEFAULT NOT SAVED" <<<"$pt3" && ! grep -qF -e "DEFAULT SET" -e "$pt" <<<"$pt3"'
  check "ponytail: the same report on Qoder, with the ruleset" 'python3 -c "import json,sys; c=json.loads(sys.argv[1])[\"hookSpecificOutput\"][\"additionalContext\"]; sys.exit(not c.startswith(\"PONYTAIL DEFAULT NOT SAVED\") or \"PONYTAIL MODE ACTIVE\" not in c or sys.argv[2] in c)" "$pt4" "$pt" 2>/dev/null'
fi

exit $fail
