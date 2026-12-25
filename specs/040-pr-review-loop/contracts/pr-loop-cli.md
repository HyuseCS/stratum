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
| `limit <n>` | Writes `.stratum/review-limit` in this checkout. Not a whole number from 1 to 999999999: `refused`. Last line: `Commit .stratum/review-limit to share it.` | 039, 040 |
| `show [<pr>]` | `reviews<TAB><used> of <limit>`, `ci fixes<TAB><used> of <limit>`, then the record: findings, areas, commits, reviewed, CodeRabbit. No number or no record: `0 of <limit>`. Needs no owner | 002, 033 |
| `start <pr> --head <sha> --ci yes\|no` | Makes the record or takes it over. `<sha>` is HEAD at the gate. Prints `run <n>` and the two counts. An empty or missing `CLAUDE_CODE_SESSION_ID`, a branch name that starts with `+` or `-`, or a `<sha>` that is no commit here: `refused` | 001, 022, 033 |
| `next <pr>` | Prints the next step, see below. Changes no count | 004, 006, 021, 022, 024 |
| `look` | Takes no number: it is about the newest PR of the checked-out branch in this repository, in each state. Its first line is `<n><TAB><answer>`, with what `next` would say now, for each session, also one that is not the owner. Row 1 does not count here. The fact lines and the exit code are those of `next`. It saves nothing. No branch is checked out, the branch has no PR, or that PR has no record: `refused` (D90, D93) | 038 |
| `wait <pr>` | Repeats `next` until there is something to do, see below | 005, 023, 028, 029, 032 |
| `record <pr> <json file> [--coderabbit done]` | A list of findings: the judgement of old ones, and new ones of a comment or a check. With `--coderabbit done`: the findings of the finished CodeRabbit review, `[]` for none, each with the result `open` as in `review-end`. It sets `coderabbit` to `done`, and the review runs on. Refused when no review runs: `refused: no review runs` (D98). An entry with no `id` is added, one with an `id` is changed by the rules of the data model. A finding that comes back keeps its `id`, and gets the serial of the newest review (data model). Prints each id, and `area touched: <area>` when the area is in `areas` | 010 to 014, 017, 022, 033 |
| `commit <pr> <sha> <finding id>...` | Records `<sha>`, the commit that the session made, as a commit of the loop. It can have a newer commit on top, which is not the loop's, and `check push` asks about that one (D90). A `<sha>` that is no commit here, or that is not in HEAD: refused. It marks the findings `fixed`, adds their `area` and `fix_areas` (not for the source `check`), works out `light`, which is never true for a commit that is on GitHub already, because the loop records a commit before its push (D93), and adds 1 to `ci_fixes` when a finding has the source `check` and no other commit with such a finding waits for its push (D71). `<sha>` is already in `commits` (one commit fixed a second finding too): the finding is added to that entry, and `light` is worked out again. Refused: a finding that is not `real`, a secret, a `<sha>` that the last finished review has read already, a `<sha>` that is not newer than the commit on which a named finding was found (D62; a commit that is not in this clone any more refuses nothing, D95), and each `commit` while a review runs (D54). On another branch: `ask branch` | 021, 022, 033 (D34) |
| `commit <pr> <sha> merge` | Records `<sha>`, a merge commit, as a commit of the loop, by the same rule on newer commits (D90). Refused when it is recorded and pushed already: the merge changed nothing (D76) | 030 |
| `check <pr> work [<file>...]` | Before a fix, a commit or a merge, see below | 018, 033 |
| `check <pr> push [--auto-merge-ok <n>...]` | Before a push, see below. Prints `push<TAB>git push origin <sha>:refs/heads/<branch>`, with the full hash of the commit that it checked, so a commit that is made later does not go out with it (D90) | 018, 020, 033 |
| `ready <pr> [--auto-merge-ok]` | When `next` is `ready`: runs `gh pr ready <n>` and sets `marked_ready` | 004 |
| `review-start <pr>` | When `next` is `review ...`: fetches the base, writes the brief (contract C4), sets `review`, adds 1 to `serial`. Prints `kind<TAB>full\|light`, `range<TAB><from>..<head>`, `coderabbit<TAB>run\|no`, `brief<TAB><file>` | 006, 008, 009, 021 |
| `review-end <pr> done\|failed\|busy <json file>` | Writes the findings and the end of the review in one step, so no answer can come between them. The file is a list in the form of `record`, `[]` for none. Each entry gets the result `open`. A file that is missing or broken, or one entry that is wrong: `refused`, nothing is written, and the review still runs. Then `done`: `reviews` plus 1, `reviewed` set, `failed_reviews` 0. `failed`: no count, `failed_reviews` plus 1. `busy`: only clears `review` | 021, 022, 023 |
| `rerun <pr> <run id>` | One new run of a failed check: `gh run rerun <run id> --failed`. Keeps the run id with its `attempt` in `reruns`. An id that is no run of the head: `refused`. A second time for the same run on the same commit: `ask check`. The PR is not open any more: the `end ...` of `next`, with its facts (D87). When GitHub refuses the new run: `no answer`, and `reruns` keeps nothing | 005 |
| `suite <pr> pass\|fail --head <sha>` and `suite <pr> go-on\|none` | Result of the full test suite on the commit `<sha>`. Refused with no `--head`, and when `<sha>` is not HEAD now: `refused: HEAD is <sha>, not <sha>` (D67). `none` is the user's yes to go on in a project with no tests at all (D40): it sets `no_tests` to the commit of the last look of `next`, and `ci` to `no`, so the yes never holds for a commit that is newer than the question (D89). The next commit can bring the first test, so `next` says `suite` there again (D88). Refused when `tests_check` has names. `pass` and `fail` are refused when a file outside `.stratum/` has a change that is not committed, or is there and git neither tracks nor ignores it: `refused: changed files <files>`. The suite ran with these files, and the commit does not have them (D97). In a worker checkout, one with `.stratum/worker`, the files `brief.md`, `result.md` and `result-round<n>.md` in its root do not count when git does not track them: Stratum writes them there (D100, D101). A second run on the same commit replaces the first result. `go-on` is the user's yes and passes nothing alone (D37). It counts for this commit only, after `ask no-checks` and after `ask skipped` (D97), and then only the suite decides there (D103). `next` asks for no go-on: `refused` | 005, 024 |
| `tests <pr> "<check name>" "<workflow>"...` or `tests <pr> --none` | Names the checks that run the project's tests, each with its workflow as `name tests` printed it but with no double quotes around a value (`""` for an app check), or says that none does. The workflow of the session counts, never one that the command looks up (D90). A name with no workflow: the usage line. A name fits a check with exactly this name, and a matrix check: this name, then ` (`. Refused when a pair fits no check of the head. A pair clears `no_tests`. The answer holds for this head commit only, because a commit can change what a check runs (D95) | 024 |
| `comments <pr>` | Prints each comment that is new or edited: `<key><TAB>judge\|show<TAB><login><TAB><path:line or ->`, then the text as one JSON string | 029, 031 |
| `comments <pr> done` | The comments of the last look are settled. A comment that came after that look stays new | 029 |
| `continue <pr> reviews\|ci\|area\|failed` and `continue <pr> commits <sha>...` | Only on the user's word. `reviews`, `ci`: that count goes to 0, refused when it is not at the limit. `area`: the findings of the last `ask area` may be fixed. `commits`: the user says yes to the named local commits: their kind is `user` from then on, and an older entry keeps its other fields. Refused when they are not exactly those of the first question of `check push` on commits, with the words `all of them or none` (D70, D80). On another branch: `ask branch`. `failed`: `failed_reviews` goes to 1, so one more failed review asks again. Refused below 2 | 020, 022, 023 |

