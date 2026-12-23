# Contract: `skills/st-quick/goal.md` and the Quick skill line

## `skills/st-quick/SKILL.md`

One new line, between line 8 (`Plugin root is two levels up from this skill's base directory.`) and step 1, with one blank line before and after it:

```text
`goal <edit>` or `goal-run`: follow `goal.md` in this folder.
```

Nothing else in the file changes. Steps 1 to 6 stay word for word.

## `skills/st-quick/goal.md`

The file holds exactly this text (the fence is not part of it):

````markdown
# Quick goal mode

Two forms of `/stratum:st-quick`: `goal <edit>` prints a goal line for the user, and `goal-run` runs that goal. Plugin root is two levels up from this file's folder. `<checker>` below means `bash <plugin root>/scripts/st-goal-check.sh`. Quote each script or output file path you build yourself as one shell word.

## goal <edit>

1. Find the one file the edit needs and a real check for it, read-only: a test that covers the file (by name or by import), else the project's lint or type check on that file. Make no edit.
2. No real check: say "Goal mode needs a check; run plain Quick." and stop. Print no goal line.
3. From the project root run `<checker> goal <path> <check> <edit>`, each argument quoted for the shell. Exit 2: show its line and stop. Exit 0: show its line in one code block, and tell the user: type `/goal ` by hand, paste the whole block after it and press Enter; the goal runs only when Claude Code prints `Goal set` and the status bar shows `/goal active`; if either is missing, stop and do not edit. Then stop.

## goal-run

The goal text holds the values. Root, run, base, branch, check and path are the arguments of the `pass` command in clause (a) of its condition, in that order. Copy them as the shell words printed there and never quote them again. Run every command from the current checkout without switching checkouts, and put no `cd` in front of command (a) or command (b).

1. Run `<checker> ready edit <root> <base> <branch> <path>`. Not exit 0: ask through needs-user and stop. Make no edit and no commit.
2. Start the `stratum:st-quick` agent with: plugin root, the root as project root, and the edit in the one path.
3. It reports "Move up a lane", or it did not make the edit: ask through needs-user and stop.
4. Check its work as `/stratum:st` says, from the top folder of the current checkout: run `bash <plugin root>/scripts/st-verify.sh <check> <path>` with the check and path words of the goal text as they are, then `bash <plugin root>/scripts/st-shell-writes.sh <the agent's output file>`. A `FAIL` or a shell write sends the work back to the same agent, as `/stratum:st` says. If either script cannot finish, ask through needs-user and stop.
5. Only after st-verify.sh printed its `ok` line and st-shell-writes.sh finished with no shell write, run `<checker> ready commit <root> <base> <branch> <path>`. Not exit 0: ask through needs-user and stop. Make no further edit and no commit. Leave the edit in place.
6. Commit the one file yourself with one Bash command: the step 5 command again, then `&&`, then the step 2 command of `<plugin root>/skills/st/commit.md`, on every attempt, a retry included. The normal commit prompt stays (`commit: ask`): it is not a needs-user question, so wait for the user's answer. A failed check makes no commit. A "no" at the prompt, a failed check, or a failed commit: ask through needs-user and stop.
7. Run the exact `pass` command of the goal text, word for word. Only when its last line is `QUICK PASS <run> <sha>`, say `Phase: done` on its own line (step 5 of `SKILL.md`) and tell the user what changed in one line. Any other last line: ask through needs-user and stop.

Needs-user: run command (b) of the goal text word for word, appending the exact one-line question for the user as one shell-quoted argument. Show the user its last line. After it, make no edit, no second commit and no amend, and end the run. Every other question for the user in goal mode goes this way too. Only the commit prompt of step 6 does not.

After 20 turns with no `QUICK PASS` line, ask through needs-user: "No receipt after 20 turns. Stop or go on?"

Known limit: asking for a goal line sets the phase and lane to `quick`, also when it is refused or not pasted. Do not ask for one while a Define phase waits for its `spec.md`. The window between the step 6 check and git's own branch update is not closed. Under a plugin-wide `commit: auto` the commit goes with no prompt; for the prompt, put `{"commit": "ask"}` in `.stratum/git-guard.json` of the checkout.
````

## Pins in `tests/test_phase_hook.py`

Each phrase below is on exactly one line of `skills/st-quick/goal.md`, and the phrases appear in this order in the file:

1. `` `<checker> ready edit ``
2. ``Start the `stratum:st-quick` agent``
3. `scripts/st-verify.sh <check> <path>`
4. `scripts/st-shell-writes.sh`
5. `` `<checker> ready commit ``
6. `Commit the one file yourself`
7. ``Run the exact `pass` command``
8. `` `Phase: done` ``

Also, each on exactly one line:

- `Goal mode needs a check; run plain Quick.` (FR-014)
- `` `commit: ask` `` and `not a needs-user question` (FR-013)
- `no second commit and no amend` (FR-012)
- `command (b) of the goal text word for word` (FR-008, FR-012)
- `edit in place` (FR-011)
- `the step 5 command` and `git's own branch update` (story review S2)
- `` `.stratum/git-guard.json` `` (story review S1)
- ``type `/goal ` by hand``, `` `Goal set` `` and `` `/goal active` `` (decisions.md B8)

Each pin is a short phrase, never a whole sentence (`agents/st-test.md:51`).

The line that holds `` `Phase: done` `` also holds `QUICK PASS` (FR-016). No other line of `goal.md` holds `Phase: done`.
