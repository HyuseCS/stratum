#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
skill="${ST_PR_SKILL:-$root/skills/st-pr/SKILL.md}"
wf="$(dirname "$skill")/workflow.md"
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
fail=0

rows() {
  while IFS=$'\t' read -r name phrase; do
    if has "$1" "$phrase" 2>/dev/null; then
      echo "ok   $name"
    else
      echo "FAIL $name: $phrase"
      fail=1
    fi
  done
}

rows "$wf" <<'EOF'
FR-002 script	Call `Workflow({name: "stratum:pr", args})`.
FR-005 read-only	git status --porcelain --untracked-files=all
FR-006 blocked	`blocked` is true: show
FR-006 no push	Nothing is pushed.
FR-010 args	JSON object, not a string
L11 background	wait for its task notification.
L11 in progress	Never start a second run
L11 no result	it returns no `bodyPath`
L11 fallback	run steps 2 to 4
review M fallback tests	as its Tests fact
review G3 tests evidence	lists at least one command
review F5 stop	show the difference and stop
review F5 before	difference and stop before
review F6 stale body	Delete `<scratchpad>/pr-body.md` if it exists.
review C3 diff hash	git diff HEAD | sha256sum
review C3 untracked hash	`sha256sum` of each `??` path
review F8 gate	go to `## 5. Gate`
review M workflow dirty	`git status` output from 1
029-FR-006 ci arg	and `ci`: `true` when
EOF

rows "$skill" <<'EOF'
FR-002 commits	more than 30 commits
FR-002 files	more than 40 changed files
FR-002 file	Read `<plugin root>/skills/st-pr/workflow.md`
FR-002 no file	When the read fails,
FR-002 ultracode	the latest system-reminder about Ultracode
FR-003 current	Else take the current path:
FR-003 steps	path: steps 2 to 4.
FR-004 message	counts and the Ultracode state
029-FR-006 ci rule	the event this run causes:
review H head workflows	workflow files that HEAD holds
review H3 target	`pull_request_target` does not count,
review H3 no types	filter covers all three.
review G1 full tree	--name-only --full-tree HEAD
review F3 no push	pushes no commit and causes
review M redact	in a noted command as
029-FR-006 ci line	`CI: yes` or `CI: no`
029-FR-006 ci check	CI is the check.
029-FR-006 ci tests	run no tests.
029-FR-007 app checks	report checks from an app
029-FR-007 first look	6 polls and one last
review H1 exit 0	Exit 0 is a check.
review H1 no check	one line that starts
review H1 error	keep the draft, report the
review M3 dirty	pushes HEAD, not the working
review L dirty ci	working folder: with `CI: no`,
review H all pass	Every check `pass`: New PR
review H any skipping	Any `skipping`: keep the draft
029-FR-007 none ready	No check by then:
029-FR-007 pending	Any `fail`, `cancel` or `pending`
033-FR-006 newest first	lists the newest first.
033-FR-006 base only	whose `baseRefName` is the base
033-FR-006 other bases	Name each other PR
033-FR-006 other line	its number, base and state
033-FR-006 left alone	and leave it alone.
033-FR-006 closed	the newest one is closed:
033-FR-006 merged	the newest one is merged:
033-FR-006 merged no ask	ask nothing about the merged
033-FR-006 none	No PR counts: open
033-FR-006 step 6 new	also after a merged PR:
033-FR-006 count list	Of the PRs that count:
033-FR-006 squash head	HEAD is its `headRefOid`,
033-FR-006 squash stop	no commit after the merge;
033-FR-006 close cmd	- close and new:
033-R2 fork fields	headRepositoryOwner,isCrossRepository
033-R2 same repo	`isCrossRepository` is false
033-R2 limit	--limit 200
033-R2 push note	push also updates that PR
033-R3 push alone	Bash command of its own,
033-R3 nothing around	nothing before or after it.
033-R3 fetch next	compare in the next command.
033-R4 origin repo	git remote get-url origin
033-R4 differ stop	When they differ, stop
033-R4 set default	`gh repo set-default <origin repo>`
033-R4 open list	--head <branch> --state open
033-R4 closed list	closed and merged PRs only.
033-R4 named once	PR is named one time.
EOF

log "$wf" "stop before the gate" item
if grep -F -- '`blocked` is true: show' "$wf" | grep -qF -- "stop before the gate"; then echo "ok   FR-006 blocked stop"; else echo "FAIL FR-006 blocked stop"; fail=1; fi

if ! grep -qF -- 'create without `--draft`' "$skill"; then echo "ok   029-FR-007 draft first"; else echo "FAIL 029-FR-007 draft first"; fail=1; fi

if ! grep -qF -- 'If a PR exists,' "$skill"; then echo "ok   033-FR-006 old step 4 gone"; else echo "FAIL 033-FR-006 old step 4 gone"; fail=1; fi

if ! grep -qF -- '- closed PR: reopen' "$skill"; then echo "ok   033-FR-006 old closed line gone"; else echo "FAIL 033-FR-006 old closed line gone"; fail=1; fi

exit $fail
