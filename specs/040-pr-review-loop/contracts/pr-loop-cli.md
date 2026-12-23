# Contract C1: scripts/st-pr-loop.sh

`bash <plugin root>/scripts/st-pr-loop.sh <command> ...`, run from the PR branch's checkout. Record and field names: `../data-model.md`. Case IDs `PL<n>` are in `tests/test_pr_loop.sh`, `PW<n>` in `tests/test_pr_watch.sh`. Both run the real script with a fake `gh`, a fake `sleep` on PATH and real git repos. The fakes read files, so a test changes the PR by a change of a file. A test changes a time by a change of the record.

## Exit codes and output

The first line of the output is the answer. More lines are facts for the session.

| Exit | Meaning |
|------|---------|
| 0 | Go on. The first line says what to do or what was done |
| 1 | `no answer: <line>`: GitHub, git or a file gave an error. Never read as "no change" (FR-032) |
| 2 | `usage: ...` or `refused: <why>`. Nothing was written |
| 3 | `ask <what>`: stop and ask the user |
| 4 | `end <what>`: the loop is over |

## Commands

| Command | What it does | FR |
|---------|--------------|----|
| `limit` | Prints `limit<TAB><n><TAB><file or default>`. A wrong value: also the message of the data model, exit 0 | 022, 040 |
| `limit <n>` | Writes `.stratum/review-limit` in this checkout. Not a whole number of 1 or more: `refused`. Last line: `Commit .stratum/review-limit to share it.` | 039, 040 |
| `show [<pr>]` | `reviews<TAB><used> of <limit>`, `ci fixes<TAB><used> of <limit>`, then the record: findings, areas, commits, reviewed, CodeRabbit. No number or no record: `0 of <limit>`. Needs no owner | 002, 033 |
| `start <pr> --head <sha> --ci yes\|no` | Makes the record or takes it over. `<sha>` is HEAD at the gate. Prints `run <n>` and the two counts | 001, 022, 033 |
| `next <pr>` | Prints the next step, see below. Changes no count | 004, 006, 021, 022, 024 |
| `wait <pr>` | Repeats `next` until its answer changes, see below | 005, 023, 028, 029, 032 |
| `record <pr> <json file>` | A list of findings. An entry with no `id` is added, one with an `id` is changed by the rules of the data model. A finding that comes back keeps its `id`, and gets the serial of the newest review (data model). Prints each id, and `area touched: <area>` when the area is in `areas` | 010 to 014, 017, 022, 033 |
| `commit <pr> <finding id>...` | Records HEAD as a commit of the loop: marks the findings `fixed`, adds their `area` and `fix_areas` (not for the source `check`), works out `light`, and adds 1 to `ci_fixes` when a finding has the source `check` | 021, 022, 033 (D34) |
| `commit <pr> merge` | Records HEAD, a merge commit, as a commit of the loop | 030 |
| `check <pr> work [<file>...]` | Before a fix, a commit or a merge, see below | 018, 033 |
| `check <pr> push [--auto-merge-ok]` | Before a push, see below. Prints `push<TAB>git push origin <branch>` | 018, 020, 033 |
| `ready <pr> [--auto-merge-ok]` | When `next` is `ready`: runs `gh pr ready <n>` and sets `marked_ready` | 004 |
| `review-start <pr>` | When `next` is `review ...`: fetches the base, writes the brief (contract C4), sets `review`, adds 1 to `serial`. Prints `kind<TAB>full\|light`, `range<TAB><from>..<head>`, `coderabbit<TAB>run\|no`, `brief<TAB><file>` | 006, 008, 009, 021 |
| `review-end <pr> done\|failed\|busy [--coderabbit done]` | `done`: `reviews` plus 1, `reviewed` set, `failed_reviews` 0. `failed`: no count, `failed_reviews` plus 1. `busy`: only clears `review` | 021, 022, 023 |
| `rerun <pr> <run id>` | One new run of a failed check: `gh run rerun <run id> --failed`. A second time on the same commit: `ask check` | 005 |
| `suite <pr> pass\|fail\|go-on` | Result of the full test suite on HEAD. `go-on` is the user's yes: after `ask no-checks` it sets `ci` to `no`, after `ask skipped` it lets the suite stand in for the skipped test check on this commit (D37). `go-on` alone passes nothing. A second suite run on the same commit replaces the first result | 005, 024 |
| `tests <pr> "<check name>"` | Names the check that runs the project's tests. Refused when no check of the head has this name | 024 |
| `comments <pr>` | Prints each comment that is new or edited: `<key><TAB>judge\|show<TAB><login><TAB><path:line or ->`, then the text as one JSON string | 029, 031 |
| `comments <pr> done` | The comments of the last look are settled. A comment that came after that look stays new | 029 |
| `continue <pr> reviews\|ci\|area\|commits\|failed` | Only on the user's word. `reviews`, `ci`: that count goes to 0, refused when it is not at the limit. `area`: the findings of the last `ask area` may be fixed. `commits`: the unknown local commits are the user's. `failed`: one more try of a failed review | 020, 022, 023 |

