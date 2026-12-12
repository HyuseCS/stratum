# Quick goal mode

Two forms of `/stratum:st-quick`: `goal <edit>` prints a `/goal` line for the user, and `goal-run` runs that goal. Plugin root is two levels up from this file's folder. `<checker>` below means `bash <plugin root>/scripts/st-goal-check.sh`.

## goal <edit>

1. Find the one file the edit needs and a real check for it, read-only: a test that covers the file (by name or by import), else the project's lint or type check on that file. Make no edit.
2. No real check: say "Goal mode needs a check; run plain Quick." and stop. Print no `/goal` line.
3. From the project root run `<checker> goal <path> <check> <edit>`, each argument quoted for the shell. Exit 2: show its line and stop. Exit 0: show its line in a code block, tell the user to paste it to start the run, and stop.

## goal-run

The goal text holds the values. Root, run, base, branch, check and path are the arguments of the `pass` command in clause (a) of its condition, in that order. Use them as they are.

1. Run `<checker> ready edit <root> <base> <branch> <path>`. Not exit 0: ask through needs-user and stop. Make no edit and no commit.
2. Start the `stratum:st-quick` agent with: plugin root, the root as project root, and the edit in the one path.
3. It reports "Move up a lane", or it did not make the edit: ask through needs-user and stop.
4. Check its work as `/stratum:st` says: run `bash <plugin root>/scripts/st-verify.sh <check> <path>` with the pinned check and path, each quoted for the shell as one word, then `bash <plugin root>/scripts/st-shell-writes.sh <the agent's output file>`. A `FAIL` or a shell write sends the work back to the same agent, as `/stratum:st` says.
5. Run `<checker> ready commit <root> <base> <branch> <path>`. Not exit 0: ask through needs-user and stop. Make no further edit and no commit. Leave the edit in place.
6. The `stratum:st-git` agent commits the one file. The normal commit prompt stays (`commit: ask`): it is not a needs-user question, so wait for the user's answer. A "no" at the prompt, or a failed commit: ask through needs-user and stop.
7. Run the exact `pass` command of the goal text, word for word. Only when its last line is `QUICK PASS <run> <sha>`, say `Phase: done` on its own line (step 5 of `SKILL.md`) and tell the user what changed in one line. Any other last line: ask through needs-user and stop.

Needs-user: run `<checker> needs-user <root> <run> '<question>'` with the exact question for the user, in one line. Show the user its last line. After it, make no edit, no second commit and no amend, and end the run. Every other question for the user in goal mode goes this way too. Only the commit prompt of step 6 does not.

After 20 turns with no `QUICK PASS` line, ask through needs-user: "No receipt after 20 turns. Stop or go on?"

Known limit: asking for a goal line sets the phase and lane to `quick`, also when it is refused or not pasted. Do not ask for one while a Define phase waits for its `spec.md`.
