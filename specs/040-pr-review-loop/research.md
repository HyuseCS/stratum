# Research: 040-pr-review-loop

Each item: what was chosen, why, and what was not chosen. "Measured" means a command showed it. "Docs" means the documentation says it and nothing here ran it.

## R1. One script holds the order, one text file holds the judgement

- **Decision**: a new script `scripts/st-pr-loop.sh` (bash that runs `python3 -I`, like `scripts/st-advisor-config.sh`) keeps the loop record and says the next step with one command, `next`. A new file `skills/st-pr/loop.md` says how to do each step. `skills/st-pr/SKILL.md` keeps the scope, the draft, the gate and the creation of the PR, and then hands over to `loop.md`.
- **Why**: these rules must hold after a compaction, or a session can get them wrong: the order (FR-004, FR-006), the counts (FR-022), the coverage of commits (FR-021), the push check (FR-020), the takeover (FR-033) and "safe to merge" (FR-024). One decision function with a test holds them all. Diagnosis, the judgement of a finding and the words of the report need a model, so they stay text.
- **Not chosen**: text only (a compacted session loses the count, and no test can fail). One script per part (watch, checks, record): they need the same state, so they would copy it. A new skill: no FR asks for one.

## R2. The watch and the CI wait are the same command

- **Decision**: `wait` runs `next` again and again, and exits when the answer changes. It runs as a background Bash command. A look each 20 s while CI, a review or the ready mark is due, each 60 s when the PR is safe to merge.
- **Why**: a background Bash command costs no model work until it exits (FR-028). The Monitor tool ends after 30 minutes at most, so it would wake the model.
- **Cost**: `next` reads only what the row it is at needs (contract C1, "What is read when"). Requests per read, counted with `GH_DEBUG=api` and `gh` 2.108.0 on this repo: `gh pr view` 1, `gh pr checks` 4, `gh run list` 2. Each comment list and `gh api user` is 1 for one page (not counted).

  | State | Requests per look | Per hour (worked out) |
  |-------|-------------------|-----------------------|
  | `wait review`, each 20 s | 1 | 180 |
  | `wait checks`, `wait mergeable`, `wait ready`, each 20 s | 8 (view 1, checks 4, runs 2, view again 1) | 1440 |
  | `safe`, each 60 s | 12 (these 8, three lists, the login) | 720 |

  A list with more pages costs more. GitHub allows 5000 per hour (docs).
- **Not chosen**: `gh event listen` (new in `gh` 2.108.0; its help text was read, it was not run). The help says: a preview for enabled accounts, only `github.com`, no events for inline review comments, no replay of lost events, a subscription that ends after 24 hours. FR-029 needs the inline comments, so the poll would stay in any case.

## R3. Checks of the head commit

- **Decision**: read the head commit with `gh pr view`, then `gh pr checks <n> --json name,bucket,link,workflow`, then the head commit again. The list counts only when both reads give the local HEAD. With CI in the repo, at least one workflow run of that commit must exist (`gh run list --commit <sha>`), and each run must be complete.
- **Why**: `gh pr checks` has no commit field, and it already drops the older run of a repeated check. An app's check can finish before the first workflow run is listed, so a short list can look complete. After a push the old checks can still show.
- **Facts**: 4 of 60 measured `pull_request` runs took more than 900 s, which is the wait of today (45 looks of 20 s). GitHub does not run `pull_request` workflows while the PR has a conflict (docs), so `next` handles a conflict before it looks at checks. `mergeable` can be `UNKNOWN` right after a push: that means look again.
- **Skipped checks**: the session names the check that runs the project's tests. The script checks that this one passed on the commit (D27).

## R4. Comments

- **Decision**: three REST lists: `issues/<n>/comments`, `pulls/<n>/reviews`, `pulls/<n>/comments`. A comment is known by its id and a hash of its text, so an edit makes it new again. The two accounts are the login of `gh api user` and `coderabbitai[bot]` with type `Bot`.
- **Why**: the inline comments are only in the REST list, and a review has no edit time there. The plain name `coderabbitai` is another account (an organization).
- **Not chosen**: a time stamp as the only key (two comments in one second, and a review edit shows no time). The record still keeps the time of the last look (FR-033).

## R5. Place of the loop record

- **Decision**: `<main checkout>/.stratum/advisor/pr/<n>.json`.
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

- **Decision**: a second function beside `own_push()` in `hooks/st-git-guard.py`. The loop over the git config in `own_push()` becomes a shared function, with no change for workers. The mode comes from the guard file, else, in a linked worktree with no guard file, from the main checkout's file, else from `CLAUDE_PLUGIN_OPTION_PUSH`.
- **Why**: the worker rule needs a pane, a URL digest and autonomous mode. A normal session has none of them, so one function with flags would mix two sets of conditions, and L21 shows what a missed condition costs.
- **Facts**: `judge()` gets no agent id today, so `main()` must pass it. A repo whose `origin/HEAD` is `develop` can still have `main`, so all three names are excluded. A worker's guard file has no `push` key, so a plain "first value found" would give a worker the user's `auto`: the new function ends at once for a worker session. A headless worker runs with `dontAsk`, so the guard never answers `allow`.
- **Known limit**: a plugin option can also be written in `~/.claude/settings.json`. FR-036 names only guard files, so a write there is not covered.

## R9. The question before a write to a guard file

- **Decision**: the match in `lock2()` of `hooks/st-approve.py` for `git-guard.json` becomes a function. A worker session still gets a deny. A normal session gets `ask`.
- **Known limit**: it is a text match. A command that names the file and is not a plain read asks too, for example a commit message with the file name.

## R10. Workers

- **Decision**: while `wait` runs it holds its process id in `<git dir of the worktree>/st-pr-wait`. `scripts/st-worker.sh` does not say `stopped` or `stalled` while that process lives. `wait` also runs during a review, so the same file covers a long review.
- **After the result file**: `st-worker.sh watch` already goes on past a `finished` it has reported, and reports a later dialog as `blocked` (read in the code of `watch`). So the orchestrator runs `watch` for a worker with an open PR. No new option is needed.
- **Not known**: whether herdr shows `idle` or `working` for a session that waits on a background command. The change is right in both cases. Live check L6a shows which.

## R11. Which text changes

The list is in plan.md, "Texts that change (FR-041)". Each entry has the file, the line and the test that pins it.

## R12. Baseline

Run on this branch before any build, all green: `test_git_guard.py` (176 tests, 80 s), `test_approve_hook.py` (123 tests, 141 s), `test_pr_skill.sh`, `test_on_demand.sh`, `test_advisor_rules.sh`, `test_worker_rules.sh`, `test_local_files.sh`, `test_pin_unique.sh`, `test_advisor_config.sh`, `test_model_files.sh`, `test_update_items.sh`, `test_test_scope.sh`, `test_lane_steps.sh`. Not run: `test_advisor.sh`, `test_st_worker.sh`, `test_harness_model.sh` and `test_upstream_text_yaml.py`. Task T001 runs them.
