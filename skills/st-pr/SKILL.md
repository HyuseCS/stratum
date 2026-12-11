---
name: st-pr
description: Open a pull request for the current branch. Facts from git and the feature's spec, one gate, then a draft PR that becomes ready when CI passes.
---

# /stratum:st-pr [base]

Plugin root (`<plugin root>`) is two levels up from this skill's base directory.
Nothing is posted to GitHub before the gate in step 5. `gh pr create` cannot be undone.

## 1. Scope

First compare `gh repo view "$(git remote get-url origin)" --json nameWithOwner -q .nameWithOwner` with `gh repo view --json nameWithOwner -q .nameWithOwner`.
When they differ, stop and tell the user both names and the command that sets the default: `gh repo set-default <origin repo>`.

1. Base: `[base]`, or the repo default (`gh repo view --json defaultBranchRef -q .defaultBranchRef.name`).
2. `git fetch origin <base> && git rev-parse --verify origin/<base>`. If it fails, ask the user
   which base they meant, offering the closest names from `git branch -r`.
3. Stop and tell the user when the current branch is the base, or
   `git log origin/<base>..HEAD` is empty.
4. List the PRs of the branch in two calls, each with `--json number,state,url,baseRefName,headRefOid,headRepositoryOwner,isCrossRepository`.
   First `gh pr list --head <branch> --state open` for the open PRs.
   Then `gh pr list --head <branch> --state all --limit 200` for the closed and merged PRs only. It lists the newest first.
   The rules below hold for both lists, and each PR is named one time.
   Only a PR whose `baseRefName` is the base and whose `isCrossRepository` is false counts.
   Name each other PR in one line with its number, base and state, and leave it alone.
   For a PR from another repository, also name its `headRepositoryOwner`.
   Of the PRs that count:
   - an open PR: ask the user: update it in place (recommended) or close it and open a new one;
   - no open PR, and the newest one is closed: ask the user: reopen it and rewrite its body (keeps review threads) or open a new one;
   - no open PR, and the newest one is merged: when HEAD is its `headRefOid`, stop and tell the user the branch has no commit after the merge; else open a new PR and ask nothing about the merged one.
   No PR counts: open a new PR.
5. Path. Count commits with `git rev-list --count origin/<base>..HEAD` and files with
   `git diff --name-only origin/<base>...HEAD | wc -l`. Ultracode is on when the latest system-reminder about Ultracode says so.
   Take the workflow path only when Ultracode is on and the branch has more than 30 commits or more than 40 changed files.
   Else take the current path: steps 2 to 4.
   Say the path in one line, with both counts and the Ultracode state, for example
   `Path: workflow. Ultracode on, 45 commits (more than 30), 12 files (not more than 40).` or
   `Path: current. Ultracode off, 100 commits, 3 files.`
6. CI. Judge only the workflow files that HEAD holds in `.github/workflows/` (list them with `git ls-tree -r --name-only --full-tree HEAD .github/workflows/` and read each with `git show HEAD:<path>`): step 6 pushes HEAD, so a workflow file that is not committed does not count. `CI: yes` when these files, taken together, run the project's tests on `pull_request` for the event this run causes: `opened` for a new PR, `synchronize` for an update, `reopened` for a reopen. A workflow with no `types:` filter covers all three. An update whose HEAD is already the PR's head commit (`gh pr view <n> --json headRefOid`) pushes no commit and causes no event: then it is `CI: yes` only when `gh pr checks <n>` already reports a check. `pull_request_target` does not count, because it runs the base branch's code. Else `CI: no`. Say `CI: yes` or `CI: no` in one line.

## Workflow path

Only when step 1 chose it. It replaces steps 2 to 4. Steps 5 and 6 run as written.

1. Delete `<scratchpad>/pr-body.md` if it exists. Note the output of `git rev-parse HEAD`,
   `git status --porcelain --untracked-files=all`, `git diff HEAD | sha256sum`, and
   `sha256sum` of each `??` path in that status.
2. Call `Workflow({name: "stratum:pr", args})`. Pass `args` as a JSON object, not a string:
   `projectRoot`, `pluginRoot` and `scratchpad` (absolute paths), `base`, `branch`, `featureDir`
   (the project root joined with the `feature_directory` from `.stratum/state.json`, or `""`), and `commits` (the lines
   of `git log origin/<base>..HEAD --format='%h %s'`, as an array of strings), and `ci`: `true` when step 1 said `CI: yes`.
3. The workflow runs in the background: wait for its task notification. If the tool result already holds the result object, use it. Never start a second run while one runs.
4. Run the commands from 1 again, except the delete. If an output differs, show the difference and stop before the gate.
5. `blocked` is true: show the warnings and stop before the gate. Nothing is pushed.
6. If the call cannot start, the run fails, or it returns no `bodyPath`, or the file at `bodyPath` is missing: say so in one line, then run steps 2 to 4 on the current path. With `CI: no`, when the result's `tests` lists at least one command, the workflow already ran the suite: step 2 runs no tests, uses `tests` as its Tests fact, and each returned warning that starts with `tests:` goes to the gate. Else step 2 runs as written.
7. Else read the body at `bodyPath` and go to `## 5. Gate` with the returned `title` and `warnings`.
   With `CI: no`, when the `git status` output from 1 is not empty, add the warning `tests ran on uncommitted changes`.
   Revise at the gate edits the body in this session and never runs the workflow again.

