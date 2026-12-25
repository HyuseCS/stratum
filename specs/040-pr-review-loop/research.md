# Research: 040-pr-review-loop

Each item: what was chosen, why, and what was not chosen. "Measured" means a command showed it. "Docs" means the documentation says it and nothing here ran it. "Today" means `main` before this feature.

## R1. One script holds the order, one text file holds the judgement

- **Decision**: a new script `scripts/st-pr-loop.sh` (bash that runs `python3 -I`, like `scripts/st-advisor-config.sh`) keeps the loop record and says the next step with one command, `next`. A new file `skills/st-pr/loop.md` says how to do each step. `skills/st-pr/SKILL.md` keeps the scope, the draft, the gate and the creation of the PR, and then hands over to `loop.md`.
- **Why**: these rules must hold after a compaction, or a session can get them wrong: the order (FR-004, FR-006), the counts (FR-022), the coverage of commits (FR-021), the push check (FR-020), the takeover (FR-033) and "safe to merge" (FR-024). One decision function with a test holds them all. Diagnosis, the judgement of a finding and the words of the report need a model, so they stay text.
- **Not chosen**: text only (a compacted session loses the count, and no test can fail). One script per part (watch, checks, record): they need the same state, so they would copy it. A new skill: no FR asks for one.

## R2. The watch and the CI wait are the same command

- **Decision**: `wait` runs `next` again and again, and ends only when there is something to do: each answer but `wait ...` and the `safe <sha>` that was already told. It runs as a background Bash command. A look each 20 s while CI, a review or the ready mark is due, each 60 s when the PR is safe to merge.
- **Why**: a background Bash command costs no model work until it exits (FR-028). The Monitor tool ends after 30 minutes at most, so it would wake the model.
- **Cost**: `next` reads only what the row it is at needs (contract C1, "What is read when"). Requests per read, counted with `GH_DEBUG=api` and `gh` 2.108.0 on this repo: `gh pr view` 1, `gh pr checks` 4, `gh run list` 2. Each comment list and `gh api user` is 1 for one page (not counted).

  | State | Requests per look | Per hour (worked out) |
  |-------|-------------------|-----------------------|
  | `wait review`, each 20 s | 1 | 180 |
  | `wait checks`, `wait mergeable`, each 20 s | 8 (view 1, checks 4, runs 2, view again 1) | 1440 |
  | `wait ready`, each 20 s | 12 (these 8, three lists, the login) | 2160 |
  | `safe`, each 60 s | 12 | 720 |

  A list with more pages costs more. GitHub allows 5000 per hour (docs).
- **Not chosen**: `gh event listen` (new in `gh` 2.108.0; its help text was read, it was not run). The help says: a preview for enabled accounts, only `github.com`, no events for inline review comments, no replay of lost events, a subscription that ends after 24 hours. FR-029 needs the inline comments, so the poll would stay in any case.

## R3. Checks of the head commit

- **Decision**: read the head commit with `gh pr view`, then `gh pr checks <n> --json name,bucket,link,workflow`, then the head commit again. The list counts only when both reads give the local HEAD. With CI in the repo, at least one workflow run of that commit must exist (`gh run list --commit <sha>`), and each run must be complete.
- **Why**: `gh pr checks` has no commit field, and it already drops the older run of a repeated check. An app's check can finish before the first workflow run is listed, so a short list can look complete. After a push the old checks can still show.
- **Facts**: 4 of 60 measured `pull_request` runs took more than 900 s, which is the wait of today (45 looks of 20 s). GitHub does not run `pull_request` workflows while the PR has a conflict (docs), so `next` handles a conflict before it looks at checks. `mergeable` can be `UNKNOWN` right after a push: that means look again.
- **The tests ran (D37, D38)**: "all checks pass" is also true when only a lint check or an app check ran. So `next` goes on only when a check that the session named passed on this commit, or the full suite passed here. The session names it when the checks have ended (`name tests`), from the list of the PR, because at the start no name is on GitHub yet.
- **Name of a matrix check**: GitHub shows `<job> (<values>)` for each part. So a name fits itself and itself plus ` (`. Each check that fits must pass.
- **A new run of a failed check**: `gh run list --json` has the field `attempt` (read in its help). GitHub can show the old failure for some time after `rerun`, so the run is pending until a newer attempt is complete, while GitHub lists it for the commit (D93). The link of `gh pr checks` holds the run id (measured on PR 186). `gh run rerun` needs a complete run, so a failed job counts only when its run is complete.
- **Known from live check L3**: `gh run rerun --failed` also starts a cancelled job again.
- **A workflow file that GitHub cannot read** (live check L3): it makes a failed run with no job, and `gh pr checks` does not list it. So a failed run of the head commit with no check counts as a failed check (D83).

