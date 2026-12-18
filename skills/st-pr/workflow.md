# Workflow path

`/stratum:st-pr` sends you here only when its step 1 chose the workflow path. This file replaces
steps 2 to 4 of `SKILL.md`. Steps 5 and 6 run as written there.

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