## next: the first line that fits

| # | State | Answer | Exit |
|---|-------|--------|------|
| 1 | `owner` is another session | `end taken over` | 4 |
| 2 | Finding with `secret` and the result `open` or `real` | `ask secret <ids>` | 3 |
| 3 | PR merged | `end merged`, then each open glaring issue, each commit of the local branch `<branch>` that is not in the merged head (D50), and `remote branch exists` when it does. The merged head is not on this machine: `not compared` with that commit | 4 |
| 4 | PR closed | `end closed` | 4 |
| 5 | Checked-out branch is not the PR's branch | `ask branch` | 3 |
| 6 | `review` is set | `wait review` | 0 |
| 7 | After a fetch, `origin/<branch>` has a commit that is not in HEAD | `ask remote commits` | 3 |
| 8 | Findings with result `open` | `judge <ids>` | 0 |
| 9 | A glaring `real` finding with the source `codex`, `coderabbit` or `st-review`, whose area is in `areas` with a smaller `serial` than its own, and `area_ok` is not true | `ask area <ids>` | 3 |
| 10 | `real` finding of the source `check`, `ci_fixes` at the limit, and no fix of a check waits for its push (D71) | `ask limit ci` | 3 |
| 11 | Other `real` finding, and `reviews` at the limit | `ask limit reviews <ids>` | 3 |
| 12 | `real` findings | `fix <ids>` | 0 |
| 13 | HEAD has a commit that is not in `origin/<branch>` | `push` | 0 |
| 14 | `mergeable` is `CONFLICTING`, and the head on GitHub is HEAD | `merge base`, with the fact line `base<TAB><name>` | 0 |
| 15 | Checks and tests, see below | `ci ...`, `wait checks`, `name tests ...`, `suite`, `ask no-checks`, `ask skipped ...` | 0 or 3 |
| 16 | `mergeable` is `UNKNOWN` | `wait mergeable` | 0 |
| 17 | New or edited comments | `comments <number>` | 0 |
| 18 | Draft, `marked_ready` false | `ready` | 0 |
| 19 | Draft, `marked_ready` true (the user did it) | `wait ready` | 0 |
| 20 | `failed_reviews` is 2 or more, and a review is due | `ask review failed` | 3 |
| 21 | A review is due, and `reviews` at the limit | `ask limit reviews` | 3 |
| 22 | A review is due | `review full` or `review light` | 0 |
| 23 | None of these | `safe <head sha>` | 0 |

Row 2 needs only the record, and it stands before each row that reads GitHub, waits, or ends the loop: a leaked secret stays in the pushed history, also when the PR is merged or closed, or when GitHub gives no answer (D87, D90).

Row 6 stands before each row that can change a file or push, also before row 7 (its yes brings commits in), so no file changes while a reviewer reads.

Before row 8, `next` looks for a lost fix (D49): `reviewed.head` is HEAD or is in HEAD, and a finding with the result `fixed` has a `serial` that is not smaller than `reviewed.serial` and a `commit` that is not in HEAD. With no `reviewed` yet, `gate_head` takes its place, for each `fixed` finding (D69). Such a finding goes back to `real`, so row 12 says `fix` and not `safe`.

Row 17 stands before rows 18 and 19, so the watch also acts on a comment while the user keeps the PR a draft (FR-029).

Rows 7 and 13 look at the branch that `next` just fetched and not at the PR view, because the PR view can show the old head for some seconds after a push (D86). In that time row 14 does not fit, because the conflict it shows is the old one, and row 15 answers `wait checks`.

**What is read when.** `next` reads from GitHub only what the row it is at needs.