## next: the first line that fits

| # | State | Answer | Exit |
|---|-------|--------|------|
| 1 | `owner` is another session | `end taken over` | 4 |
| 2 | PR merged | `end merged`, then each open glaring issue, each commit of HEAD that is not in the merged head, and `remote branch exists` when it does | 4 |
| 3 | PR closed | `end closed` | 4 |
| 4 | Checked-out branch is not the PR's branch | `ask branch` | 3 |
| 5 | Head on GitHub is not an ancestor of HEAD, or is not here | `ask remote commits` | 3 |
| 6 | Open finding with `secret` | `ask secret <ids>` | 3 |
| 7 | Findings with result `open` | `judge <ids>` | 0 |
| 8 | A glaring `real` finding with the source `codex`, `coderabbit` or `st-review`, whose area is in `areas` with a smaller `serial` than its own, and `area_ok` is not true | `ask area <ids>` | 3 |
| 9 | `real` finding of the source `check`, and `ci_fixes` at the limit | `ask limit ci` | 3 |
| 10 | Other `real` finding, and `reviews` at the limit | `ask limit reviews <ids>` | 3 |
| 11 | `real` findings | `fix <ids>` | 0 |
| 12 | HEAD is ahead of the head on GitHub | `push` | 0 |
| 13 | `review` is set | `wait review` | 0 |
| 14 | `mergeable` is `CONFLICTING` | `merge base` | 0 |
| 15 | Checks, see below | `ci ...`, `wait checks`, `suite`, `ask no-checks`, `ask skipped ...` | 0 or 3 |
| 16 | `mergeable` is `UNKNOWN` | `wait mergeable` | 0 |
| 17 | Draft, `marked_ready` false | `ready` | 0 |
| 18 | Draft, `marked_ready` true (the user did it) | `wait ready` | 0 |
| 19 | New or edited comments | `comments <number>` | 0 |
| 20 | `failed_reviews` is 2 or more, and a review is due | `ask review failed` | 3 |
| 21 | A review is due, and `reviews` at the limit | `ask limit reviews` | 3 |
| 22 | A review is due | `review full` or `review light` | 0 |
| 23 | None of these | `safe <head sha>` | 0 |

**What is read when.** `next` reads from GitHub only what the row it is at needs. The order of the rows and the answers do not change.

| Read | At | Used by |
|------|----|---------|
| Nothing | row 1 | the record alone |
| The PR view | before row 2, one time. It also sets `head_seen` | rows 2 to 23 |
| The checks, the workflow runs, then the PR view again for the "head changed" test | only when row 15 is reached | row 15 |
| The three comment lists and the login of the session | only when row 19 is reached | row 19 |

No row before 15 needs a check, and no row before 19 needs a comment: findings of a check or a comment in rows 6 to 11 are in the record. Rows 16 to 23 are reached only after row 15, so `safe` has read all of it (PL28a to PL28g, PW8). The command `comments` reads its lists itself (PW11, PW12). A read that is not made cannot give `no answer`.

