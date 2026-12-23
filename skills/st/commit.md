# Commit

A lane skill sends you here with a list of files. Run these steps yourself: start no agent for them.
`<plugin root>` is the path of this file without `/skills/st/commit.md`.

1. **Look.** Run `git status --short --untracked-files=all` and compare it with the list. A changed file outside the list stays out: name it to the user.
   A file outside the list can already be staged (its first column is not a space and not `?`). Then end the command of step 2 with ` -- <path> <path>`, the same listed paths: that file stays staged and out of the commit. Never unstage it.
   During a merge or a cherry-pick, never use that end: git refuses it, and the other staged files are part of the merge.
2. **Commit.** Run one Bash call from the project root, with exact paths and nothing before or after it:
   `git add <path> <path> && git commit -m '<subject>' -m '<body>'`
   The message follows `<plugin root>/agents/st-git.md` step 6. The worker approval accepts only this form, with or without the ` -- <path> <path>` end. A staged file outside the worker's `Owns:` list still sends the commit to the user.
   `git add` fails on a path whose deletion is already staged (`git rm`, or the old name of a `git mv`): leave that path out of `git add`, and keep it in the ` -- ` paths.
   A file that `git rm --cached` took out and that is still on disk: `git add` and the ` -- ` end both put it back. Leave it out of `git add`. If the commit also needs the ` -- ` end, stop and tell the user.
3. **Check.** Run `git log -1 --name-status`. It must show exactly the listed files. If not, tell the user which files differ, and change nothing.
   After a commit with the ` -- ` end, run `git status --short` too. A path of that commit that still shows as staged was changed by a commit hook: run `git add <path>` for it.

- Never stage a folder, a glob, an `.env` file, a secret, a key, `graphify-out/` or `.stratum/handoff.md`.
- A commit hook fails or the git guard denies: show the user its exact text and stop. Do not work around it.
  Only on `Commit form denied:` or `Commit message denied:`, write the message again to the standard and run step 2 once more. A second deny: stop.