| Read | At | Used by |
|------|----|---------|
| Nothing | rows 1 and 2 | the record alone |
| The PR view | before row 3, one time. It also sets `head_seen`, and `marked_ready` when the PR is not a draft | rows 3 to 23 |
| The branch, with a fetch | before row 7, one time (D86) | rows 7 to 23 |
| The workflow runs, the checks, then the PR view again for the "head changed" test | only when row 15 is reached | row 15 |
| The three comment lists and the login of the session | only when row 17 is reached | row 17 |

No row before 15 needs a check, and no row before 17 needs a comment: findings of a check or a comment in rows 7 to 12 are in the record. Rows 16 to 23 are reached only after row 15, so `safe` has read all of it (PL28a to PL28g, PW8). The command `comments` reads its lists itself (PW11, PW12). A read that is not made cannot give `no answer`.

A review is due when `reviewed` is null (full), its `base` is not the base branch the PR has now (full), after a fetch the merge base of its head and `origin/<base>` is not its `merge_base` (full, D68), or its `head` is not the head of the PR. In the last case it is `light` when each commit since `reviewed.head` is a light commit of the loop, else full. A new commit on the base alone makes no review due. `review-start` of a light review keeps the `merge_base` of the last review (D80).

## Row 15: checks and tests

It goes on only when the project's tests passed on the head commit (FR-024, D38): the test check passed, or, with no CI or after a "go on", the suite has `pass` (D103). In a project with no tests at all, the user's yes stands in (D40). The first line that fits:

| State | Answer |
|-------|--------|
| The head on GitHub is not HEAD, or it changed between the two reads | `wait checks` |
| A run in `reruns` that GitHub lists for this commit has no newer `attempt` that is complete. A run that GitHub does not list any more does not count (D93) | `wait checks` |
| Less than 2 minutes since `head_seen`, and a check links to a workflow run that is no run of this commit: GitHub still shows the checks of the old head (D86) | `wait checks` |
| A workflow run of this commit that is not complete. CI is judged when it is complete, also when a check failed before, so that a new run cancels no other one, and one round fixes all failures (D95) | `wait checks` |
| A check in bucket `fail` or `cancel`. Or a workflow run whose conclusion is not `success`, `skipped` or `neutral` and that has no check in bucket `fail` or `cancel`. A newer run that passed takes nothing away from it: GitHub shows of each check only the newest one, and that can be the check of another PR of this branch, with another base (D83, D86, D94) | `ci <names>`, with `cancelled` after a cancelled one, `app` after a check that has no workflow run of this commit (D72) and `no jobs` after such a run, which has the name of its workflow. The run id is a fact line |
| A check in bucket `pending` | `wait checks` |
| `ci` is `yes`, no workflow run on this commit, whatever app checks say, and this commit is not in `suite_ok`: less than 30 minutes since `head_seen` | `wait checks` |
| The same, 30 minutes or more | `ask no-checks` |
| `ci` is `yes`, `tests_check` has names, and for each saved pair of a name and a workflow, each check of that workflow that the name fits passed, with at least one per pair (D87). A check that links to a workflow run of another commit did not pass (D86). Not when this commit is in `suite_ok`: after a "go on" only the suite decides, and the rows below hold (D103) | Goes on, and the output names each skipped check |
| Less than 2 minutes since `head_seen` | `wait checks` |
| The suite decides: `ci` is `no`, or this commit is in `suite_ok`. `suite` has `pass` for this commit | Goes on, and the output names each skipped check |
| The same, `suite` has `fail` | `ci full test suite` |
| The same, no result, `no_tests` is this commit | Goes on. The answers `ready` and `safe` have the fact line `no tests in this project` |
| The same, no result | `suite` |
| `tests_check` is null, as it is for each new head commit (D95) | `name tests`, then one line per check: name, bucket, workflow |
| The test check was skipped or is missing on this commit, or `tests_check` is `none` | `ask skipped <names>`, and the same fact lines as `name tests` (D80). A `suite` result with no `go-on` changes nothing |

With `ci` `no` the suite runs on each head commit, also when an app check is there. The checks of an app still count: a failed one is `ci`, a pending one is `wait checks`.

## wait

One rule: `wait` goes on while the answer of `next` starts with `wait`, or is the `safe <sha>` that was already told (`told` in the record). Each other answer ends it and is printed, also at the first look. So a change from one `wait` answer to another one ends nothing, and `safe`, then `wait mergeable`, then the same `safe` is silent.

- Looks each 20 s for a `wait` answer and each 60 s for `safe`.
- After 30 minutes with the same `wait checks`, `wait review` or `wait mergeable`: exits 0 with `slow <what>`, and the 30 minutes start again. The session tells the user and starts `wait` again. `next` is asked first, so `ask no-checks` comes before `slow checks`.
- A look with `no answer` is tried again. After 30 minutes with only such looks, the time of the looks counted too (D73): exit 1, `no answer for 30 minutes: <line>`. One good look starts the 30 minutes again. Each call of `gh` and `git` ends after 60 seconds.
- 7 days after `watch_since` by the clock, at each answer that would go on: `ask week`, exit 3, and `watch_since` is now.
- `run` in the record is not the run it started with: `end taken over`, and it writes nothing more to the record (D55).
- It writes the wait marker (data model) at its start, after it saw that the run is its own (D55). The marker holds only the id of the process that lives for the whole `wait`. A look that finds the process id of another `wait` in the marker: exit 0 with `replaced`, and the marker stays. So at most one `wait` runs in a checkout.

## check

`work`: the owner is this session, the checked-out branch is the PR's branch, and no named file has a change that is not committed or is there and ignored by git (D75). Else `end taken over`, `ask branch` or `ask changed files <files>`.

`push`, in this order, each one a stop of its own. All of them look at one commit, HEAD at the start of the command, and the printed push names it (D90):

