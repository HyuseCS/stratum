---
name: st-pr
description: Open a pull request for the current branch. Facts from git and the feature's spec, one gate, then a draft PR that is fixed until CI passes, reviewed and fixed until no glaring issue is left, and watched until you merge it.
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
   Stop too when the branch name starts with `+` or `-`: git reads it as a forced push or an option.
4. List the PRs of the branch in two calls, each with `--json number,state,url,baseRefName,headRefOid,headRepositoryOwner,isCrossRepository,autoMergeRequest,isDraft`.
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
5. Path. First note the output of `git rev-parse HEAD`. It is the HEAD at the gate, because the facts of steps 1 to 4 are about this commit.
   Count commits with `git rev-list --count origin/<base>..HEAD` and files with
   `git diff --name-only origin/<base>...HEAD | wc -l`. Ultracode is on when the latest system-reminder about Ultracode says so.
   Take the workflow path only when Ultracode is on and the branch has more than 30 commits or more than 40 changed files.
   Else take the current path: steps 2 to 4.
   Say the path in one line, with both counts and the Ultracode state, for example
   `Path: workflow. Ultracode on, 45 commits (more than 30), 12 files (not more than 40).` or
   `Path: current. Ultracode off, 100 commits, 3 files.`
6. CI. Judge only the workflow files that HEAD holds in `.github/workflows/` (list them with `git ls-tree -r --name-only --full-tree HEAD .github/workflows/` and read each with `git show HEAD:<path>`): step 6 pushes HEAD, so a workflow file that is not committed does not count. `CI: yes` when these files, taken together, run the project's tests on `pull_request` for the event this run causes: `opened` for a new PR, `synchronize` for an update, `reopened` for a reopen. A workflow with no `types:` filter covers all three. An update whose HEAD is already the PR's head commit (`gh pr view <n> --json headRefOid`) pushes no commit and causes no event: then it is `CI: yes` only when `gh pr checks <n>` already reports a check. `pull_request_target` does not count, because it runs the base branch's code. Else `CI: no`. Say `CI: yes` or `CI: no` in one line.

## Workflow path

Only when step 1 chose it. It replaces steps 2 to 4. Steps 5 and 6 run as written.

Read `<plugin root>/skills/st-pr/workflow.md` with the Read tool and follow it. When the read fails, say so in one line and take the current path.

## 2. Facts

Derive every fact with a command or a file. Never from memory.

- Commits: `git log origin/<base>..HEAD --format='%h %s'`.
- Files: `git diff origin/<base>...HEAD --name-status`. Trust the `A`/`M`/`D` letter; a deleted
  file is a deletion, not a big change.
- Feature: if `<project>/.stratum/state.json` has a `feature_directory`, read its `spec.md`
  (FRs), `tasks.md` (ticked tasks) and `quickstart.md` (test steps). An FR counts as delivered
  only when its tasks are ticked and their files are in the diff.
- Commit subjects that do not describe their diff: note them for the body.
- Tests: CI is the check. With `CI: yes`, run no tests. With `CI: no`, run the project's full test suite once from the project root, note HEAD beside it for the Start part of the loop, and note each command, its exit code and its pass and fail counts. Write a secret or personal value in a noted command as `<redacted>`. A failed test is a warning at the gate. Step 6 pushes HEAD, not the working folder: with `CI: no`, when `git status --porcelain` is not empty, the warning `tests ran on uncommitted changes` goes to the gate.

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

Settle the advisor setting first: run `bash <plugin root>/scripts/st-advisor-config.sh`. `mode not set`: ask the advisor question of `/stratum:st-init` step 11, and write the answer with the same script and `mode <answer>`. `refused`: show the line and stop.

Show: the body in full, the title, the base, what happens to an existing PR, and the warnings
(flagged subjects, unverified claims).
When step 1.4 named an open PR of this repository to another base, say in one line that the push also updates that PR.
An open PR that the push updates is no draft and has an `autoMergeRequest`: say in one line that GitHub can merge it by itself after the push of step 6, before the first review, and name `gh pr merge <n> --disable-auto`.
Show too:
- "Approve covers until the loop ends: the reviews by outside services (OpenAI, CodeRabbit), the fix commits, the fix pushes to this branch, the correction of the PR text where a fix made it false, one new run of a failed check, marking the PR ready when CI passes (also a PR that is a draft now), and a merge of its base into this branch when they conflict. The loop never merges the PR."
- The `reviews` and `ci fixes` lines of `bash <plugin root>/scripts/st-pr-loop.sh show <n>` (a new PR: no `<n>`), for example "3 of 5 reviews used".
- The commit mode and the push mode as `/stratum:st-status` step 3 reads them, with the prompts they still cause. Read the guard file with the Read tool, not with Bash.

Then ask one question: **Approve**, **Revise**, or
**Abort**. Revise goes back to the step the objection points to. On no answer, leave the file,
say where it is, and stop.

## 6. Create

1. Push: run `git rev-parse HEAD` first. When it is not the HEAD at the gate, push nothing and go back to step 1.5: the user did not see the new commit, and it can change the path and the `CI:` answer.
   Run the open-PR list of step 1.4 again too. The list, or the state, `isDraft`, `autoMergeRequest` or base of a PR in it, is not what the gate showed: push nothing and go back to step 1.4.
   Then run `git push origin <HEAD at the gate>:refs/heads/<branch>` as a Bash command of its own,
   with nothing before or after it. Do the fetch and the compare in the next command.
   Fetch with `git fetch origin <branch>`. Then `git rev-parse origin/<branch>` must print the
   HEAD at the gate. It is another commit: stop and report. Never force.
   Then run `git branch --set-upstream-to=origin/<branch> <branch>`, because a push by commit sets no upstream.
2. Create, by the step 1 answer:
   - new, also after a merged PR: `gh pr create --draft --head <branch> --base <base> --title "<title>" --body-file <scratchpad>/pr-body.md`
   - update: `gh pr edit <n> --title "<title>" --body-file <scratchpad>/pr-body.md`
   - reopen: `gh pr reopen <n>`, then `gh pr ready <n> --undo`, then the update command.
   - close and new: `gh pr close <n>`, then the new command.
   An update of a ready PR leaves it ready.

## 7. Loop

Read `<plugin root>/skills/st-pr/loop.md` with the Read tool and follow it, for each new, updated and reopened PR, whatever its size, lane or files. The read fails: stop and tell the user.
After a compaction, read it again before the next step.
End each report that says "safe to merge" with: Ready for you to test. I merge only on your word.

## Always

- Never skip the commit guard. If a push is blocked, tell the user; do not work around it.
- Never merge the PR. This holds in the loop too: a merge needs the user's word, and the user tests the PR first.
- The user says to merge: right before the merge, run `bash <plugin root>/scripts/st-pr-loop.sh next <n>`. An answer that starts with `wait`: run it again after 10 seconds, at most 3 times. The user's word is about the commit of your last report before it. `safe <sha>` with this commit: run `gh pr merge <n> --merge --match-head-commit <sha>`. `safe` with another one: name the commits since then, and ask again. Each other answer: the PR is not safe to merge: first show what is open and the head commit (the full `headRefOid` of `gh pr view <n> --json headRefOid`), and ask again. On a second yes, run the same command with the commit that you showed.
