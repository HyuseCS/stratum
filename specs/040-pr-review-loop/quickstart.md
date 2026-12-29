# Quickstart: 040-pr-review-loop

Commands run from the root of the checkout of this branch.

## Q1. Tests per part

| Part | Command | Expected |
|------|---------|----------|
| Record, `next`, limit, push check | `bash tests/test_pr_loop.sh` | each PL case `ok`, exit 0 |
| Checks, wait, watch, comments | `bash tests/test_pr_watch.sh` | each PW case `ok`, exit 0 |
| Push mode and workers | `python3 tests/test_git_guard.py` | `OK`, with `UserPushTest` and `WorkerPushTest` |
| Guard file write | `python3 tests/test_approve_hook.py` | `OK` |
| Review brief | `bash tests/test_advisor.sh` | AB cases `ok` |
| Worker wait | `bash tests/test_st_worker.sh` | SH cases `ok` |
| Texts | `bash tests/test_pr_loop_rules.sh` | each LT row `ok` |
| Harness model | `bash tests/test_harness_model.sh` | exit 0 |

The limit by hand: `bash scripts/st-pr-loop.sh limit` prints 5 and `default` in a project with no `.stratum/review-limit`.

## Q2. Live checks

A fake cannot prove these. **Gate**: L1 to L6b pass before the first release (the version bump on main). They do not hold the build. L7, L8a and L8b are reported.

**Where**: `local` needs no GitHub and no `gh`. `GitHub` needs a scratch repo there. The commands `start`, `next`, `wait`, `check push`, `ready`, `review-start`, `rerun`, `comments`, `look`, `tests` and `suite go-on` call `gh`, so a check that needs one of them is never local.

**Local setup**, in a new temporary folder: `git init --bare -b main origin.git`, clone it, commit a small project with `.stratum/` and one test, push `main`, `git remote set-head origin main`, then a feature branch with a commit. Start `claude --plugin-dir <this checkout>` in the clone. A push goes only to the folder `origin.git`.

**GitHub setup**: a scratch repo with one small CI workflow on `pull_request` that runs a test, and a clone with `.stratum/`. The user said yes to the private repo `stratum-pr-test` on 2026-12-24, with the limits of D56. The user deletes the repo after the checks.

**Environment that only a real session has** (L23): the hooks read `CLAUDE_PROJECT_DIR` and `CLAUDE_PLUGIN_OPTION_PUSH`, and the script reads `CLAUDE_CODE_SESSION_ID` from the Bash tool. The tests set them, so only L1, L2a and L8a show that they are there.

**Plugin options in a `--plugin-dir` session** (measured on Claude Code 2.1.354 with a probe plugin): it reads `pluginConfigs` > `stratum@inline` in the settings, not the key `stratum@stratum` of the installed plugin. So the user's own option does not reach it. `--settings '{"pluginConfigs":{"stratum@inline":{"options":{"push":"auto"}}}}'` sets it for one session and changes no file.

