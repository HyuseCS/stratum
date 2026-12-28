# Decisions: 042-small-git-guard

- D29 (2026-12-27): O3. The shell parser of the git guard goes away. Claude Code's own permission rules stop the risky git commands, and a small hook keeps the commit rules. PR #194 is closed without a merge, its branch `stratum-187` stays, and issue #187 stays open until this feature replaces it. Your words: "ok let's do 03 then". Rejected: O1 (finish #187 with a read-only rule), O4 (remove everything, which loses the commit rules).
- D30 (Q14): O5. `/stratum:st-init` and `/stratum:st-update` write the ask and deny rules into the project's `.claude/settings.json`, after the user's OK. The plugin keeps no parser for these commands. A session start line warns while the rules are missing. Rejected: O6 (the hook checks a few simple commands itself).
- D31 (Q15): O7, the short list. Deny: `git add -A`, `git add .`, `--no-verify`, delete of a remote branch. Ask: force push. No rule for `reset --hard`, `clean`, discard, branch delete, worktree remove, rebase, `git config` and `git remote`: auto mode judges these. Rejected: O8 (the long list, which also asks for reset, clean, discard, branch delete and rebase).
- D32 (Q16): O9. A push to `main` or `master` asks, and so does a push that names no branch. A push that names a feature branch runs with no question, in a worker too, which also solves #192. Rejected: O10 (each push asks).
- D33 (Q16): When an agent may push. Your words: "a push should only happen when the PR is going to get opened or after a PR is opened and stuff is being fixed after reviewed, and when the user wants it pushed". So there are three cases: to open the PR, for fixes after a review of an open PR, and when the user asks for it. The gate of `/stratum:st-pr` stays: its Approve is the user's word for the first two. The instructions hold this rule, because a permission rule cannot see if a PR exists.
- D34 (Q17): O13, the user's own version. `/stratum:st-update` asks in each project whose `.stratum/git-guard.json` has stricter values ("ask" or "deny" for reset, clean, discard, branch or worktree delete): keep them as built-in rules, or take the short list. Nothing changes before the answer. Your words: "st-update will change that or at least prompt the repos to decide on whether to keep or no". Rejected: O11 (keep them with no question), O12 (short list everywhere with no question).
- D35 (Q18): O14. The commit setting of the project where the session runs counts for each commit of that session, wherever the commit lands. The hook reads no `cd` and no `git -C`. Accepted cost: a session in a project with `commit: auto` can commit in a project with `commit: ask` with no question. Rejected: O15 (the setting of the project where the commit lands).

## Small decisions of the session

Shown to the user on 2026-12-28. The user confirmed S1 to S5 in the goal of the same day: "D29 to D35 and S1 to S5 in specs/042-small-git-guard/decisions.md are right."

- S1: The hook keeps four checks: the commit setting, the commit message (no AI lines, and the subject form where it is turned on), no commit by a Stratum subagent except `st-git`, and a worker commits only on its own branch.
- S2: A commit with a heredoc, a backtick or `$(...)` in the call is still refused, because the hook cannot check its message. The agent writes it again, and the user gets no question.
- S3: `git commit --amend` asks no more. Auto mode blocks it for a pushed commit and for a commit from another session.
- S4: In a team project, `/stratum:st-update` asks if the rules go to the whole team through git (`.claude/settings.json`) or only to this machine (`.claude/settings.local.json`).
- S5: The settings `worktree_remove`, `worktree_prune`, `branch_delete`, `reset_hard`, `clean`, `discard`, `force_push` and `push` go away. Only `commit` stays.

## Decided by the session, not by the user

The goal of 2026-12-28 lets the session take its own recommendation for each other choice. The user can undo each one.

- S6 (2026-12-28): The default branch of `origin` counts as `main` when it has another name, such as `develop`. The old guard protected it too, and D32 names only `main` and `master`. Rejected: only the two names.
- S7 (2026-12-28): `--no-verify` in D31 also means `git commit -n` and `git -c core.hooksPath=...`, because both skip the git hooks. "Delete of a remote branch" also means `--mirror`, `--prune` and `origin :branch`. The old guard refused all of these.
- S8 (2026-12-28): `git push origin HEAD`, `--all`, `--tags` and `git push -q` count as a push that names no branch, so they ask.
- S9 (2026-12-28): A branch whose name ends in `main` or `master`, such as `fix-main`, asks too. One short pattern then covers `main`, `HEAD:main` and `refs/heads/main`, and the list stays half as long. Rejected: three exact patterns for each name.
- S10 (2026-12-28): `force_push: deny` in a guard file counts as a stricter value and gets the question of D34, because the short list only asks.
- S11 (2026-12-28): The session start line also shows in a git repo with no `.stratum/` folder, because the old guard worked there too. It does not show when the user has the rules in the user settings file.
- S12 (2026-12-28): The worker start option `--push` goes away with the setting `push`: D32 gives each worker what the option gave.