A review is due when `reviewed` is null (full), its `base` is not the base branch the PR has now (full), or its `head` is not the head of the PR. In the last case it is `light` when each commit since `reviewed.head` is a light commit of the loop, else full. A new commit on the base alone makes no review due.

Checks of the head commit (row 15), `none` means no check and no workflow run:

| State | Answer |
|-------|--------|
| A check in bucket `fail` or `cancel` | `ci <names>`, with `cancelled` after a cancelled one |
| A check in bucket `pending`, a workflow run not complete, or the head changed between the two reads | `wait checks` |
| `none`, `ci` is `yes`, less than 30 minutes since `head_seen` | `wait checks` |
| `none`, `ci` is `yes`, 30 minutes or more | `ask no-checks` |
| `none`, `ci` is `no`, less than 2 minutes since `head_seen` | `wait checks` |
| `none`, `ci` is `no`, later | `suite`, until `suite` has `pass` for this commit. `fail`: `ci full test suite` |
| Some `skipping`, none fail, and `tests_check` passed on this commit | Goes on, and the output names the skipped ones |
| Some `skipping`, none fail, no `tests_check` that passed | `ask skipped <names>`, also when `suite` has a result but the user said nothing. After `suite go-on` on this commit (D37): `suite`, until `suite` has `pass` for this commit. `fail`: `ci full test suite` |
| All `pass` | Goes on |

## wait

- Starts with the answer of `next`. An answer that does not start with `wait` or `safe` is printed at once.
- Looks each 20 s for a `wait` answer and each 60 s for `safe`. It exits with the new answer when the answer changes.
- After 30 minutes with the same `wait checks`, `wait review` or `wait mergeable`: exits 0 with `slow <what>`. The session tells the user and starts `wait` again.
- A look with `no answer` is tried again. After 30 minutes with only such looks: exit 1, `no answer for 30 minutes: <line>`.
- At `safe`, 7 days after `watch_since` by the clock: `ask week`, exit 3, and `watch_since` is now.
- `run` in the record is not the run it started with: `end taken over`.
- Holds the wait marker (data model) while it runs.

## check

`work`: the owner is this session, the checked-out branch is the PR's branch, and no named file has a change that is not committed. Else `end taken over`, `ask branch` or `ask changed files <files>`.

`push`, in this order, each one a stop of its own:

1. the owner is this session, else `end taken over`
2. the PR is open, else `end merged` or `end closed`
3. the checked-out branch is the PR's branch, else `ask branch`
4. after a fetch, the branch on GitHub has no commit that is missing here, else `ask remote commits`
5. each commit to send was in `gate_head`, is in `commits`, or is in `origin/<base>`, else `ask unknown commits <shas>`
6. the PR is a draft, or has no auto-merge, or `--auto-merge-ok` was given, else `ask auto-merge`

`ready` has the stop of number 6 too.

## Cases