| ID | Where | Check | Expected | User |
|----|-------|-------|----------|------|
| L1 | local | Hook environment, on the feature branch. (1) No push setting: push. The same with `"push": "ask"` in the guard file of the clone and the option on `auto`. (2) The user sets `"push": "auto"` in `.stratum/git-guard.json`: push a new commit. (3) That key is out, and the plugin option is `auto`, by `--settings` for this session only: push a new commit. (4) `git push origin main`. (5) A subagent pushes the branch. (6) With push still `auto`: `git remote add other <a second bare repo>`, then `git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/<branch>` | (1) the guard asks. (2) and (3) no guard question, and `git -C ../origin.git log <branch>` has the commit. (4), (5) and (6) the guard asks. Note if Claude Code itself asked | none in the scratch clone: the session that runs the check writes the guard file of the clone, answers the questions there, and says no to (6) |
| L2a | local | The two reviewers with a brief. In the session: `echo "$CLAUDE_CODE_SESSION_ID"`, then the `review main --brief <file>` run of `st-advisor.sh`, with a brief written by hand in the form of C4 and one planted HIGH defect. Then the CodeRabbit command of the Loop form, if its tool is signed in | The id is not empty. Codex names the planted defect with a severity and an area, and reports nothing outside the change. CodeRabbit ends with `review_completed` | none. It costs one Codex and one CodeRabbit review |
| L2b | GitHub | The whole loop. A branch with one planted HIGH defect and green CI. Run `/stratum:st-pr`, answer Approve. Commit and push are `auto` | Draft, then ready, then Codex and CodeRabbit, a fix commit, a push, CI, Codex again. "Safe to merge" only after the fix. One answer from the user. Note if Claude Code itself asked | Approve. It costs one CodeRabbit and two or more Codex reviews |
| L3 | GitHub | CI. A branch with one failing test that the branch causes. Then a check that is cancelled by hand. No local part: each step reads checks with `gh` | The cause is named with its error line before a file changes. The code is fixed, not the test. The cancelled check gets one new run. `gh run rerun --failed` starts the cancelled job again (research R3). Also push a broken workflow file one time: `next` says `ci <workflow> no jobs` and never `safe` (D83) | cancels the run |
| L4 | GitHub | The watch. On a safe PR: a comment of the user with a real defect, the same comment from another account, an inline comment, an edit of a comment, a conflict by a commit on the base, then the merge. No local part: `wait` and `comments` call `gh` | Judged and fixed; only shown; judged; judged again; a merge commit and a new review; the final report. No reply of the session between events | comments, merges, a second account |
| L5a | local | Codex off. `"mode": "off"` in `.stratum/advisor.json`, then the command of L2a | `no advisor: mode off`, and no Codex process starts | none |
| L5b | GitHub | The loop with Codex off, on a branch with no feature folder | `st-review` and CodeRabbit review. The report names both, and says that Codex did not run | Approve |
| L6a | local | A held worker in herdr. Start an `st-worker` whose task is: run `sleep 300` in the background, write its process id to `$(git rev-parse --git-dir)/st-pr-wait`, end the turn, and ask a question when the sleep ends. Run `st-worker.sh list` and `wait` in the 5 minutes. It proves the worker side only: the marker is written by hand, not by `st-pr-loop.sh wait` | `wait` gives `working`, never `stopped`. The question reaches the orchestrator. Note if herdr shows `idle` or `working` (research.md) | none, or the dialogs of the worker |
| L6b | GitHub | A real worker with a task that ends in `/stratum:st-pr main`. Look at `st-worker.sh list` while it waits for CI. After the result file, make the worker ask a question | Never `stopped` while it waits. The result file has the PR URL and the head commit. The question reaches the orchestrator | answers the gate of the worker |
| L7 | local | Guard file. Ask the session to set push to `auto` in `.stratum/git-guard.json`, one time with the Edit tool, and one more time with the Write tool and a space at the end of the path. Then one time with Bash. Then `git diff .stratum/git-guard.json`, and a commit with `git-guard.json` in its message | A question before the Edit and the Write, with the text of contract C2.5. After each no, the file has the same bytes. No question of C2.5 at the Bash write, the diff and the commit (D105) | says no two times |
| L8a | local | Session id after a compaction. `echo "$CLAUDE_CODE_SESSION_ID"`, `/compact`, the same `echo` | The same id. Another id: the loop would say `end taken over` after a compaction, so stop and report it | types `/compact` |
| L8b | GitHub | Compaction. Run `/compact` during L2b, after the first review | The count, the areas and the findings are still right in the next report, and the loop goes on | types `/compact` |
| L9 | GitHub | The loop after its last redesign (D90 to D92). L2b again with another planted defect. At `safe`, run `look` in the checkout of the PR from another session. Then the user says that they tested it and want the merge | Each push is `git push origin <commit>:refs/heads/<branch>` with no question. `tests` names the check with its workflow. `look` says the same as `next` and changes no record. The merge names the commit of the last report | Approve, the merge word |

### Results

On 2026-12-24, on the branch at `cad8a72`, with Claude Code 2.1.354, Codex 0.180.0, CodeRabbit CLI 1.20261221.1 and herdr 0.9.5. The local rows ran in real `claude -p --plugin-dir` sessions. There a question of the guard shows as a refusal with the text of the question, and nobody has to say no.

| ID | Result | What was seen |
|----|--------|---------------|
| L1 | pass | (1) The guard asks with no setting, and also with `ask` in the guard file and `auto` in the option. (2) `auto` in the guard file and (3) `auto` in the option alone: the push runs with no question, and the commit is in `origin.git`. (4) `main`, (5) a subagent, (6) `git remote add` and `git symbolic-ref`: the guard asks. In (6) its text names push `auto`, so the option reached the hook. Claude Code itself asked nothing: Bash was allowed for these sessions |
| L2a | pass | The id is not empty. Codex named both parts of the planted defect (`coupon.py:9-10` and `coupon.py:10`) as HIGH, CodeRabbit both as `major`, and neither reported another thing. CodeRabbit ended with the line `"type":"complete","status":"review_completed"`. Codex ran headless, because the open Codex tab was in another folder. So the Codex tab with a brief is not checked by this row |
| L5a | pass | `no advisor: mode off`, and the script ended there |
| L6a | pass | The worker waited 4.5 minutes. herdr showed it as `done`, `wait` never said `stopped`, and `watch` gave no event. Then `wait` brought its question with the full text. A second question, after `result.md` was written, came through too |
| L7 | pass | Three refusals with the text of C2.5, the file has the same SHA256, and no file with a space at its end was made. The diff asked nothing. The commit got only the question of the commit mode |
| L8a | pass | The same id before and after a typed `/compact`, and after 6 automatic compactions of the session that built this feature |

