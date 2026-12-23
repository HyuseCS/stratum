---
name: st-close
description: Full-lane Close phase. Start st-close for drift fixes, an optional gap report, lessons, and the shortcut list; update the docs graph; push only on the user's "push".
---

# /stratum:st-close

You are the orchestrator. You route and verify.
Plugin root (`<plugin root>`) is two levels up from this skill's base directory.

## 0. Start

1. Read `<project>/.stratum/state.json`. If there is no `feature_directory`, stop and tell the
   user to run `/stratum:st-define`.

## Steps

1. **Gap report or not.** If tasks.md has unticked tasks, make a gap report; otherwise skip
   it. Say which in one line; the user can override.
2. Start the `st-close` subagent (`stratum:st-close`) with absolute paths: plugin root, project
   root, feature dir, whether to make the gap report, and the base for the shortcut list. On a
   branch, the base is `main`. On `main`, the base is
   `git rev-parse "$(git log --diff-filter=A --format=%H -- <feature dir>/spec.md | tail -1)^"`.
   Tell it: the gap report follows `<plugin root>/procedures/converge.md` (`<PLUGIN_ROOT>` is the
   plugin root), steps 1 to 6 only.
   Also tell it: write the program report.
3. **Verify.** Check each drift change against the code it names.
   For a feature with a program, check that the program report has the five parts in order, then show its path.
   If st-close reports `none` for a feature with a program, show its reason.
4. **Gaps.** For each gap, the user picks: send back, defer, or drop.
   - Send back is allowed once per feature. If tasks.md already has a `Convergence` phase, offer
     only defer or drop.
   - On send back: resume the same `st-close` with `SendMessage` to append the tasks (converge
     step 7), run `/stratum:st-build`, then run step 2 again without a gap report.
   - Defer and drop: `st-close` records them in spec.md.
5. **Lessons.** Make sure `<project>/.gitignore` has `.stratum/lessons.md`. Read the lessons from
   `<project>/.stratum/lessons.md`. `st-close` writes each there with its target file and the
   reason. For each, the user picks keep, another target, or drop. On keep,
   write the rule to the target file yourself.
   For a constitution target, bump its `**Version**` (MINOR for a new rule, per
   `<plugin root>/procedures/constitution.md` step 2) and set `**Last Amended**` to today. If the
   app constitution is missing, create it with that one rule, `**Version**` 1.0.0 and today's
   `**Last Amended**`. Then show the user the line `@.stratum/<app>-constitution.md` for the
   CLAUDE.md that loads in that app's worktrees. If `.stratum/constitution.md` is the target and
   is missing, tell the user and do not write the rule. For an ordinance target, create
   `apps/<app>/ORDINANCE.md` if it is missing, and make sure `apps/<app>/CLAUDE.md` has the line
   `@ORDINANCE.md` (create the file with that one line if it is missing). Show the user any other
   proposed constitution or harness change. Never apply one without their OK.
   Remove a dropped lesson from `.stratum/lessons.md` at once, and
   a kept lesson once its rule is in the target file. Every other lesson stays in it.
6. **Shortcuts.** `st-close` reports the rows from `scripts/st-shortcuts.sh`. Show each row.
   A row is routine when its marker text names its limit and, after a comma, when to upgrade
   (`ponytail: <the limit>, <when to upgrade>`). Show a routine row as one report line, with no question.
   For each other row, the user picks fix now or keep.
   - Fix now: the `st-build` agent (`stratum:st-build`) fixes it, then verify with
     `bash <plugin root>/scripts/st-verify.sh '<test command>' <files touched>`. Then commit
     the files the fix touched yourself, as `<plugin root>/skills/st/commit.md` says.
   - Keep: no record. The marker stays in the code, and `st-ponytail-debt` finds kept markers
     across the whole repo.
7. **Docs graph.** Run the `st-graphify` skill once to update the docs graph.
8. Commit the changed docs yourself, as `<plugin root>/skills/st/commit.md` says, and the files step 5 wrote (never
   `.stratum/lessons.md`).
   For a feature with a program, the commit also has the program report.
   After the commit lands, say `Phase: done` on its own line: the Stratum hook sets `phase` to `done`.

## Gate

Report in short form: drift fixes, gaps and their fate, lessons, shortcuts and their fate. Then
say: "Say push to push." Push only on the user's "push".

## Always

- Never skip the commit guard. If a commit is blocked, tell the user; do not work around it.
- Push only when the user says "push".