| ID | Case | FR |
|----|------|----|
| PL1 | `limit`: no file 5, own file, main checkout's file from a worktree, own file wins | 022, 040 |
| PL2 | `limit` with `0`, `-1`, `2.5`, `x`, empty and two lines: 5 and the message | 040 |
| PL3 | `limit 3` writes the file, `limit 0` and `limit x` write nothing | 039, 040 |
| PL4 | `start` on a new PR, `show` says `0 of 5` twice | 002, 033 |
| PL5 | `start` again from another session: counts, findings, areas, commits kept; `run` plus 1; each command of the first session says `end taken over` | 022, 033 |
| PL6 | Two PR numbers of one branch name have two records | 033 |
| PL7 | A broken record and a symlink: exit 1, the file has the same bytes after | 033 |
| PL8 | Draft with green checks: `ready`. `ready` runs `gh pr ready` one time. The user sets it back to draft: `wait ready`, and `ready` is refused | 004 |
| PL9 | `review-start` on a draft, with red, pending and old-commit checks: refused, no `review` set | 006 |
| PL10 | `review-start` after a base that moved: the range starts at the merge base with the new `origin/<base>`, not at `baseRefOid` | 008 |
| PL11 | The brief of a first and of a later review has the lines of contract C4, the fixed glaring issues and the last reviewed commit | 008, 009 |
| PL12 | CodeRabbit: `run` until one `--coderabbit done`, then `no`, also after a new `start` | 006 |
| PL13 | `false`, `not about` and a lower severity on a reported CRITICAL or HIGH: refused with no `confirmed`, taken with it. MEDIUM needs none. A higher severity needs none | 010, 011, 012 |
| PL14 | `listed` on a CRITICAL or HIGH: refused | 014 |
| PL15 | A secret: `ask secret` until `revoked`. `commit` does not close it | 017 |
| PL16 | `next` with a real MEDIUM: `fix`. With `listed`: goes on. `listed` with no `why`: refused | 013 |
| PL17 | `check work`: other branch, changed file of the fix, changed other file (goes on) | 018 |
| PL18a, PL18b, PL18c, PL18d, PL18e, PL18f | `check push`: one row for each stop 1 to 6, each with all other conditions true | 018, 020, 033 |
| PL19 | Two fixes in one round: `next` says `fix` until both are recorded, then `push` one time | 019 |
| PL20 | After a light commit: `review light` with only the new range. After a mixed commit, a CI fix, a merge, a user's commit: `review full` | 021 |
| PL21 | The base branch of the PR changes: `review full`. A new commit on the base alone: `safe` stays | 021 |
| PL22a | F1 (HIGH, area A) of review 1 is fixed. Review 2 adds F2 (HIGH, area A): `ask area F2`, exit 3 | 022 |
| PL22b | F1 (HIGH, area A) of review 1 is fixed. Review 2 says that F1 is still there, same id, `fixed` to `real`: `ask area F1`, exit 3, and F1 has `serial` 2 | 022 |
| PL22c | PL22b, then `continue area`: `fix F1`. F1 is fixed, and review 3 says that it is still there: `ask area F1`, exit 3 | 022 |
| PL22d | F1 (MEDIUM, area A) is `listed`, F2 (area A) is fixed. Review 2 reports F1 as HIGH, same id: `ask area F1`, exit 3. The same with an F1 that was `false`: `ask area F1`, and `false` again is refused with no new `confirmed` | 012, 022 |
| PL22e | F1 of a comment (HIGH, area A) is fixed. A review says that F1 is still there, source `codex`: `ask area F1`, exit 3 | 022 |
| PL22f | F1 (area A) is fixed. Review 2 ends `failed` and has F2 (HIGH, area A): `ask area F2`, exit 3 | 022, 023 |
| PL22g | Area A is fixed after review 1 and again after review 2. A finding of review 2 in area A goes from MEDIUM to HIGH then: `ask area`, exit 3 | 022 |
| PL22h | The fix of F1 (area A) also changed area B, in `fix_areas`. Review 2 reports HIGH in B: `ask area`, exit 3. A `commit` with a changed file in no area: refused | 022 |
| PL22i | No ask, `fix <id>`, exit 0: an area first touched after that review; the source `comment`, also after an edit of the comment; MEDIUM; an area that only a `check` fix touched | 022 |
| PL22j | A finding that comes back with no `source` or no `reported`: refused, the record keeps its bytes | 022, 033 |
| PL23 | `reviews` at the limit: a glaring issue, a due review and a real MEDIUM each give `ask limit reviews`. A light review counts | 022 |
| PL24 | `ci_fixes` at the limit: `ask limit ci`. A second failure below the limit: `fix` | 022 |
| PL25 | `continue reviews` sets only `reviews` to 0; refused below the limit | 022 |
| PL26 | A new `start` with a count at the limit: `ask limit` before the next review or CI fix | 022 |
| PL27 | `review-end failed` one time: `review` again, count unchanged. Two times: `ask review failed`. `busy` adds nothing. A `review-start` with no end, then `start`: counts as one failed review | 023 |
| PL28a, PL28b, PL28c, PL28d, PL28e, PL28f, PL28g | `safe` only when all hold. One row for each: not covered, other base, open glaring issue of a review, of a comment, of a check, a new comment, a conflict. Each row is the green state with one change | 024 |
| PL29a | No checks, else green: `suite`. After `suite fail`: `ci full test suite`. After `suite pass`: `safe`. A pass on another commit does not count | 024 |
| PL29b | Test check skipped, else green, `suite go-on`, no suite run: `suite`, never `safe` (D37) | 024 |
| PL29c | As PL29b, then `suite fail`: `ci full test suite`, never `safe` (D37) | 024 |
| PL29d | As PL29b, then `suite pass`: `safe` (D37) | 024 |
| PL30 | Same head and base as the last clean review after a new `start`: no review due | 001, 021 |
| PL31 | The log of the fake `gh` over the whole file holds only `pr view`, `pr checks`, `pr ready <n>`, `run list`, `run rerun <id> --failed`, `repo view`, and `api` with no method, field or input option. The fake `git` log holds no `push`, `rebase`, `branch -D` | 027 |
| PL32 | `end merged` names an open glaring issue, a commit that is not in the merge, and the remote branch | US4-5 |
| PL33 | A finding text, a file name and a login with quotes, backticks, `$(...)` and a newline change no output line and run nothing | 031 |
| PL34 | The log of the fake `gh` for one `next`. While `review` is set: a `pr view`, and no `pr checks`, no `run list`, no comment list. While a check is pending: a `pr checks` and a `run list`, and no comment list. At `safe`: all of them | 023 |
| PW1 | Checks: pending to pass, to fail, to cancelled | 005 |
| PW2 | An app check that passed and no workflow run yet: `wait checks` | 005, 006 |
| PW3 | The head on GitHub is still the old commit: its green checks do not count | 005, 006 |
| PW4a | A skipped check on a draft: with `tests_check` passed `ready`, and the output names the skipped one; the named check failed: `ci` | 024 |
| PW4b | A skipped check and no `tests_check` that passed: `ask skipped`. A `suite pass` with no `go-on`: still `ask skipped` (D37) | 024 |
| PW4c | After `go-on` with no suite run: `suite`, not `ready`. After `suite fail`: `ci full test suite`. After `suite pass`: `ready` (D37) | 024 |
| PW4d | `go-on` and `suite pass` on one commit, then a new head with the same skipped check: `ask skipped` again | 024 |
| PW5 | 30 minutes pending: `slow checks`. 30 minutes none with `ci yes`: `ask no-checks`; then `suite go-on`: `suite` | 005 |
| PW6 | `rerun` one time per commit and run, then `ask check` | 005 |
| PW7 | A review that takes 30 minutes: `slow review` | 023 |
| PW8 | At `safe`: exits on a merge, a close, a failed check, a conflict, a new head, a new base branch, a new comment | 028, 029 |
| PW9 | At `safe` with no change: no output, still running after 10 looks | 028 |
| PW10 | 7 days: `ask week`. The next `wait` goes on for 7 more days | 028 |
| PW11 | Comments: the three lists; the user, `coderabbitai[bot]` with type `Bot`: `judge`; `coderabbitai` with type `User` or `Organization`, another bot and another person: `show` | 029 |
| PW12 | An edited comment is new again. The same comment is not. One that comes between `comments` and `comments done` stays new | 029 |
| PW13 | `gh` fails 3 times, then the PR is merged: `end merged`. `gh` fails for 30 minutes: exit 1 | 032 |
| PW14 | A new `start` while `wait` runs: `end taken over` | 033 |
| PW15 | The marker holds the live process id during `wait` and is gone after it | 038 |
| PW16 | A conflict with no checks: `merge base`, not `wait checks` | 030 |
