#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
rows() {
  cur=""; ok=1
  while IFS=$'\t' read -r name mode file phrase; do
    if [ "$name" != "$cur" ]; then
      [ -n "$cur" ] && check "FR-027 $cur" "[ $ok = 1 ]"
      cur=$name; ok=1
    fi
    if [ "$mode" = gone ]; then
      for f in "$root"/$file; do
        [ -f "$f" ] && ! sed 's/\\`/`/g' "$f" | grep -qF -- "$phrase" || ok=0
      done
    else
      log "$root/$file" "$phrase"
      [ -f "$root/$file" ] && sed 's/\\`/`/g' "$root/$file" | grep -qF -- "$phrase" || ok=0
    fi
  done
  [ -n "$cur" ] && check "FR-027 $cur" "[ $ok = 1 ]"
}
rows <<'EOF'
row 2	gone	skills/st-worker/SKILL.md	a tool permission for the task's own command
row 3	gone	skills/st-worker/SKILL.md	The build loop (/stratum:st-build) does not use workers.
row 4	gone	skills/st-build/SKILL.md	merge it into `main`
row 5	gone	skills/st-build/advisor.md	consult the advisor if one is set (`/advisor`) on the feature's full
row 6	gone	skills/st-build/advisor.md	It runs at two points
row 7	gone	skills/st-build/advisor.md	Then run the same point once more on the changed input.
row 8	gone	skills/st-build/advisor.md	The mode comes from `.stratum/advisor.json` (`codex`, `both` or `off`).
row 12	gone	skills/st-plan/SKILL.md	then offer GitHub issues
row 12	gone	skills/*/SKILL.md	Make GitHub issues from the tasks?
row 13	has	skills/st-plan/SKILL.md	every task names its exact
row 13	has	skills/st-plan/SKILL.md	no two `[P]` tasks
row 13	has	skills/st-plan/SKILL.md	every `[P]` task names the
row 13	has	skills/st-plan/SKILL.md	every `[screen]` task has
row 14	gone	skills/st-full/SKILL.md	(asks: make GitHub issues?)
row 16	has	skills/st/SKILL.md	Write each small decision
row 16	has	skills/st/SKILL.md	At each story review,
row 16	has	skills/st/SKILL.md	advisor sends to the user
row 16	has	skills/st/SKILL.md	undone if the user says
row 17	gone	skills/st/SKILL.md	or at the `st-plan` question
row 19	has	skills/st-fast/SKILL.md	small-decision list to `/advisor`
row 19	has	skills/st-fast/SKILL.md	it sends to the user
row 19	has	skills/st-fast/SKILL.md	undone if the user says
row 20	has	skills/st-init/SKILL.md	test red after 2 tries
row 21	gone	skills/st-sync/SKILL.md	Run the tests in `tests/` and report the result.
row 22	gone	agents/st-build.md	Then run the other tests that cover the files you touched.
row 22	gone	agents/st-build.md	design brief
row 25	gone	agents/st-plan.md	Mark tasks that touch no common file `[P]`.
row 26	gone	procedures/tasks.md	**[P] marker**: Include ONLY if task is parallelizable
row 27	gone	templates/tasks.md	- [P] tasks = different files, no dependencies
row 27	gone	templates/tasks.md	Can run in parallel (different files, no dependencies)
row 28	has	README.md	`{"mode": "auto"}` (the default when the file has no `mode`): the risk level picks the advisors at each point.
row 29	has	scripts/st-worker.sh	- Test lock: if your task is marked [lock], run its test command as `bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'`, with the plugin root of the Stratum plugin, as a Bash call with timeout 600000 ms. Never write a wait loop of your own. On `lock: waited ... ran nothing` (exit 75), run the same command again, at most 2 more times. A lock timeout is not a try. After the third timeout, stop and report the line.
row 30	has	skills/st/SKILL.md	Write or Edit tool, never
row 30	has	skills/st/SKILL.md	with a shell write
row 31	has	skills/st/SKILL.md	`bash <plugin root>/scripts/st-shell-writes.sh <the lane's output file>`
row 31	has	skills/st/SKILL.md	match sends the lane back
row 31	has	skills/st/SKILL.md	only when the command writes
row 31	has	skills/st/SKILL.md	and read each printed
row 32	has	skills/st/SKILL.md	While an advisor point runs,
row 32	has	skills/st/SKILL.md	starts after the
row 33	has	skills/st-build/advisor.md	HEAD changed during the review
row 34	has	skills/st/SKILL.md	on its new lines only:
row 34	has	skills/st/SKILL.md	before you send it back,
row 35	has	skills/st-build/SKILL.md	`bash <plugin root>/scripts/st-shell-writes.sh <the agent's output file>`
row 35	has	skills/st-build/SKILL.md	Send it back to `st-build`
row 35	has	skills/st-build/SKILL.md	only when the command writes
row 35	has	skills/st-build/SKILL.md	and read each printed
row 36	has	skills/st-build/SKILL.md	on its new lines only:
row 36	has	skills/st-build/SKILL.md	before you send it back,
row 37	has	scripts/st-shell-writes.sh	# ponytail: the redirect check covers only cat, echo and printf; upgrade when a lane is seen to write with another command
row 38	has	skills/st/SKILL.md	## 4. Run grants
row 38	has	skills/st/SKILL.md	from words the user typed
row 38	has	skills/st/SKILL.md	never ask an agent to
row 38	has	skills/st/SKILL.md	with its straight double quotes
row 39	has	skills/st/SKILL.md	offer no "commit auto" anywhere
row 40	has	skills/st/SKILL.md	Floor stops, always:
row 40	has	skills/st/SKILL.md	User stops, on unless
row 40	has	skills/st/SKILL.md	leaves both on.
row 41	has	skills/st/SKILL.md	(<YYYY-MM-DD>, auto gates)
row 41	has	skills/st/SKILL.md	Undo a choice the user
row 42	has	skills/st-fast/SKILL.md	or "yes, commit auto"
row 42	has	skills/st-fast/SKILL.md	verdict is the review,
row 43	has	skills/st-plan/SKILL.md	do not grill: for each
row 43	has	skills/st-plan/SKILL.md	With no advisor set,
row 44	has	skills/st-inspect/SKILL.md	or "yes, commit auto"
row 44	has	skills/st-inspect/SKILL.md	verdict BLOCKED and a stale
row 44	has	skills/st-inspect/SKILL.md	A `WAIVED` line does not
row 45	has	skills/st-define/SKILL.md	Last question: answer
row 45	has	skills/st-define/SKILL.md	With no offer, skip it.
row 45	has	skills/st-define/SKILL.md	stop under auto gates too.
row 46	has	skills/st/SKILL.md	ends the run grants.
row 46	has	skills/st/SKILL.md	never applies in the Quick
row 46	has	skills/st/SKILL.md	the Inspect verdict is BLOCKED
row 46	has	skills/st/SKILL.md	says to stop, names
row 46	has	skills/st/SKILL.md	never in a dialog (AskUserQuestion)
row 46	has	skills/st/SKILL.md	Never add the line to
row 47	has	skills/st/SKILL.md	latest `Stratum: auto gates` note
row 47	has	skills/st/SKILL.md	never read the gates field
row 48	has	skills/st-define/SKILL.md	has not said `Stratum: auto
row 49	has	skills/st-define/SKILL.md	Offer "commit auto" when the
row 50	has	skills/st/SKILL.md	st-phase.py --gates
EOF
check "FR-027 row 32 items" '(f=$root/skills/st/SKILL.md; for i in "make no commit" "start no lane" "no file in the review"; do log "$f" "$i" item; grep -F -- "While an advisor point runs," "$f" | grep -qF -- "$i" || exit 1; done)'
pin() { local f=$1 p=$2; log "$root/$f" "$p"; check "D6 $f: $p" 'grep -qF -- "$p" "$root/$f"'; }
for s in st st-build st-close st-constitution st-define st-design st-fast st-inspect st-plan st-quick st-worker; do pin "skills/$s/SKILL.md" skills/st/commit.md; done
pin skills/st-quick/goal.md skills/st/commit.md
while IFS= read -r p; do pin skills/st/commit.md "$p"; done <<'EOF'
git status --untracked-files=all
compare it with the list
outside the list stays out
Then end the command of
file stays staged and out
Never unstage it
listed file with no change
git diff HEAD --check
cherry-pick or a rebase is
':(literal)<path>'
start no agent for them
git add <path> <path> && git commit -m '<subject>' -m '<body>'
one Bash call from the
git log -1 --name-status
show exactly the listed files
commit hook: name it to
EOF
for s in st-build st-close st-worker; do check "D6 $s: two commit.md pointers" '[ "$(grep -oF -- skills/st/commit.md "$root/skills/$s/SKILL.md" | wc -l)" = 2 ]'; done
pin skills/st-build/SKILL.md 'Start it as `general-purpose`'
pin agents/st-git.md "In a lane the orchestrator"
pin agents/st-git.md "Use only when /stratum:st-git starts"
check "D6 st-git description names no lane task" '! grep -m1 "^description:" "$root/agents/st-git.md" | grep -qiE "(after|for) (each|every)|only agent that commits"'
check "D6 no other skill names the st-git agent" '! (cd "$root" && grep -rF --exclude-dir=st-git -- st-git skills) | grep -v "^skills/st-model/SKILL.md:Agents: " | sed "s,agents/st-git\.md,,g; s,hooks/st-git-guard\.py,,g" | grep -qF -- st-git'
exit $fail