1. the owner is this session, else `end taken over`
2. the PR is open, else the `end ...` of `next`, with the same facts (D87)
3. the checked-out branch is the PR's branch, else `ask branch`
4. after a fetch, the branch on GitHub has no commit that is missing here, else `ask remote commits`
5. no commit to send was on GitHub before, else `ask removed commits <shas>`: someone took it out there (D86)
6. each commit to send was in `gate_head`, is in `commits`, or is in `origin/<base>`, else `ask unknown commits <shas>`
7. the last thing that the command reads is the list of the open PRs of this branch in this repository, to any base (D95). This PR is in it, else as number 2 after a new look, and `no answer` when that look says that it is open. No PR in it is ready and has auto-merge on, or its number stands after `--auto-merge-ok`, else `ask auto-merge`, with one line `pr<TAB><number>` for each such PR (D86, D87)

`ready` has the stop of number 7 for its own PR, and there it holds for a draft: with auto-merge on, GitHub could merge as soon as the PR is ready (D29). `ready` marks nothing and is refused when its last look at the PR shows another head or another base than `next` checked, a conflict, or a PR that is not open (D86).

**Was on GitHub before.** The commit is in one of the old heads that the reflog of `refs/remotes/origin/<branch>` keeps, from each push and fetch here. The old side of the oldest entry counts too, because a clone writes no entry of its own. A commit that is in `origin/<base>` does not count, and a commit with the kind `user` in `commits` does not count, because the user said yes to it. With no reflog, number 5 finds nothing. The record holds no state for this rule.

## Cases