## R4. Comments

- **Decision**: three REST lists: `issues/<n>/comments`, `pulls/<n>/reviews`, `pulls/<n>/comments`. A comment is known by its id and a hash of its text and of who it is for (`judge` or `show`), so an edit makes it new again, and so does a change of the signed-in account (D96). The two accounts are the login of `gh api user` and `coderabbitai[bot]` with type `Bot`.
- **Why**: the inline comments are only in the REST list, and a review has no edit time there. The plain name `coderabbitai` is another account (an organization).
- **Not chosen**: a time stamp as the only key (two comments in one second, and a review edit shows no time). The record still keeps the time of the last look (FR-033).

## R5. Place of the loop record

- **Decision**: `<main checkout>/.stratum/advisor/pr/<n>.json`. In a bare repo or a submodule the git common dir takes the place of `<main checkout>` (D74).
- **Why**: `.stratum/advisor/` is already git-ignored in each project (`scripts/st-update.sh`, `IGNORE`), already in the local file table of `DESIGN.md`, and survives a removed worktree. A review in the Codex tab compares changed files, and ignored files are left out, so a record write does not block a review.
- **Owner**: `CLAUDE_CODE_SESSION_ID` plus a run number. The variable is set in the Bash tool (seen in this session, also in a subagent's shell). A compaction keeps it (docs).

## R6. Place of the limit

- **Decision**: `.stratum/review-limit`, one line with a whole number. The checkout's own file first, else the main checkout's. Read and written by `st-pr-loop.sh limit`. The user's command is `/stratum:st-model reviews <n>`.
- **Why**: FR-040 forbids `advisor.json`. A name with no `.json` or `.md` needs no row in `scripts/st-update.sh`, because a project without the file uses 5.
- **Not chosen**: a new skill for one number.

## R7. The reviews

- **Decision**: `scripts/st-advisor.sh review <base> --brief <file>` puts the text of the brief in the Codex prompt. The loop script writes the brief. `/stratum:st-advisor` gets a "Loop form" that uses it. The two forms of today do not change.
- **Why**: the prompt of today says "Read only the inputs named below and the files they cite", so it must say that the callers are allowed too (FR-008). The third argument of today means "a plan to check the diff against", which is another thing. The text goes in the prompt and not as a path, because a file outside the worktree can cause a prompt in the Codex tab.
- **Base**: `git merge-base origin/<base> HEAD` after a fetch. The stored `baseRefOid` of a PR can be old (measured: 30 files against 7, 37 against 23, 60 against 27).
- **CodeRabbit**: `coderabbit review --agent --fresh --committed --base-commit <base>`. A finished review has a `complete` line with `review_completed`. `review_skipped` can come with exit 0 and is no review. At the usage limit the tool names a command with `--use-credits`: the loop never runs it (all three read in the installed version 1.20261221.1).

## R8. The push rule of the guard

- **Decision**: a second function beside `own_push()` in `hooks/st-git-guard.py`. The loop over the git config in `own_push()` becomes a shared function, with no change for workers (later D91 gave a `--push` worker the commit form). The mode comes from the guard file, else, in a linked worktree with no guard file, from the main checkout's file, else from `CLAUDE_PLUGIN_OPTION_PUSH`.
- **Why**: the worker rule needs a pane, a URL digest and autonomous mode. A normal session has none of them, so one function with flags would mix two sets of conditions, and L21 shows what a missed condition costs.
- **Facts**: `judge()` got no agent id, so `main()` passes it now. A repo whose `origin/HEAD` is `develop` can still have `main`, so all three names are excluded. A worker's guard file has no `push` key, so a plain "first value found" would give a worker the user's `auto`: the new function (`user_push()`) gives no free push in a worker session. A headless worker runs with `dontAsk`, so the guard never answers `allow`. It also has no worker marker, so its `claude -p` call denies `git push` (contract C5).
- **A wrong value**: `mode()` falls through to the plugin option, and `guard_file()` reads a broken file as empty. For `push` both would turn an `ask` into the user's `auto`, so C2.1 has its own order.
- **Known limit**: an edit of `.git/config` or of a file under `.git/refs`, with the Edit tool or a shell redirect, gets past the rules on `git remote` and `git symbolic-ref`.
- **Known limit**: a plugin option can also be written in `~/.claude/settings.json`. FR-036 names only guard files, so a write there is not covered.

## R9. The question before a write to a guard file

- **Decision**: the match in `lock2()` of `hooks/st-approve.py` for `git-guard.json` becomes a function. A worker session still gets a deny. A normal session gets `ask`.
- **Plain git forms (D39)**: `git add`, `commit`, `diff`, `log`, `show` and `status` do not write the file, so they ask nothing in a normal session. The function is `guard_read()` with these forms as more first words. With `diff`, `log` or `show`, a `$`, a `{`, a `*`, a `?`, a `[` or a backtick in the command asks, because the shell can build `--output` from them (D42). D60 adds the rule on brackets for each command that names the file. Measured on a copy of the hook: 11 harmless commands silent, 26 others asked.
- **Known limit**: it is a text match. A few harmless commands that name the file still ask: `sed -n`, `rg`, `test -f` and `git -C <dir> diff`. And `/stratum:st-init` and `/stratum:st-update` write this file, so the user gets the question there too.

## R10. Workers

- **Decision**: while `wait` runs it holds its process id in `<git dir of the worktree>/st-pr-wait`. `scripts/st-worker.sh` does not say `stopped` or `stalled` while that process lives. `wait` also runs during a review, so the same file covers a long review.
- **After the result file**: `st-worker.sh watch` already goes on past a `finished` it has reported, and reports a later dialog as `blocked` (read in the code of `watch`). So the orchestrator runs `watch` for a worker with an open PR. It runs it with `--pr`, so `watch` also says `gone` when the pane of such a worker goes away (D87).
- **Known from live check L6a**: herdr shows a session that waits on a background command as `done`.

## R11. Which text changes

The list is in plan.md, "Texts that change (FR-041)". Each entry has the file, the line and the test that pins it.

A second search of the whole repo after Inspect, with `git grep -nIiE` over `README.md`, `DESIGN.md`, `docs`, `skills`, `agents`, `workflows`, `hooks`, `scripts`, `procedures`, `templates` and `.claude-plugin` (not `atlas.html`, which is built):

| Words | New places found |
|-------|------------------|
| `git push`, `a push`, `pushes`, `never push`, `push only`, `push asks` | none past README.md:296-297 and the places of F12 |
| `rounds`, `round cap`, `confirming` | none |
| `ready when`, `CI passes`, `checks pass`, `draft PR`, `pull request` | none: data.mjs:202 and skills-tools.c4:46 were listed |
| `git-guard`, `git guard` | data.mjs:168 and SYSTEM.md:294 (what the guard reads), hooks.c4:199 (what `st-approve.py` answers) |
| `st-pr`, `coderabbit`, `advisor mode`, `plugin option`, `git remote`, `headless` | README.md:32 (what `st-init` asks) |

The new places are LT87, LT90 and LT92. The places that stay true are in C6.8.

## R12. Baseline

Run on this branch before any build, all green: `test_git_guard.py` (176 tests, 80 s), `test_approve_hook.py` (123 tests, 141 s), `test_pr_skill.sh`, `test_on_demand.sh`, `test_advisor_rules.sh`, `test_worker_rules.sh`, `test_local_files.sh`, `test_pin_unique.sh`, `test_advisor_config.sh`, `test_model_files.sh`, `test_update_items.sh`, `test_test_scope.sh`, `test_lane_steps.sh`. Not run: `test_advisor.sh`, `test_st_worker.sh`, `test_harness_model.sh` and `test_upstream_text_yaml.py`. Task T001 runs them.

## R13. The walk through `next`

Rows 2 to 7 have the numbers from before D87 and D90: the name of the answer counts.

Each state of the spec, read from row 1 down in contract C1. "Row" is the row that must fit first. "Ends by" says what makes the answer change, so no answer comes back for ever with no one asked. "R15" is the table of row 15.

| State (spec) | Row and answer | Ends by |
|--------------|----------------|---------|
| US1-1 draft, tests passed | 18 `ready` | `ready`, then 22 `review full` |
| US1-2 draft, checks run or fail | 15 `wait checks` or `ci` | GitHub, or a fix |
| US1-3 review with a HIGH | 8 `judge`, 12 `fix`, 13 `push`, 15 `wait checks`, 22 `review full` | each step writes the record |
| US1-4 clean first review | 23 `safe` | the watch |
| US1-5 MEDIUM or LOW | 12 `fix`, then 22 `review light`. Listed: 23 | `commit` or `record` |
| US1-6 not about the PR | 8 `judge`, then no row fits | `record`, with `agrees` for a HIGH |
| US1-7 LOW that is really HIGH | 8, then 12. `listed` is refused | `commit` |
| US1-8 same area again | 9 `ask area` | the user, `continue area` |
| US1-9 limit reached | 11 or 21 `ask limit reviews` | the user, `continue reviews`, or `listed` for MEDIUM and LOW |
| US1-10 update of a ready PR | 15, 17, 22. Never 18 or 19 | as US1-1 |
| US1-11 update with nothing new | 15 (the tests of this commit), 23 `safe` | the watch |
| US1-12 failed review | 22 again, then 20 `ask review failed` | the user, `continue failed` |
| US1-13 merge before safe | not in `next`: LT42 | the user |
| US2-1 the PR broke a check | 15 `ci`, 12 `fix`, 13 `push`, 15 | `record`, `commit` |
| US2-2 another cause, cancelled | 15 `ci`, `rerun`, 15 `wait checks` until the new attempt ends | second time: `ask check`. A new run by the user on GitHub counts as a newer attempt |
| US2-2 failed app check | 15 `ci ... app` | a fix, or the user (LT7) |
| A workflow file that GitHub cannot read (D83) | 15 `ci ... no jobs` | a fix, or the user (LT105) |
| US2-3 limit of CI fixes | 10 `ask limit ci` | the user, `continue ci` |
| US2-4 weakens a test | not in `next`: LT21, and the brief of the next review | the user |
| US2-5 slow, or no run at all | 15: `wait` says `slow checks`, or `ask no-checks` | GitHub, or the user |
| US3-1 to US3-6 | not in `next`: contract C2 | the guard |
| US4-1 conflict | 14 `merge base`, 13 `push`, 15 `wait checks` while GitHub shows the old head and its conflict, 22 `review full` | `commit merge`, then GitHub |
| US4-2, US4-3 comments | 17 `comments` | `record`, then `comments done` |
| US4-4 a commit that the loop did not make | here and on GitHub: 22 `review full`. Only here: 13 `push`, and `check push` asks (D93). Not here: 6 `ask remote commits` | the user (LT83) |
| US4-5, US4-6 merged, closed | 2, 3 | the end |
| US4-7 seven days | `wait`: `ask week`, at each answer that goes on | the user |
| US5 no Codex, CodeRabbit missing | the same rows. The reviewer changes (LT44, LT45) | as US1 |
| US6 limit 1 | 11 after the first review | the user |
| A fix needs a changed file | `check work`: `ask changed files` | the user |
| Other branch checked out | 4 `ask branch` | the user |
| Old commit on GitHub after a push | 15 `wait checks` | GitHub, `slow checks` after 30 minutes |
| No CI | 15 `wait checks` for 2 minutes, then `suite` | `suite pass` or `fail` |
| No tests at all (D40) | 15 `suite`, or `ask skipped` with a lint check | the user, one time per run: `suite none`, then 18 or 23 with the fact line |
| Test check skipped or missing | 15 `ask skipped`, `suite` | the user, then the suite |
| Only a lint or app check | 15 `name tests`, then `ask skipped` or `suite` | `tests` |
| CI does not run (path filter) | 15 `ask no-checks`, then `suite` | the user, then the suite |
| Conflict before safe | 14, before the checks | `commit merge` |
| Auto-merge on | `ready` and `check push`: `ask auto-merge` | the user |
| Set back to draft by the user | 19 `wait ready`. 14, 15 and 17 still come first | the user |
| Compaction in a review | 5 `wait review` | LT10: `review-end failed` when no reviewer runs |
| Compaction between a commit and its record | 12 `fix` again | LT23: ask as `check push` asks, then only record it (D93) |
| Compaction in a merge | 14 again | LT24: finish the merge when this run started it, else ask the user (D82) |
| Compaction between judging a comment and `comments done` | 17 again | `record` with the same finding, `comments done` |
| Branch name used again | another PR number, another record | - |
| GitHub fails | `no answer`, exit 1 | LT4: the session starts `wait`, which tries again and ends after 30 minutes, and the user is told |
| Two sessions, one PR | 1 `end taken over` | the end |
| New run at the limit | 10, 11 or 21 | the user |
| Codex busy | 5 `wait review` for 2 minutes, then `review-end busy` and 22 again | LT11: told after 30 minutes |
| Secret | 7 `ask secret`, then 12 for its removal | the user, `revoked` |

The walk found these holes. Each one is closed in C1 or C6:

- H1. The yes to `ask remote commits` changes files, and it stood before `wait review`. Now `wait review` is row 5 (PL41).
- H2. Right after a push GitHub shows the old head, so `next` said `push` again. Row 13 now looks at the ref of the push (PL38).
- H3. Two `wait` could run at one time. The one that ends would take the marker of the other away, and with `told` one of them stays silent. Now the older one ends with `replaced` (PW17).
- H4. `gh run rerun` needs a run that is complete, but `ci` came at the first failed job. Now a failed job counts when its run is complete (PW1).
- H5. While the user keeps the PR a draft, no comment was read. Comments are now row 17, before the ready rows (PL40).
- H6. One commit that fixes two findings had no rule. It is one entry, and its `light` is worked out again (PL39).
- H7. The user marks the PR ready before the loop, then sets it back: the loop would have marked it ready again. Each look that sees it ready now counts (PL8).
- H8. `suite pass` is refused with a changed file of the user, so `suite` would come back for ever. LT8 asks the user.