## 2. Facts

Derive every fact with a command or a file. Never from memory.

- Commits: `git log origin/<base>..HEAD --format='%h %s'`.
- Files: `git diff origin/<base>...HEAD --name-status`. Trust the `A`/`M`/`D` letter; a deleted
  file is a deletion, not a big change.
- Feature: if `<project>/.stratum/state.json` has a `feature_directory`, read its `spec.md`
  (FRs), `tasks.md` (ticked tasks) and `quickstart.md` (test steps). An FR counts as delivered
  only when its tasks are ticked and their files are in the diff.
- Commit subjects that do not describe their diff: note them for the body.
- Tests: CI is the check. With `CI: yes`, run no tests. With `CI: no`, run the project's full test suite once from the project root, and note each command, its exit code and its pass and fail counts. Write a secret or personal value in a noted command as `<redacted>`. A failed test is a warning at the gate. Step 6 pushes HEAD, not the working folder: with `CI: no`, when `git status --porcelain` is not empty, the warning `tests ran on uncommitted changes` goes to the gate.

## 3. Draft

Template, first found: `.github/PULL_REQUEST_TEMPLATE.md` (any case, or under `.github/` or
`docs/`), `<project>/.stratum/templates/pr.md`, `<plugin root>/templates/pr.md`.

Fill every section into `<scratchpad>/pr-body.md`. Title under 70 characters, from the feature or
the change, never from a commit subject flagged in step 2. No AI attribution in title or body.

## 4. Verify the draft

Read the file back. Check each named path exists at HEAD with the letter the body implies, each
FR claim against step 2, and each command against the project's scripts. Cut a claim you cannot
confirm, or mark it unverified under Notes.

## 5. Gate

Show: the body in full, the title, the base, what happens to an existing PR, and the warnings
(flagged subjects, unverified claims).
When step 1.4 named an open PR of this repository to another base, say in one line that the push also updates that PR.
Then ask one question: **Approve**, **Revise**, or
**Abort**. Revise goes back to the step the objection points to. On no answer, leave the file,
say where it is, and stop.

## 6. Create

1. Push: run `git push -u origin <branch>` as a Bash command of its own,
   with nothing before or after it. Do the fetch and the compare in the next command.
   Fetch with `git fetch origin <branch>`, then compare with
   `git rev-parse HEAD origin/<branch>`. If the two hashes differ, stop and report. Never force.
2. Create, by the step 1 answer:
   - new, also after a merged PR: `gh pr create --draft --base <base> --title "<title>" --body-file <scratchpad>/pr-body.md`
   - update: `gh pr edit <n> --title "<title>" --body-file <scratchpad>/pr-body.md`
   - reopen: `gh pr reopen <n>`, then the update command.
   - close and new: `gh pr close <n>`, then the new command.
   Update and reopen keep the PR's current draft state; report the checks without changing it.
3. Update and reopen: report the checks only. Wait for checks in one background Bash call:
   With `CI: no`, first look for a check, because GitHub can still report checks from an app. Look up to 7 times, 20 s apart: 6 polls and one last look (about 2 minutes, D2). Exit 0 is a check. A non-zero exit whose whole output is one line that starts `no checks reported on the ` is no check yet. Anything else is a lookup error.
   ```bash
   c=none
   for i in $(seq 7); do
     [ "$i" = 1 ] || sleep 20
     out=$(gh pr checks <n> --json name,bucket,link 2>&1); rc=$?
     [ "$rc" = 0 ] && { c=check; break; }
     case "$out" in *$'\n'*) c=error; break ;; "no checks reported on the "*) ;; *) c=error; break ;; esac
   done
   echo "$c exit $rc"; echo "$out"
   ```
   - `check`: stop looking and run the loop below.
   - No check by then: `none`. New PR only: `gh pr ready <n>`. Then skip the rest of this step.
   - `error`: keep the draft, report the exit code and the output, and skip the rest of this step.
   ```bash
   for i in $(seq 45); do
     out=$(gh pr checks <n> --json name,bucket,link 2>/dev/null)
     case "$out" in ''|'[]'|*'"pending"'*) sleep 20 ;; *) break ;; esac
   done
   echo "$out"
   ```
   Every check `pass`: New PR only: `gh pr ready <n>`. Any `skipping`: keep the draft and say which check was skipped, so the user marks the PR ready. Any `fail`, `cancel` or `pending`, or no checks after the wait: keep the draft. Do not fix code here.

## 7. Report

PR URL, base, draft or ready, each failed check with its link, what the PR includes in two
lines, and the warnings from the gate.
End with: Ready for you to test. I merge only on your word.

## Always

- Never skip the commit guard. If a push is blocked, tell the user; do not work around it.
- Never merge the PR. The user tests it first.