| ID | Case | FR |
|----|------|----|
| PL1 | `limit`: no file 5, own file, main checkout's file from a worktree, own file wins | 022, 040 |
| PL2 | `limit` with `0`, `-1`, `2.5`, `x`, empty and two lines: 5 and the message | 040 |
| PL3 | `limit 3` writes the file, `limit 0` and `limit x` write nothing | 039, 040 |
| PL4 | `start` on a new PR, `show` says `0 of 5` twice | 002, 033 |
| PL5 | `start` again from another session: counts, findings, areas, commits kept; `run` plus 1; each command of the first session but `wait` and `rerun` says `end taken over` | 022, 033 |
| PL6 | Two PR numbers of one branch name have two records | 033 |
| PL7 | A broken record and a symlink: exit 1, the file has the same bytes after | 033 |
| PL8 | Draft with green tests: `ready`. `ready` runs `gh pr ready` one time. The user sets it back to draft: `wait ready`, and `ready` is refused. The same when the user marked it ready before the loop did | 004 |
| PL9 | `review-start` on a draft, with red, pending and old-commit checks: refused, no `review` set | 006 |
| PL10 | `review-start` after a base that moved: the range starts at the merge base with the new `origin/<base>`, not at `baseRefOid` | 008 |
| PL11 | The brief of a first and of a later review is exactly the text of contract C4, also after a fixed HIGH, a listed and a fixed MEDIUM finding, and in a first review after a fixed HIGH of a comment or a check. So no brief names a finding or tells the result of a review. The `git diff` command of the brief shows a changed code file and no changed `specs/*/advisor.md` (D104) | 008, 009 |
| PL12 | CodeRabbit: `run` until one `record ... --coderabbit done`, then `no`, also after a new `start`. Another session takes over while the other reviewer still runs: its `review-start` says `no`, and `next` says `judge` for the finding of CodeRabbit before that (D98). `review-end` with `--coderabbit done`: the usage line, exit 2 | 006, 033 |
| PL13a | `false`, `not about` and a lower severity on a reported CRITICAL or HIGH: refused with no `confirmed`, taken with `agrees: <proof>`. MEDIUM needs none. A higher severity needs none | 010, 011, 012 |
| PL13b | The same three with `does not agree: <why>` and with ` I agree`: refused. `real` at the reviewer's severity is taken, and `next` says `fix`, not `judge` | 012 |
| PL14 | `listed` on a CRITICAL or HIGH: refused | 014 |
| PL15a | A secret with the result `open`, and one with `real`: `ask secret` until `revoked`, never `fix`. `commit` does not close it | 017 |
| PL15b | After `revoked`, a new `real` HIGH finding for the removal: `fix <id>`, and `commit` closes it. The answer to a `false` secret with `agrees`: no `ask secret` | 017 |
| PL16 | `next` with a real MEDIUM: `fix`. With `listed`: goes on. `listed` with no `why`: refused | 013 |
| PL17 | `check work`: other branch, changed file of the fix, changed other file (goes on) | 018 |
| PL18a, PL18b, PL18c, PL18d, PL18e, PL18f | `check push`: one row for each stop 1 to 6, each with all other conditions true. PL18e also: an unknown commit under a merge of the loop. Both are named, and after `commit <n> <sha> merge` only the one under it (D82) | 018, 020, 033 |
| PL19 | Two fixes in one round: `next` says `fix` until both are recorded, then `push` one time | 019 |
| PL20 | After a light commit: `review light` with only the new range. After a mixed commit, a CI fix, a merge, a user's commit: `review full` | 021 |
| PL21 | The base branch of the PR changes: `review full`. A new commit on the base alone: `safe` stays | 021 |
| PL22a | F1 (HIGH, area A) of review 1 is fixed. Review 2 adds F2 (HIGH, area A): `ask area F2`, exit 3 | 022 |
| PL22b | F1 (HIGH, area A) of review 1 is fixed. `review-end` of review 2 says that F1 is still there, same id, and it is judged `real`: `ask area F1`, exit 3, and F1 has `serial` 2 | 022 |
| PL22c | PL22b, then `continue area`: `fix F1`. F1 is fixed, and review 3 says that it is still there: `ask area F1`, exit 3 | 022 |
| PL22d | F1 (MEDIUM, area A) is `listed`, F2 (area A) is fixed. Review 2 reports F1 as HIGH, same id: `ask area F1`, exit 3. The same with an F1 that was `false`: `ask area F1`, and `false` again is refused with no new `confirmed` | 012, 022 |
| PL22e | F1 of a comment (HIGH, area A) is fixed. A review says that F1 is still there, source `codex`: `ask area F1`, exit 3 | 022 |
| PL22f | F1 (area A) is fixed. Review 2 ends `failed` and has F2 (HIGH, area A): `ask area F2`, exit 3 | 022, 023 |
| PL22g | Area A is fixed after review 1 and again after review 2. A finding of review 2 in area A goes from MEDIUM to HIGH then: `ask area`, exit 3 | 022 |
| PL22h | The fix of F1 (area A) also changed area B, in `fix_areas`. Review 2 reports HIGH in B: `ask area`, exit 3. A `commit` with a changed file in no area: refused | 022 |
| PL22i | No ask, `fix <id>`, exit 0: an area first touched after that review; the source `comment`, also after an edit of the comment; MEDIUM; an area that only a `check` fix touched | 022 |
| PL22j | A finding that comes back with no `source` or no `reported`: refused, the record keeps its bytes. The same in `record` for a closed finding with `source` and `reported` and no `result`, also when both are the old values. The same for a closed finding that is not brought back and gets `secret`, `severity` or `fix_areas`, with its old `result` and with none (D61) | 022, 033 |
| PL23 | `reviews` at the limit: a glaring issue, a due review and a real MEDIUM each give `ask limit reviews`. A light review counts | 022 |
| PL24 | `ci_fixes` at the limit: `ask limit ci`. A second failure below the limit: `fix` | 022 |
| PL25 | `continue reviews` sets only `reviews` to 0; refused below the limit | 022 |
| PL26 | A new `start` with a count at the limit: `ask limit` before the next review or CI fix | 022 |
| PL27 | `review-end failed` one time: `review` again, count unchanged. Two times: `ask review failed`. `continue failed`: `review`, and one more failed one asks again. `busy` adds nothing. A `review-start` with no end, then `start`: counts as one failed review | 023 |
| PL28a, PL28b, PL28c, PL28d, PL28e, PL28f, PL28g | `safe` only when all hold. One row for each: not covered, other base, open glaring issue of a review, of a comment, of a check, a new comment, a conflict. Each row is the green state with one change | 024 |
| PL29a | `ci no`, no check at all, else green: `suite`. After `suite fail`: `ci full test suite`. After `suite pass`: `safe`. A pass on another commit does not count. The same with an app check that passed | 005, 024 |
| PL29b | Test check skipped, else green, `suite go-on`, no suite run: `suite`, never `safe` (D37) | 024 |
| PL29c | As PL29b, then `suite fail`: `ci full test suite`, never `safe` (D37) | 024 |
| PL29d | As PL29b, then `suite pass`: `safe` (D37) | 024 |
| PL29e | `ci yes`, only a lint check passed, else green: `name tests` with its line, never `safe`. After `tests` names it: `safe`. On the next head commit: `name tests` again (D95). After `tests --none`: `ask skipped`. Then `go-on`: `suite`, and on the next head `name tests` again (D97) | 024 |
| PL29f | `ci yes`, the named test check is missing on this commit and lint passed: `ask skipped` with one fact line per check of this commit, never `safe` (D38, D80) | 024 |
| PL29g | `suite pass` and `suite fail` with a changed tracked file: refused, no result kept. The same with a new file that git does not know (D97). With only a changed or new file in `.stratum/`, or a file that git ignores: taken. With `.stratum/worker` and only `brief.md`, `result.md` and `result-round1.md` in the root: taken. The same three with no `.stratum/worker`, a `result.md` in another folder, or a changed `brief.md` that git tracks: refused (D100, D101) | 024 |
| PL29h | Name `test`, checks `test (a)` and `test (b)`: both pass gives `safe`, one skipped gives `ask skipped`. A check `test2` does not fit. Two names: both must pass | 024 |
| PL29i | `ci no`, no tests: `suite`. After `suite none`: `ready` for a draft, `safe` when green, each with the fact line. The next head: `suite` again, and after `suite none` there: `safe` (D88). A commit with the first test between `suite` and `suite none`: `suite` again (D89). After a new `start`: `suite` again. `ci yes` with only a lint check, `tests --none`, then `suite none`: `safe` with the fact line, and no more `ask skipped`. `suite none` while `tests_check` has names: refused (D40) | 024 |
| PL30 | Same head and base as the last clean review after a new `start`: no review due | 001, 021 |
| PL31 | The log of the fake `gh` over the whole file holds only `pr view`, `pr checks`, `pr list`, `pr ready <n>`, `run list`, `run rerun <id> --failed`, `repo view`, and `api` with no method, field or input option. The fake `git` log holds no `push`, `rebase`, `branch -D` | 027 |
| PL32 | `end merged` names an open glaring issue, a commit that is not in the merge, and the remote branch | US4-5 |
| PL33 | A finding text, a file name and a login with quotes, backticks, `$(...)` and a newline change no output line and run nothing | 031 |
| PL34 | The log of the fake `gh` for one `next`. While `review` is set: a `pr view`, and no `pr checks`, no `run list`, no comment list. While a check is pending: a `pr checks` and a `run list`, and no comment list. At `safe`: all of them | 023 |
| PL35a | `review-end done` with one HIGH: the next answer is `judge`, never `safe`. With `[]`: `safe` | 023, 024 |
| PL35b | `review-end done` with no file, a missing file, broken JSON, an object, and a list with one good and one wrong entry: each refused, the record keeps its bytes, `next` still says `wait review` | 023 |
| PL35c | `record` with a finding and `--coderabbit done` during a review: `next` still says `wait review`. Then `review-end busy` and `failed` with `[]`: the finding is `judge`, CodeRabbit is done, `reviews` is unchanged. With no review: refused, nothing is written (D98) | 006, 023 |
| PL36 | `review` is set, a finding is `real` and HEAD has a commit that is not pushed: `wait review`. After `review-end`: `judge` or `fix`, then `push` | 019, 023 |
| PL37 | `start` with an empty and with no `CLAUDE_CODE_SESSION_ID`: refused, no record | 033 |
| PL38 | After the push, GitHub still shows the old head: `wait checks`, not `push` and not the old checks. The same after the push of a conflict merge, while GitHub still says `CONFLICTING` for the old head: `wait checks`, not `merge base` | 006, 020, 030 |
| PL39 | `commit F1` (MEDIUM), then `commit F2` (HIGH) on the same HEAD: one entry with both, not light, so `review full`. Two `check` findings on one HEAD: `ci_fixes` plus 1 | 021, 022 |
| PL40 | A draft that the user set back, and a new comment: `comments 1`, then `wait ready` | 029 |
| PL41 | `review` is set and GitHub has a commit that is not here: `wait review`. After `review-end`: `ask remote commits` | 020, 023 |
| PL42a | A HIGH of review 1 is fixed and recorded, then `git reset --hard HEAD~1` before the push: `fix <id>`, not `safe`. The same for a finding of a check, and when a LOW fix stands between the reviewed commit and the lost HIGH fix | 024 |
| PL42b | The user rebases the branch after the fix, and a review of the new head is done: the finding stays `fixed`, and the answer is `safe` | 024 |
| PL43 | The PR is merged and `main` is checked out, with newer commits: no `not merged` line. A commit on the PR's local branch that was not pushed: one `not merged` line | US4-5 |
| PL44 | Only `gh pr checks` fails, with `--ci no` and `suite pass`: `no answer`, exit 1, not `safe` | 024, 032 |
| PL45 | A fix of a LOW finding recorded on a commit that is in `commits` as `user`, and one on a merge commit: the next review is `full` | 009 |
| PL46 | `commit <id>` with no new commit after the review: `refused`. The same while a review runs, for a finding of a comment. The same for a finding of a check on the red commit, and for a comment that was recorded during a review that a new `start` ended (D62). The user commits the fix of a failed check, and does not push it, before the finding is recorded: after `continue commits`, `commit` takes it (D95). The commit on which a comment was found is not in this clone any more: the fix is taken (D95). On another branch: `ask branch`. Nothing is recorded | 018, 024 |
| PL47 | `suite pass --head <A>` while HEAD is B: refused, and `next` says `suite` for B. The same with the suite run of before the gate. With no `--head`: refused | 024 |
| PL48 | After `safe`, the base on GitHub goes back by one commit: `review full`. Then a light fix: still `review full`. The same between `review-start` and `review-end`. The base takes a commit of the PR that a later commit of the PR reverts: `review full`. The base goes back between the two fetches of the `review-start` of a light review: `review full` after its end (D80). A normal new commit on the base: `safe` | 008, 021, 024 |
| PL49 | The case of PL42a before the first finished review, after a review that failed, and for a comment: `fix <id>` | 024 |
| PL50 | `check push` names commit b, then commit c is made: `continue commits <b>` is refused with the words `all of them or none`, and `check push` names both | 020 |
| PL51 | Limit 1 and two findings of checks, two commits: `ci_fixes` 1, `next` between them says `fix`, then `push`. After the push a new red check: `ask limit ci` | 022 |
| PL52 | Two bare repos in one folder, each with a worktree and a PR 7, and two submodules of one project: two records | 033 |
| PL53 | `check work` with a named file that is ignored and exists: `ask changed files`. It does not exist: `ok` | 018 |
| PL54 | `record` with `secret` and `revoked` in one entry, for an open finding and for a new one: refused. As a secret first, then `revoked`: taken | 012, 017 |
| PL55 | `merge base` prints the base of the PR now, also after a change of the base. `commit merge` on a recorded and pushed merge: refused. Recorded and not pushed: `commit` | 021, 030 |
| PL56 | `start` on a branch `+feat/x`: refused, no record | 027 |
| PL57a | `review-end` with `"result": "listed"` in an entry: the finding is `open`, and `next` says `judge` | 012, 024 |
| PL57b | `record` refuses, one row each: `real` to `fixed`; `revoked` for a finding that is no secret; `secret` from true to false; a secret as `listed` and as `not about`; an unknown key; a value of a wrong type; `false` and `not about` with no `why`; a severity word that does not exist; an area with no `::`; another area for an old finding | 012, 017, 033 |
| PL57c | An open HIGH of a comment, and a review that reports it as LOW: it stays HIGH and is `open` | 011, 024 |
| PL58 | `commit` refuses, one row each: `merge` on a HEAD that is no merge commit, and `check push` still asks; a finding that is `open`; an id that does not exist | 020, 021 |
| PL59a | `next` on another branch: `ask branch`. A reviewed commit that is not in HEAD any more after a rewrite: `review full` | 018, 021 |
| PL59b | Limit 1: `ci_fixes` at the limit and a `real` finding of a comment: `fix`. `reviews` at the limit and a `real` finding of a check: `fix` | 022 |
| PL59c | Two failed reviews, then HEAD is the reviewed commit again: `safe`, not `ask review failed` | 023 |
| PL60 | Two `record` calls at the same time: both findings are in the record | 033 |
| PL61 | `end merged` with a merged head that is not here: the line `not compared` (D50). `start` clears `suite_ok`, `told`, `waiting` and `watch_since`. A finding that comes back has no old `why` and no old `fix_areas` | 009, 033 |
| PL63 | `record` of a finding with the source `comment` and the reported word `major`: HIGH. The same word from `codex`: HIGH. A comment with no `reported`: refused (D80) | 012, 029 |
| PL64 | All checks pass, the test check too, and a run of the head commit is complete with `failure`, has no check in `gh pr checks` and is the newest of its workflow: `ci <workflow name> no jobs` with its `run` line, never `safe`. The same with `startup_failure`. A newer run of the same workflow on this commit that passed, with or without a check, or that was skipped: still `ci <workflow name> no jobs`. A newer run that still runs: `wait checks`, also when the failed job of the older run is shown (D95). A new attempt of the failed run that passed: `safe` (D94) | 024 |
| PL65 | The named test check passed, and its link is a run that is not in the run list of the head commit, while another workflow of the head commit is complete: `wait checks` before 2 minutes, then `ask skipped <name>`, never `safe`. A passed app check with no run link counts as before (D86) | 024 |
| PL66 | A complete run with `failure` whose shown jobs all passed: `ci <workflow name> no jobs`. A complete run with `cancelled` and no check: the same. A run with `failure` whose failed job is shown: only the name of the job, one time (D86) | 024 |
| PL67 | HEAD is B, and the branch on GitHub was set back to its parent A. `next` says `push`, never an endless `wait checks`, and `check push` says `ask removed commits <B>`. The same for a B that is the gate commit, a recorded fix, a recorded merge (also after a second `commit merge`), a B that the PR view never showed, a B that the PR view still shows, a B that GitHub first replaced by another commit, and a B in a fresh clone, where the first fetch after the takeout writes the only entry. With a new fix C on top of B: only B. After `continue commits <B>`: `push`. The PR view shows A late while the branch is B: `wait checks`. The PR view shows HEAD while the branch has a newer commit: `ask remote commits`, never `safe` (D86) | 018, 020, 024 |
| PL68 | The head, the base or `mergeable` changes between the check of `ready` and its last look: refused, and no `gh pr ready` ran (D86) | 004 |
| PL69 | `check push` with a draft PR of the loop and a second open PR of the branch to another base, ready and with auto-merge: `ask auto-merge` with `pr<TAB><number>` of the second one. With `--auto-merge-ok <number>`: `push`. A third PR with auto-merge that came after the question: `ask auto-merge` again. `ready` prints the same line for its own PR. A PR from another repository with the same branch name does not count (D86). Auto-merge that is turned on after the first look of `check push`, on this PR too: `ask auto-merge` (D95) | 020 |
| PL70 | A reported MEDIUM that `record` raised to HIGH: `false`, `not about` and MEDIUM are refused with no `confirmed`, and taken with `agrees: <proof>`. The same for one entry that raises it and drops it at the same time, on an old finding and on a new one (D86) | 011, 012 |
| PL71 | `tests` names `test` with workflow A. Workflow B has a `test` too: only A is saved. The pair `test` and a workflow that has no such check: refused, also when another workflow has one (D90). On the next head only workflow B has a check `test`, and it passed: `name tests`, never `safe`. The same when workflow A has it too, and it passed (D95). A matrix of workflow A counts as before (D87) | 024 |
| PL72 | An open secret: `ask secret`, also on another branch, with a newer commit on GitHub, when `git fetch` fails (D87), when `gh` gives no answer, and when the PR is merged or closed. After `revoked` on the merged PR: `end merged` (D90) | 017 |
| PL73 | The PR is merged: `check push` and `rerun` say `end merged` with the same facts as `next`, and no run starts. Closed: `end closed`. The PR is closed between the first look and the checks: no `ci` answer (D87). The PR is merged or closed after the first look of `check push`: the `end ...` with its facts, and no push is printed (D93) | 005, 020, US4-5 |
| PL74 | F1 (HIGH) is fixed, and a review or a comment reports it again as MEDIUM or LOW: it stays HIGH. `listed` is refused, `false` with no `confirmed` is refused, `real` gives `ask area F1` for a review. The same report for an F1 that was `false`, `not about` or `listed`: the new word counts, as before (D88) | 009, 012 |
| PL75 | `look` from another session: the number of the PR and a tab, then the same lines and exit code as `next` of the owner, for `safe`, `comments 1`, `wait checks` and `end merged`. The record keeps its bytes. A PR with another base than the reviewed one: `review full`. Two PRs of the branch: the one with the higher number, also when only the other one is open. A PR of another repository with the same branch name does not count. No branch checked out, no PR of the branch, or no record of its newest PR: refused, and `look <n>`: usage (D90, D93) | 021, 024, 038 |
| PL76 | The loop commits fix F, and then another commit Y comes on top: `commit <F> F1` records F with its files, `next` says `push`, and `check push` says `ask unknown commits <Y>`. Y is taken out: F1 stays `fixed`. The same for a merge. A `<sha>` that is not in HEAD, or no commit: refused, the record keeps its bytes (D90) | 020, 021 |
| PL77 | `check push` prints the full hash of HEAD. A commit that is made before the printed push runs is not on GitHub after it, and the next `check push` asks about it (D90) | 020 |
| PL78 | A commit that fixes a MEDIUM finding, made and pushed by the user: `commit <sha> F1` takes it, and `next` says `review full`. The same commit not pushed: `check push` asks about it, and after `continue commits <sha>` and `commit <sha> F1` with its push: `review full`. The same commit made and recorded by the loop before its push: `review light` (D93) | 020, 021 |
| PL62 | Refused, one row each: `suite go-on` when `next` asks for none; `continue failed` below 2; `start --head` with an unknown commit. `continue commits` on another branch: `ask branch` | 020, 023 |
| PW1 | Checks: pending to pass, to fail, to cancelled. A failed job while its workflow run is not complete: `wait checks`. A failed run while a run of another workflow is not complete: `wait checks`, then `ci` (D95) | 005 |
| PW2 | An app check that passed and no workflow run yet: `wait checks` | 005, 006 |
| PW3 | The head on GitHub is still the old commit: its green checks do not count | 005, 006 |
| PW4a | A skipped lint check on a draft: with the test check passed `ready`, and the output names the skipped one; the named check failed: `ci` | 024 |
| PW4b | The test check is skipped: `ask skipped`. A `suite pass` with no `go-on`: still `ask skipped` (D37) | 024 |
| PW4c | After `go-on` with no suite run: `suite`, not `ready`. After `suite fail`: `ci full test suite`. After `suite pass`: `ready` (D37) | 024 |
| PW4d | `go-on` and `suite pass` on one commit, then a new head with the same skipped check: `ask skipped` again | 024 |
| PW4e | A draft with `ci yes` and only a lint check: never `ready`. `name tests` first, but `wait checks` in the first 2 minutes | 006, 024 |
| PW4f | A draft with `ci no` and an app check that passed: `suite`, not `ready`. A failed app check: `ci`. A pending one: `wait checks` | 005, 024 |
| PW5 | 30 minutes pending: `slow checks`. 30 minutes with `ci yes` and no workflow run, with and without an app check: `ask no-checks`; then `suite go-on`: `suite`. After `suite pass`, a new head with no workflow run: `wait checks`, never `suite` or `safe`, and `ask no-checks` again after 30 minutes (D97) | 005, 024 |
| PW6a | `rerun` one time per commit and run, then `ask check`. A run id of another commit: refused | 005 |
| PW6b | After `rerun`, the list still shows attempt 1 as failed: `wait checks`. Attempt 2 runs: `wait checks`. Attempt 2 failed: `ci`. Attempt 2 passed: goes on | 005 |
| PW6c | A failed app check: `ci <name> app`, with no run id | 005 |
| PW7 | A review that takes 30 minutes: `slow review`. A new `wait` right after it is silent until 30 more minutes | 023 |
| PW8 | At `safe`: exits on a merge, a close, a failed check, a conflict, a new head, a new base branch, a new comment | 028, 029 |
| PW9a | The first look is `safe` and was not told: printed at once | 025, 028 |
| PW9b | `next` told `safe`, then `wait`: no output, still running after 10 looks. `wait` printed `safe` and `next` did not: the next `wait` prints it again, also when `next` said `wait mergeable` or `no answer` in between (D88) | 028 |
| PW9c | `safe`, then `UNKNOWN`, then the same `safe`: no output | 028 |
| PW9d | `safe` was told, then a failed check and its passed rerun, or a comment that was settled: the same `safe` is printed again | 025, 028 |
| PW9e | `next` told `safe`, and then `wait` printed `slow ...`, `ask week` or `no answer for 30 minutes`, or `next` printed `wait mergeable`: the next `wait` prints the same `safe` again (D89) | 025, 028, 038 |
| PW10 | 7 days: `ask week`, also at `wait ready`. After a `next`, the next `wait` goes on for 7 more days (D89) | 028 |
| PW11 | Comments: the three lists; the user, `coderabbitai[bot]` with type `Bot`: `judge`; `coderabbitai` with type `User` or `Organization`, another bot and another person: `show` | 029 |
| PW12 | An edited comment is new again. The same comment is not. A comment that was settled as `show`, and then the session is signed in with the account of its writer: new again, now as `judge` (D96). One that comes between `comments` and `comments done` stays new | 029 |
| PW13 | `gh` fails 3 times, then the PR is merged: `end merged`. `gh` fails for 30 minutes: exit 1 | 032 |
| PW14 | A new `start` while `wait` runs: `end taken over`. `wait` and `rerun` of the first session: the same, and no run starts | 033 |
| PW15 | The marker holds the live process id during `wait` and is gone after it, also after a SIGTERM | 038 |
| PW25 | `gh pr view` gives a state that does not exist, or a head that is no sha: `no answer`, never `safe` | 032 |
| PW16 | A conflict with no checks: `merge base`, not `wait checks` | 030 |
| PW17 | A second `wait`: the first one ends with `replaced`, and the marker still holds the id of the second one | 028, 038 |
| PW18 | A failed check and a cancelled one with the link of a run that is no run of the head: `ci <name> app` | 005 |
| PW19 | `gh` hangs at each look: `no answer for 30 minutes` when looks and sleeps together make 30 minutes | 032 |
| PW20 | `wait` cannot print `safe`: the next `wait` prints it | 025 |
| PW21 | A run ends with a new failed job between the two reads of row 15: never `safe` | 024 |
| PW22 | GitHub shows the old head with green checks at the first read and the new head at the second one: `wait checks` | 005, 024 |
| PW23 | Two failed runs, a rerun of the first, its attempt 2 still runs: `wait checks`, not `ci` | 005 |
| PW24 | `go-on` after `ask no-checks`, then the test check passes on this commit: `suite`, because after a "go on" only the suite decides (D103) | 024 |
| PW27 | `go-on` on this commit, then the named test check passes on it. With no suite result: `suite`. After `suite fail`: `ci full test suite`. After `suite pass`: goes on. Never `ready` or `safe` before the suite passed. Both starts: after `ask no-checks` the runs come back green, and after `ask skipped` the check ran again. `suite fail` with no `go-on`: the check counts, goes on. After a new `start`, which clears `suite_ok`: the check counts, goes on (D103) | 024 |
| PW26 | After `rerun`, GitHub does not list this run any more. Its failed check is still there: `ci <name> app`. The check is gone too, and each other check passed: goes on, never `wait checks` for ever (D93) | 005 |
