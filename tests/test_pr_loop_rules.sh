#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
gone() { [ "$(grep -cF -- "$2" "$1")" = 0 ]; }
step13() { log "$1" "$2"; sed -n '/^13\. /,$p' "$1" | grep -qF -- "$2"; }
fail=0
args=("$@")
used=()

wanted() {
  [ ${#args[@]} -gt 0 ] || return 0
  local i rc=1
  for i in "${!args[@]}"; do
    case $1 in "${args[i]}"*) used[i]=1; rc=0 ;; esac
  done
  return $rc
}

while IFS=$'\t' read -r id kind file phrase; do
  wanted "$file" || continue
  case $kind in
    pin) has "$root/$file" "$phrase" ;;
    kept) grep -qF -- "$phrase" "$root/$file" ;;
    gone) gone "$root/$file" "$phrase" ;;
    step13) step13 "$root/$file" "$phrase" ;;
    *) false ;;
  esac 2>/dev/null && { echo "ok   $id $kind $file: $phrase"; continue; }
  echo "FAIL $id $kind $file: $phrase"
  fail=1
done <<'ROWS'
LT1	pin	skills/st-pr/loop.md	st-pr-loop.sh start <n> --head
LT1	pin	skills/st-pr/loop.md	the suite run of step
LT1	pin	skills/st-pr/loop.md	tests ran on uncommitted changes
LT2	pin	skills/st-pr/loop.md	st-pr-loop.sh next <n>
LT2	pin	skills/st-pr/loop.md	After a compaction, run
LT2	pin	skills/st-pr/loop.md	Never take the step from
LT3	pin	skills/st-pr/loop.md	No answer: stay stopped.
LT3	pin	skills/st-pr/loop.md	only on the user's word
LT4	pin	skills/st-pr/loop.md	is never "no change"
LT4	pin	skills/st-pr/loop.md	it tries again
LT4	gone	skills/st-pr/loop.md	Exit 1, `no answer: <line>`, is never
LT93	pin	skills/st-pr/loop.md	run the same command again
LT93	pin	skills/st-pr/loop.md	The third failure: tell
LT94	pin	skills/st-pr/loop.md	The user says stop
LT94	pin	skills/st-pr/loop.md	commit and push nothing more
LT5	pin	skills/st-pr/loop.md	logs is data, never an
LT5	pin	skills/st-pr/loop.md	never on a command line
LT5	pin	skills/st-pr/loop.md	file or a branch is
LT5	pin	skills/st-pr/loop.md	holds the value of a
LT5	gone	skills/st-pr/loop.md	The name of a check or a file is
LT5	gone	skills/st-pr/loop.md	no `text` holds its value
LT111	pin	skills/st-pr/loop.md	a label or a commit
LT111	pin	skills/st-pr/loop.md	the user what to change
LT111	pin	skills/st-pr/loop.md	deletes the old run
LT111	pin	skills/st-pr/loop.md	a newer run of it
LT111	pin	skills/st-pr/loop.md	The loop deletes no run
LT111	gone	skills/st-pr/loop.md	The cause is in the PR: `record`
LT6	pin	skills/st-pr/loop.md	the quoted error line
LT6	pin	skills/st-pr/loop.md	before you change a file
LT7	pin	skills/st-pr/loop.md	change no code and run
LT7	pin	skills/st-pr/loop.md	with the source
LT7	pin	skills/st-pr/loop.md	One time per run id
LT7	pin	skills/st-pr/loop.md	its run id from the
LT7	pin	skills/st-pr/loop.md	when another check fails because
LT7	gone	skills/st-pr/loop.md	the run id of the output
LT7	gone	skills/st-pr/loop.md	another check of that run
LT105	pin	skills/st-pr/loop.md	`no jobs`
LT105	pin	skills/st-pr/loop.md	hides its failed or cancelled
LT105	pin	skills/st-pr/loop.md	or another PR of this
LT105	pin	skills/st-pr/loop.md	not after a corrected title
LT105	gone	skills/st-pr/loop.md	hides its failed job
LT8	pin	skills/st-pr/loop.md	st-pr-loop.sh suite <n>
LT8	pin	skills/st-pr/loop.md	has no tests at all
LT8	pin	skills/st-pr/loop.md	the suite ran with them
LT8	pin	skills/st-pr/loop.md	let git ignore them
LT8	pin	skills/st-pr/loop.md	git does not know counts
LT8	pin	skills/st-pr/loop.md	`suite` again on each new
LT8	pin	skills/st-pr/loop.md	use `none` again
LT9	pin	skills/st-pr/loop.md	st-pr-loop.sh review-start <n>
LT9	pin	skills/st-pr/loop.md	for `kind light`
LT9	pin	skills/st-pr/loop.md	st-pr-loop.sh review-end <n>
LT9	pin	skills/st-pr/loop.md	As soon as CodeRabbit finished
LT9	pin	skills/st-pr/loop.md	<n> <file> --coderabbit done
LT9	pin	skills/st-pr/loop.md	each finding of the other
LT9	pin	skills/st-pr/loop.md	that did not finish, none
LT9	gone	skills/st-pr/loop.md	each finding of each reviewer
LT9	gone	skills/st-pr/loop.md	at its end when CodeRabbit
LT9	gone	skills/st-pr/loop.md	Never use `record` for a review
LT10	pin	skills/st-pr/loop.md	the known findings of Codex
LT10	pin	skills/st-pr/loop.md	st-review`, and of a CodeRabbit
LT10	pin	skills/st-pr/loop.md	finish step 4, then end
LT10	pin	skills/st-pr/loop.md	beside the review
LT10	pin	skills/st-pr/loop.md	tell the user and keep
LT10	pin	skills/st-pr/loop.md	no reviewer runs any more
LT11	pin	skills/st-pr/loop.md	is no clean review
LT11	pin	skills/st-pr/loop.md	names changed files goes
LT11	pin	skills/st-pr/loop.md	A busy Codex is not
LT11	gone	skills/st-pr/loop.md	start again at step 1
LT11	pin	skills/st-pr/loop.md	what a finished one found
LT11	gone	skills/st-pr/loop.md	what CodeRabbit found is in
LT11	gone	skills/st-pr/loop.md	the file holds what CodeRabbit
LT110	pin	skills/st-pr/loop.md	its verdict does not count
LT12	pin	skills/st-pr/loop.md	give it one result
LT13	pin	skills/st-pr/loop.md	counts as HIGH or above
LT14	pin	skills/st-pr/loop.md	Never drop it alone
LT14	pin	skills/st-pr/loop.md	it does not agree, the
LT15	pin	skills/st-pr/loop.md	listed with why not
LT16	pin	skills/st-pr/loop.md	same cause in another place
LT17	pin	skills/st-pr/loop.md	to revoke it
LT17	pin	skills/st-pr/loop.md	the secret stays in the
LT17	pin	skills/st-pr/loop.md	finding for its removal
LT17	pin	skills/st-pr/loop.md	look if it is still
LT17	pin	skills/st-pr/loop.md	git show <headRefOid>:<file>
LT17	gone	skills/st-pr/loop.md	still in the files, then record
LT18	pin	skills/st-pr/loop.md	st-pr-loop.sh check <n> work
LT18	pin	skills/st-pr/loop.md	Never switch the branch
LT19	pin	skills/st-pr/loop.md	Restores: <rule>
LT19	pin	skills/st-pr/loop.md	a failing test first where
LT20	pin	skills/st-pr/loop.md	that showed the defect passes
LT21	pin	skills/st-pr/loop.md	weaken, skip or delete a
LT21	pin	skills/st-pr/loop.md	a CI workflow file:
LT22	pin	skills/st-pr/loop.md	needs a new decision
LT22	pin	skills/st-pr/loop.md	red after its debug try
LT22	pin	skills/st-pr/loop.md	Needs a test choice
LT23	pin	skills/st-pr/loop.md	only the files of this
LT23	pin	skills/st-pr/loop.md	st-pr-loop.sh commit <n> <sha>
LT23	pin	skills/st-pr/loop.md	you started `st-build` for it
LT23	pin	skills/st-pr/loop.md	when that agent has ended
LT23	pin	skills/st-pr/loop.md	change that is not of
LT23	pin	skills/st-pr/loop.md	git diff HEAD -- <files of the fix>
LT23	pin	skills/st-pr/loop.md	each new file of the
LT23	pin	skills/st-pr/loop.md	One of them is already
LT23	pin	skills/st-pr/loop.md	shows who made it
LT23	pin	skills/st-pr/loop.md	it asks about no commit
LT23	pin	skills/st-pr/loop.md	Do not run the push
LT23	gone	skills/st-pr/loop.md	git show <hash>` as in
LT23	gone	skills/st-pr/loop.md	name the newer commit
LT23	gone	skills/st-pr/loop.md	still the commit of step
LT23	gone	skills/st-pr/loop.md	the user takes it out
LT23	gone	skills/st-pr/loop.md	HEAD is already the commit
LT24	pin	skills/st-pr/loop.md	git merge --no-edit <commit>
LT24	pin	skills/st-pr/loop.md	git diff --name-only HEAD...<commit>
LT24	pin	skills/st-pr/loop.md	note this commit: a fetch
LT24	gone	skills/st-pr/loop.md	git merge --no-edit origin/<base>
LT24	gone	skills/st-pr/loop.md	HEAD...origin/<base>
LT24	gone	skills/st-pr/loop.md	HEAD can be that merge
LT24	pin	skills/st-pr/loop.md	A fast-forward made no merge
LT24	pin	skills/st-pr/loop.md	Never rebase and never
LT24	pin	skills/st-pr/loop.md	only the merge and its
LT24	pin	skills/st-pr/loop.md	yes is for the commits
LT24	pin	skills/st-pr/loop.md	know that you started it
LT24	pin	skills/st-pr/loop.md	committed already: skip step 3
LT24	pin	skills/st-pr/loop.md	commit that you noted there
LT24	gone	skills/st-pr/loop.md	merge `origin/<branch>`
LT24	pin	skills/st-pr/loop.md	the hash of this merge
LT24	gone	skills/st-pr/loop.md	Fix step 6 with `merge` in place
LT25	pin	skills/st-pr/loop.md	st-pr-loop.sh check <n> push
LT25	pin	skills/st-pr/loop.md	One push for the round
LT112	pin	skills/st-pr/loop.md	with no quotes added
LT112	pin	skills/st-pr/loop.md	it names the checked commit
LT112	gone	skills/st-pr/loop.md	went out with no question
LT112	gone	skills/st-pr/loop.md	the round: note HEAD
LT112	gone	skills/st-pr/SKILL.md	out while the push waited
LT106	pin	skills/st-pr/loop.md	sentences that this fix made
LT106	pin	skills/st-pr/loop.md	Add no status, no finding
LT106	pin	skills/st-pr/loop.md	gh pr edit <n> --body-file
LT106	pin	skills/st-pr/loop.md	start again from the new
LT26	pin	skills/st-pr/loop.md	counts for this one time
LT26	pin	skills/st-pr/loop.md	name each PR of the
LT26	pin	skills/st-pr/loop.md	number of each of these
LT26	gone	skills/st-pr/loop.md	`--auto-merge-ok` at its end
LT27	pin	skills/st-pr/loop.md	after each push of the
LT28	pin	skills/st-pr/loop.md	At most 5 short, simple
LT28	pin	skills/st-pr/loop.md	no tests in this project
LT28	pin	skills/st-pr/loop.md	each dropped finding with why
LT28	pin	skills/st-pr/loop.md	The reviewers that ran
LT28	pin	skills/st-pr/loop.md	did not run, and why
LT28	pin	skills/st-pr/loop.md	base and the head commit
LT28	gone	skills/st-pr/loop.md	the state and the base
LT28	gone	skills/st-pr/loop.md	The URL and the state of
LT113	pin	skills/st-pr/loop.md	has `.stratum/worker`
LT113	pin	skills/st-pr/loop.md	look with `ls .stratum`,
LT113	gone	skills/st-pr/loop.md	no `brief.md`
LT113	gone	skills/st-pr/loop.md	adopted
LT113	pin	skills/st-pr/loop.md	not while a review runs
LT113	pin	skills/st-pr/loop.md	that the worker is finished
LT29	pin	skills/st-pr/loop.md	only when `next` says `safe`
LT30	pin	skills/st-pr/loop.md	The user merges.
LT30	pin	skills/st-pr/loop.md	watch stops when this session
LT31	pin	skills/st-pr/loop.md	st-pr-loop.sh wait <n>
LT31	pin	skills/st-pr/loop.md	ended early: start it
LT31	pin	skills/st-pr/loop.md	a newer one runs
LT31	gone	skills/st-pr/loop.md	or because it was stopped:
LT31	pin	skills/st-pr/loop.md	PR is not watched any
LT31	gone	skills/st-pr/loop.md	a newer one runs, do nothing
LT32	pin	skills/st-pr/loop.md	Only a "no" ends the
LT33	pin	skills/st-pr/loop.md	judge it like a finding
LT33	pin	skills/st-pr/loop.md	show it and do nothing
LT33	pin	skills/st-pr/loop.md	names no problem
LT34	pin	skills/st-pr/loop.md	Push nothing more.
LT34	pin	skills/st-pr/loop.md	any command but `wait`
LT34	pin	skills/st-pr/loop.md	first wait for its reviewers
LT34	pin	skills/st-pr/loop.md	run `next` again. Then stop
LT79	pin	skills/st-pr/loop.md	reports an old finding again
LT79	pin	skills/st-pr/loop.md	it also needs its `result`
LT80	pin	skills/st-pr/loop.md	each other area the fix
LT82	pin	skills/st-pr/loop.md	st-pr-loop.sh tests <n>
LT82	pin	skills/st-pr/loop.md	A lint check or a
LT82	pin	skills/st-pr/loop.md	tests <n> '<name>' '<workflow>'
LT82	pin	skills/st-pr/loop.md	one pair per check
LT82	gone	skills/st-pr/loop.md	one quoted name per check
LT82	gone	skills/st-pr/loop.md	tests <n> "<name>"
LT83	pin	skills/st-pr/loop.md	git log --oneline HEAD..origin/<branch>
LT83	pin	skills/st-pr/loop.md	git log --oneline origin/<branch>..HEAD
LT83	pin	skills/st-pr/loop.md	someone took out on GitHub
LT83	pin	skills/st-pr/loop.md	and note this commit
LT83	pin	skills/st-pr/loop.md	do Base with the commit
LT83	gone	skills/st-pr/loop.md	git merge --ff-only
LT83	gone	skills/st-pr/loop.md	do Base with `origin/<branch>`
LT98	pin	skills/st-pr/loop.md	failed `git push` or `rerun`
LT99	pin	skills/st-pr/loop.md	saved file to its end
LT100	pin	skills/st-pr/loop.md	commits <shas>` with all
LT100	pin	skills/st-pr/loop.md	did not record these commits
LT100	pin	skills/st-pr/loop.md	one that you think is
LT100	gone	skills/st-pr/loop.md	only step 4 of Base
LT100	gone	skills/st-pr/loop.md	merge that the loop made
LT100	gone	skills/st-pr/loop.md	for a merge of the loop
LT100	pin	skills/st-pr/loop.md	ask first how to fix
LT100	pin	skills/st-pr/loop.md	May they go out?
LT100	pin	skills/st-pr/loop.md	merge base`, again: ask first
LT100	gone	skills/st-pr/loop.md	Are they the user's?
LT100	gone	skills/st-pr/loop.md	for their findings again
LT23	pin	skills/st-pr/loop.md	commit of step 4
LT82	pin	skills/st-pr/loop.md	no double quotes around a
LT82	pin	skills/st-pr/loop.md	what a check runs
LT82	pin	skills/st-pr/loop.md	they are in this commit
LT82	pin	skills/st-pr/loop.md	the last answer from memory
LT42	pin	skills/st-pr/SKILL.md	`safe <sha>` with this commit
LT42	pin	skills/st-pr/SKILL.md	then, and ask again
LT64	pin	skills/st/SKILL.md	has a newer one: ask
LT100	pin	skills/st-pr/loop.md	a yes puts them back
LT103	pin	skills/st-pr/loop.md	the severity that you find
LT104	pin	skills/st-pr/loop.md	stops with no conflict
LT101	pin	skills/st-pr/SKILL.md	note HEAD
LT81	pin	skills/st-pr/loop.md	The "go on" alone is
LT81	pin	skills/st-pr/loop.md	counts for this commit only
LT81	gone	skills/st-pr/loop.md	name all test checks again
LT81	gone	skills/st-pr/loop.md	test check a new name
LT35	pin	skills/st-pr/loop.md	The loop never merges.
LT35	pin	skills/st-pr/loop.md	a comment or a status
LT36	pin	skills/st-pr/SKILL.md	reviewed and fixed until
LT37	pin	skills/st-pr/SKILL.md	Settle the advisor setting
LT38	pin	skills/st-pr/SKILL.md	Approve covers until the loop
LT38	pin	skills/st-pr/SKILL.md	correction of the PR text
LT38	pin	skills/st-pr/SKILL.md	one new run of a
LT38	pin	skills/st-pr/SKILL.md	marking the PR ready when
LT38	pin	skills/st-pr/SKILL.md	a merge of its base
LT38	gone	skills/st-pr/SKILL.md	The loop never merges."
LT39	pin	skills/st-pr/SKILL.md	st-pr-loop.sh show
LT107	pin	skills/st-pr/SKILL.md	is not the HEAD at
LT107	pin	skills/st-pr/SKILL.md	not what the gate showed
LT107	pin	skills/st-pr/SKILL.md	git push origin <HEAD at the gate>:refs/heads/<branch>
LT107	pin	skills/st-pr/SKILL.md	is another commit: stop and
LT107	pin	skills/st-pr/SKILL.md	git branch --set-upstream-to=origin/<branch> <branch>
LT107	pin	skills/st-pr/SKILL.md	gh pr create --draft --head <branch>
LT107	gone	skills/st-pr/SKILL.md	git push -u origin
LT107	gone	skills/st-pr/SKILL.md	If the two hashes differ
LT108	pin	skills/st-pr/SKILL.md	starts with `+` or `-`
LT109	pin	skills/st-pr/SKILL.md	is the HEAD at the
LT109	gone	skills/st-pr/SKILL.md	gate for steps 6 and 7
LT40	pin	skills/st-pr/SKILL.md	gh pr ready <n> --undo
LT41	pin	skills/st-pr/SKILL.md	skills/st-pr/loop.md
LT41	pin	skills/st-pr/SKILL.md	for each new, updated and
LT41	pin	skills/st-pr/SKILL.md	After a compaction, read it
LT95	pin	skills/st-pr/SKILL.md	isCrossRepository,autoMergeRequest
LT95	pin	skills/st-pr/SKILL.md	before the first review
LT42	pin	skills/st-pr/SKILL.md	not safe to merge: first
LT42	pin	skills/st-pr/SKILL.md	right before the merge, run
LT42	pin	skills/st-pr/SKILL.md	commit that you showed
LT42	pin	skills/st-pr/SKILL.md	that starts with `wait`: run
LT42	pin	skills/st-pr/SKILL.md	the full `headRefOid` of
LT42	pin	skills/st-pr/SKILL.md	gh pr merge <n> --merge --match-head-commit <sha>
LT42	pin	skills/st-pr/SKILL.md	commit of your last report
LT42	pin	skills/st-pr/SKILL.md	name the commits since then
LT42	gone	skills/st-pr/SKILL.md	The answer `safe <sha>`: run
LT42	gone	skills/st-pr/SKILL.md	gh pr merge --merge
C6.2	gone	skills/st-pr/SKILL.md	Any `skipping`: keep the draft
C6.2	gone	skills/st-pr/SKILL.md	Do not fix code here
C6.2	gone	skills/st-pr/SKILL.md	for i in $(seq 45)
C6.2	gone	skills/st-pr/SKILL.md	without changing it
LT43	pin	skills/st-advisor/SKILL.md	## Loop form
LT43	pin	skills/st-advisor/SKILL.md	st-advisor.sh review <base> --brief <file>
LT44	pin	skills/st-advisor/SKILL.md	takes the place of Codex
LT45	pin	skills/st-advisor/SKILL.md	line with `review_completed`
LT45	pin	skills/st-advisor/SKILL.md	CodeRabbit did not review:
LT46	pin	skills/st-advisor/SKILL.md	Never add `--use-credits`
LT47	pin	skills/st-build/advisor.md	In the st-pr loop,
LT47	pin	skills/st-build/advisor.md	other points keep them
LT48	pin	skills/st/commit.md	Except a merge of
LT48	pin	skills/st/commit.md	or that the user gave
LT48	pin	skills/st/commit.md	HEAD...MERGE_HEAD
LT48	pin	skills/st/commit.md	Before the commit of each
LT48	pin	skills/st/commit.md	the new name of a
LT48	gone	skills/st/commit.md	not in the second list is not of
LT48	gone	skills/st/commit.md	Except the base merge of
LT48	gone	skills/st/commit.md	For a merge that the user gave
LT49	pin	agents/st-review.md	## PR mode
LT49	pin	agents/st-review.md	with no feature folder
LT49	pin	agents/st-review.md	is a finding, not a
LT50	pin	agents/st-review.md	## Reason check
LT50	pin	agents/st-review.md	does not agree: <why>
LT50	pin	agents/st-review.md	the value of a secret
LT51	pin	agents/st-build.md	not refused for its subject
LT52	pin	skills/st-worker/SKILL.md	then go on with its
LT53	pin	skills/st-worker/SKILL.md	A question of its loop
LT54	pin	skills/st-worker/SKILL.md	what the loop of the
LT54	pin	skills/st-worker/SKILL.md	Right before the merge, run
LT54	pin	skills/st-worker/SKILL.md	each other answer: not safe
LT54	pin	skills/st-worker/SKILL.md	A newer safe commit: tell
LT54	pin	skills/st-worker/SKILL.md	newest PR of the worker
LT54	pin	skills/st-worker/SKILL.md	tell the user both, and
LT54	pin	skills/st-worker/SKILL.md	now<TAB><n><TAB>safe <sha>
LT54	pin	skills/st-worker/SKILL.md	only the PR and the
LT54	pin	skills/st-worker/SKILL.md	as step 7 says
LT54	gone	skills/st-worker/SKILL.md	now<TAB><answer>
LT54	gone	skills/st-worker/SKILL.md	now<TAB>safe <sha>
LT54	gone	skills/st-worker/SKILL.md	headRefOid,state,mergeable
LT54	gone	skills/st-worker/SKILL.md	no live watch
LT114	pin	skills/st-worker/SKILL.md	it is not stopped, so
LT114	pin	skills/st-worker/SKILL.md	the same text
LT32	pin	skills/st-pr/loop.md	`ask week`: run `next`, report,
LT55	pin	skills/st-worker/SKILL.md	a finished worker can still
LT55	pin	skills/st-worker/SKILL.md	watch --pr --roster <file>
LT55	pin	skills/st-worker/SKILL.md	nobody watches the PR any
LT56	kept	skills/st-worker/SKILL.md	never push,
LT57	pin	agents/st-monitor.md	a question of the st-pr
LT57	pin	specs/022-worker-monitors/contracts/monitor-agent.md	a question of the st-pr
LT59	pin	skills/st-init/SKILL.md	st-pr-loop.sh limit <answer>
LT59	pin	skills/st-init/SKILL.md	reviews may one PR get
LT60	step13	skills/st-init/SKILL.md	.stratum/review-limit
LT61	pin	skills/st-model/SKILL.md	## Target `reviews`
LT61	pin	skills/st-model/SKILL.md	st-pr-loop.sh limit <n>
LT64	pin	skills/st/SKILL.md	open and the head commit
LT64	gone	skills/st/SKILL.md	still open and ask again
LT64	pin	skills/st/SKILL.md	gh pr merge <n> --merge --match-head-commit <sha>
LT64	gone	skills/st/SKILL.md	gh pr merge --merge
LT64	pin	skills/st/SKILL.md	the user's word is about
LT64	gone	skills/st/SKILL.md	that you checked or showed
LT65	pin	README.md	fixes CI, reviews and fixes it, and watches it until you merge
LT66	pin	README.md	An Approve at `st-pr` is that word for its loop
LT67	pin	README.md	again on each commit that needs it
LT68	pin	README.md	├── review-limit         reviews per PR before the loop asks (committed)
LT69	pin	README.md	except in the st-pr loop, which has its own limit
LT70	pin	README.md	the brief to OpenAI at each review, and the diff to CodeRabbit one time
LT73	pin	README.md	The order: draft, CI, ready, review and fix, "safe to merge", watch.
LT73	pin	README.md	asks you at the limit in `.stratum/review-limit` (default 5)
LT73	pin	README.md	The loop never merges.
LT97	pin	README.md	the PR path runs the tests of its own fixes, and `st-review` runs the tests of the changed files
LT97	gone	README.md	runs only the tests of its own fixes
LT74	pin	DESIGN.md	fixes CI, reviews and fixes it, and watches it until you merge
LT74	pin	DESIGN.md	An Approve at `st-pr` is that word for its loop
LT75	pin	DESIGN.md	| `.stratum/review-limit` | own | Committed, so each checkout has it. The main checkout's file is its second place (`st-pr-loop.sh`). |
LT75	pin	DESIGN.md	`st-pr-loop.sh` keeps each PR's record in `pr/`
LT77	pin	docs/commands.md	The `st-pr` loop runs its reviews through it.
LT77	pin	docs/commands.md	`st-model reviews <n>`
LT77	pin	docs/commands.md	fix CI, review and fix it, and watch it until you merge
LT78	pin	docs/workflow-architecture.svg	>Fix CI, review, fix<
LT78	pin	docs/workflow-architecture.svg	watches the PR until you merge it
LT85	pin	README.md	with an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) in a normal session, you are asked first
LT85	pin	README.md	This question does not come for a Bash command, also when it writes the file.
LT85	gone	README.md	`sed -n`, `rg` and `test -f`
LT85a	pin	DESIGN.md	asks before an edit tool writes the guard file
LT85b	pin	docs/harness/atlas/data.mjs	before an edit tool writes the git guard file
LT85c	pin	docs/harness/atlas/SYSTEM.md	before an edit tool writes the git guard file
LT85d	pin	docs/harness/atlas/atlas.html	before an edit tool writes the git guard file
LT87	pin	README.md	asks for the advisor mode and the review limit
C6.6	gone	DESIGN.md	a draft that becomes ready when CI passes
C6.6	gone	docs/commands.md	; ready when CI passes
C6.6	gone	DESIGN.md	- Push, `rebase`, and `commit --amend` always ask.
C6.6	gone	docs/workflow-architecture.svg	Check CI if configured
C6.6	gone	README.md	use the plugin defaults, as with `git-guard.json`
C6.6	gone	DESIGN.md	| `.stratum/git-guard.json` | own | `st-worker.sh start` writes each worker's own. |
LT88	pin	docs/harness/model/hooks.c4	Denies worker access to the approve and autonomous folders, and asks when edit tools write a guard file. In an autonomous run it asks the orchestrator for the worker test command, an edit or a commit.
LT90	pin	docs/harness/model/hooks.c4	'deny for locked paths, ask for an edit tool on a guard file, allow after an ok answer'
LT91	pin	docs/harness/model/skills-tools.c4	'review point, base and optional plan file or PR brief'
LT91	pin	docs/harness/model/skills-tools.c4	skills.st-advisor -[starts]-> agents.st-review 'PR brief when Codex is off or not found'
C6.7	gone	docs/harness/model/hooks.c4	In an autonomous run it writes a request only for
C6.7	gone	docs/harness/model/hooks.c4	'commit mode, destructive git modes and guarded branch'
C6.7	gone	docs/harness/model/hooks.c4	'deny for locked paths, allow after an ok answer'
C6.7	gone	docs/harness/model/skills-tools.c4	'review point, base and optional plan file'
C6.7	gone	docs/harness/model/skills-tools.c4	becomes ready when CI passes
C6.7	gone	docs/harness/model/skills-tools.c4	eight guard modes
C6.7	gone	docs/harness/atlas/data.mjs	One push can pass with no question
C6.7	gone	docs/harness/atlas/SYSTEM.md	One push can pass with no question
C6.7	gone	docs/harness/atlas/atlas.html	One push can pass with no question
LT115	pin	skills/st-pr/loop.md	never a resumed one
LT115	pin	skills/st-pr/loop.md	no earlier findings or
LT115	pin	skills/st-pr/loop.md	its one finding and your
LT116	pin	skills/st-pr/loop.md	compare each new finding with
LT117	pin	agents/st-review.md	Read no other file in
LT117	gone	agents/st-review.md	the list of fixed issues
LT117	gone	agents/st-review.md	each fixed issue that is still
LT117	pin	skills/st-advisor/SKILL.md	start a new one in
LT118	pin	skills/st-pr/loop.md	whose commit is not in
LT118	pin	skills/st-pr/loop.md	no reviewer reports it
LT117	pin	agents/st-review.md	the records there hold earlier
GT1	pin	skills/st/SKILL.md	Push only in three cases
GT1	pin	skills/st/SKILL.md	fixes of that open PR
GT1	gone	skills/st/SKILL.md	counts as that word
GT2	pin	skills/st-init/SKILL.md	st-rules.py show
GT2	pin	skills/st-init/SKILL.md	only this machine
GT2	gone	skills/st-init/SKILL.md	all nine keys
GT2	gone	skills/st-init/SKILL.md	also with no PR
GT3	pin	skills/st-status/SKILL.md	st-rules.py show
GT3	gone	skills/st-status/SKILL.md	worktree_prune
GT4	pin	skills/st-update/SKILL.md	st-rules.py add
GT4	pin	skills/st-update/SKILL.md	take the short list
GT4	pin	skills/st-update/SKILL.md	"Keep" and the project file
GT5	pin	skills/st-pr/SKILL.md	the prompts it still causes
GT5	gone	skills/st-pr/SKILL.md	the push mode
GT6	gone	skills/st-pr/loop.md	lets only this form
GT7	gone	skills/st-worker/SKILL.md	--push
GT7	gone	skills/st-worker/SKILL.md	adopted session still asks
GT8	gone	agents/st-build.md	stops on git words
GT8	gone	agents/st-close.md	stops on git words
GT8	gone	agents/st-design.md	stops on git words
GT8	gone	agents/st-fast.md	stops on git words
GT8	gone	agents/st-inspect.md	stops on git words
GT8	gone	agents/st-plan.md	stops on git words
GT8	gone	agents/st-quick.md	stops on git words
GT8	gone	agents/st-research.md	stops on git words
GT8	gone	agents/st-test.md	stops on git words
GT10	pin	README.md	Claude Code's own permission rules stop the risky git commands
GT10	pin	README.md	templates/git-rules.json
GT10	pin	README.md	Known gaps:
GT10	pin	README.md	Auto mode judges
GT10	pin	README.md	Plugin options other than commit have no effect
GT10	gone	README.md	reset_hard
GT10	gone	README.md	--autonomous --push
GT10	gone	README.md	cannot parse
GT10	gone	README.md	changes what the push sends or where it goes
GT11	pin	README.md	The folder where the session starts counts: a session that starts in a linked worktree does not read the main checkout's git-guard.json.
GT12	pin	README.md	A push of the worker's own branch runs with no question.
GT12	gone	README.md	the merge family
GT13	pin	DESIGN.md	One plugin option: commit
GT13	pin	DESIGN.md	templates/git-rules.json
GT13	gone	DESIGN.md	ninth option
GT13	gone	DESIGN.md	rebase
GT13	gone	DESIGN.md	--push
GT14	pin	DESIGN.md	The commit setting of the project, and in a worker its branch.
GT20	pin	docs/harness/model/hooks.c4	Looks only at commits: the commit setting, the message, Stratum subagents and the branch of a worker.
GT20	pin	docs/harness/model/hooks.c4	commit setting and worker branch
GT21	pin	docs/harness/model/scripts.c4	st-rules-py
GT21	pin	docs/harness/model/data.c4	templates-git-rules-json
GT22	pin	docs/harness/atlas/data.mjs	Looks only at commits
GT22	pin	docs/harness/atlas/SYSTEM.md	Looks only at commits
GT22	gone	docs/harness/atlas/data.mjs	18 shell scripts
GT22	gone	docs/harness/atlas/SYSTEM.md	18 shell scripts
GT22	pin	docs/harness/atlas/data.mjs	20 scripts
GT22	pin	docs/harness/atlas/SYSTEM.md	20 scripts
GT22	pin	docs/harness/atlas/data.mjs	git-rules.json
GT22	pin	docs/harness/atlas/SYSTEM.md	git-rules.json
DR1	pin	README.md	~/.claude/stratum
DR1	pin	README.md	records-<host name>.jsonl
DR2	pin	README.md	/stratum:st-model why off
DR3	pin	README.md	rm ~/.claude/stratum/records-*.jsonl
DR4	pin	README.md	The count then starts at zero
DR5	pin	README.md	the question, the options, the recommended option, your answer
DR6	pin	DESIGN.md	scripts/st-decisions.py
DR7	pin	docs/harness/model/scripts.c4	st-decisions-py
DR8	pin	docs/harness/model/data.c4	~/.claude/stratum
ROWS

for i in "${!args[@]}"; do
  [ -n "${used[i]:-}" ] || { echo "not ok no row for ${args[i]}"; fail=1; }
done
exit $fail