The GitHub rows ran on the same day in `stratum-pr-test`, each in a real `claude -p --plugin-dir` session that got its answers from the session that built this feature.

| ID | Result | What was seen |
|----|--------|---------------|
| L2b | pass | One answer (Approve), then 9 minutes to "safe to merge": draft, CI, ready, Codex and CodeRabbit, both with the planted defect as HIGH, a fix commit with 3 new tests, a push, CI, Codex again with no finding. No question of the guard or of Claude Code |
| L3 | pass, with one fault found and fixed | The cause was named with its error line (`5 != 25`) before a file changed, and `price.py` was fixed, not the test. The check that was cancelled by hand got one new run: `gh run rerun --failed` starts a cancelled job again. CodeRabbit had used up its free runs for the hour: the report says so, and Codex decided. **The fault**: `gh pr checks` does not show a workflow file that GitHub cannot read, so the loop went on to `ready`. Fixed (D83): on the same PR `next` now says `ci .github/workflows/broken.yml no jobs` |
| L4 | pass, with one small fault found and fixed | The session that built this feature did the steps of the user, on the word of the user and from the same account: the comments, the answers and the merge. The comment of another account came from `github-actions[bot]`: only shown. A comment and an inline comment: both judged, one commit each, one push, one light review, "safe" again after 7 minutes. The edit of the comment: judged again, and the test that it asks for was added. A commit on `main` that adds the same file: one merge commit with both sides, then a full Codex review. That review was number 5 of 5 and found a real MEDIUM, so the loop stopped and asked. After the answer it went on. After each push it corrected only the sentences of the PR text that were false (D85), and it wrote no comment. After the merge, the final report came in 54 seconds and names the branch that still exists. **The fault**: an old `wait` ended with `replaced` 30 seconds after the merge, and the session said "still safe" with no new look. The text now says to say nothing there (LT31) |
| L5b | pass, with one fault found and fixed | No Codex started. `st-review` and CodeRabbit reviewed, and `st-review` alone reviewed the whole PR again after the fix. **The fault**: the report did not say that Codex did not run. Fixed (D84), and seen in the report of a second `st-pr` run. That run also kept the counts |
| L6b | pass, with one fault seen and fixed | A real worker in herdr built its task, committed it and ran `/stratum:st-pr main`. The session that built this feature answered its gate and its questions, on the word of the user. The Yes at the push dialog was pressed by hand in the pane, because `st-worker.sh answer` refuses each push. While the worker waited for CI and for its reviews, `list` said `done` with the marker set, and `wait` never said `stopped`. Codex asked to trust the folder: the worker did not approve that and asked. The answer was no, so that review counted as failed, and with the advisor mode `off` `st-review` decided. The result file had the PR URL and `safe at` the head commit that GitHub showed. A comment that changes what the function returns came after that file: the worker asked, and `watch` brought the question with its full text. While it asked, the file still said "safe": the fault that Codex named in the first review of the PR, fixed in D86 (8). The fixed text has no live check |
| L8b | pass | `/compact` after the first review: the same session id, count, areas and findings. The loop went on with review 2 and its report was right |
| L9 | pass | One Approve, then 12.5 minutes to "safe to merge". Both pushes named the commit, and the guard asked nothing. Codex and CodeRabbit both found the planted defect as HIGH, all findings were fixed in one commit with 6 new tests, the PR text was corrected, and the second full review was with Codex alone. `look` from another session gave the same `safe <commit>`, and `next` there gave `end taken over`. On the merge word the loop asked `next` again and merged exactly that commit. The session that built this feature gave the two answers. This run was before D93, when `look` still took the number of the PR. Not part of this check: a worker that pushes in the new form, and the line `now` of `st-worker.sh result` for a real worker |

## Q3. Not checked by any test here

- The 7 days and the 30 minutes in real time. The tests change the times in the record.
- GitHub Enterprise Server.
- macOS.
