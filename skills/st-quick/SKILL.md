---
name: st-quick
description: Run a one-file, low-risk edit (text, typo, one-file visual fix) through Stratum's Quick lane with no gate.
---

# /stratum:st-quick <edit>

Plugin root is two levels up from this skill's base directory.

`goal <edit>` or `goal-run`: follow `goal.md` in this folder.

1. Start the `stratum:st-quick` subagent with: plugin root, project root, and the edit.
2. If it reports "move up a lane", tell the user in one line. A fix whose only reason is a second file goes to the `stratum:st-build` agent in brief mode; then verify its files with st-verify.sh, as `/stratum:st` says, and commit the exact files it touched as in step 4, then go to step 5. If that agent reports "Needs the Fast lane", or the reason is anything else, run `/stratum:st-fast`.
3. Otherwise verify with `bash <plugin root>/scripts/st-verify.sh '<the tests it ran, or true if none>' <the file>` (see `/stratum:st`).
4. Commit the one file yourself, as `<plugin root>/skills/st/commit.md` says.
5. After st-verify.sh passes and the commit lands, say `Phase: done` on its own line: the Stratum hook sets `phase` to `done`. If the check or the commit fails, do not say it.
6. Tell the user what changed in one line. Push only on their "push".
