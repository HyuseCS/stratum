# Commit

A lane skill sends you here with a list of files. Run these steps yourself: start no agent for them.
`<plugin root>` is the path of this file without `/skills/st/commit.md`.

1. **Look.** Run `git status --untracked-files=all` and compare it with the list. A changed file outside the list stays out: name it to the user. A listed file with no change: stop and tell the user.
   Run `git diff HEAD --check` too. It shows a conflict marker in a listed file: stop and tell the user.
   A file outside the list can already be staged (under "Changes to be committed"). Then end the command of step 2 with ` -- <path> <path>`, the same listed paths: that file stays staged and out of the commit. Never unstage it.
   A merge, a cherry-pick or a rebase is in progress: stop and tell the user. A commit would finish it with everything that is staged.
   Except a merge of `<plugin root>/skills/st-pr/loop.md` (the base, or the branch on GitHub) that you started, or that the user gave to the loop: the files that git merged and staged by itself belong to it. Stage only the conflict files, and commit with no ` -- ` end. `git log` lists no file for a merge commit, so in step 3 `git status --short` must show nothing of the merge.
   Before the commit of each such merge, compare `git diff --cached --name-only` with `git diff --name-only HEAD...MERGE_HEAD`. A staged file that is not in the second list, and is not the new name of a file in it, is not of the merge: name it, and commit nothing before the answer of the user.
2. **Commit.** Run one Bash call from the project root, with exact paths and nothing before or after it:
   `git add <path> <path> && git commit -m '<subject>' -m '<body>'`
   The message follows `<plugin root>/agents/st-git.md` step 6. The worker approval accepts only this form, with or without the ` -- <path> <path>` end. Where that approval runs, a staged file outside the worker's `Owns:` list sends the commit to the user.
   Git reads `[`, `*` and `?` in a path as a pattern, so another changed file can match. It reads `:` or `-` at the start of a path as a rule or an option. Write such a path as `':(literal)<path>'`, in both places.
   `git add` fails on a path whose deletion is already staged (`git rm`, or the old name of a `git mv`): leave that path out of `git add`, and keep it in the ` -- ` paths.
   A file that `git rm --cached` took out and that is still on disk: `git add` and the ` -- ` end both put it back. Leave it out of `git add`. If the commit also needs the ` -- ` end, stop and tell the user.
3. **Check.** Run `git log -1 --name-status`. It must show exactly the listed files. If not, tell the user which files differ, and change nothing.
   After a commit with the ` -- ` end, run `git status --short` too. A path of that commit that still shows as staged was changed by a commit hook: name it to the user, and change nothing.

- Never stage a folder, a glob, an `.env` file, a secret, a key, `graphify-out/` or `.stratum/handoff.md`.
- A commit hook fails or the git guard denies: show the user its exact text and stop. Do not work around it.
  Only on `Commit form denied:` or `Commit message denied:`, write the message again to the standard and run step 2 once more. A second deny: stop.
