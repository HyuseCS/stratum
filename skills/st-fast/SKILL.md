---
name: st-fast
description: "Run a change through Stratum's Fast lane: short change plan, one gate, test-first build, st-review, commit, drift fix and shortcut list."
---

# /stratum:st-fast <change>

Plugin root is two levels up from this skill's base directory. The change must sit inside an
existing feature in `specs/`; if it needs a new user story or touches privacy and access, move up
to `/stratum:st-full`.

1. Note `git rev-parse HEAD` as the base. Then start the `stratum:st-fast` subagent with: plugin
   root, project root, the feature dir, and the change.
   It writes `specs/<feature>/changes/NNN-<name>.md` and stops.
2. Run `bash <plugin root>/scripts/st-advisor.sh change <feature dir> <change file>` and handle its
   answer as in `<plugin root>/skills/st-build/advisor.md`.
   **Gate:** show the user the change plan in short form, with the advisor's verdict. Continue only on their OK. Offer two answers: "yes", or "yes, commit auto" (no second answer when the hook says `Stratum: commit mode is auto.`). Under auto gates (`/stratum:st` section 4) the advisor's verdict is the review, and the gate passes unless a stop applies.
3. For each test in the change plan: the `stratum:st-test` agent writes it and shows it fails; the `stratum:st-build` agent makes it
   pass. A test still red after 2 tries goes to a new `stratum:st-build` agent for a debug try, with both failure outputs and the advisor's answer
   first if one is set (`/advisor`): root cause or rabbit hole?
4. Verify with `bash <plugin root>/scripts/st-verify.sh '<test command>' <files touched>` (see `/stratum:st`). If an
   advisor is set, consult it on the diff: hidden regressions? Give it the diff of step 5. Handle its notes like findings.
   Run `st-verify.sh` for a `[lock]` test as a Bash call with timeout 600000 ms from the first try. A `FAIL test exited 75` with a `lock: waited ... ran nothing` line is a lock timeout: run the same command again, at most 2 more times, and do not send it to `stratum:st-build`. A lock timeout is not a try. After the third timeout, stop and report the line.
   At the end of the change, send the small-decision list to `/advisor` if one is set. A decision it sends to the user is undone if the user says no.
5. Start the `stratum:st-review` agent with the change plan path and the change's uncommitted diff,
   since step 6 commits after the review (`git diff HEAD -- ':(top,exclude,glob)**/specs/*/advisor.md'`
   plus new files, but no `specs/*/advisor.md` and no file in `.stratum/advisor/`).
   Each review is a new agent, never a resumed one, and its request holds no earlier findings or verdicts. Check each finding
   against the source (see `/stratum:st`). Send the real, small ones to `stratum:st-build`; big
   ones go to the user.
6. Commit the exact paths yourself, as `<plugin root>/skills/st/commit.md` says.
7. Start the `stratum:st-close` agent with the base from step 1, for the drift fix and the shortcut
   list (no gap report, no lessons unless something went wrong). Do this only after the step 6
   commit landed: the shortcut list sees only committed work. If the commit did not land, stop
   and tell the user.
   The drift fix never lists or changes a file in `specs/programs/`.
8. Handle the shortcut rows as in `<plugin root>/skills/st-close/SKILL.md` ("Shortcuts" step),
   and a proposed lesson as in its "Lessons" step. List the small decisions and findings (fixed and dropped).
9. Check each drift change against the code it names (as in `<plugin root>/skills/st-close/SKILL.md`
   step 3). Then commit the docs `st-close` changed as in step 6, with exact paths:
   the doc files in its drift list, and the files a kept lesson went to, and `.gitignore` if the
   Lessons step added the line (never `.stratum/lessons.md`). If it changed no docs,
   kept no lesson and added no `.gitignore` line, skip this step. If the commit did not land, stop
   and tell the user.
10. After the last commit lands (step 9, or step 6 when step 9 is skipped), say `Phase: done` on its own line: the Stratum hook sets `phase` to `done`.
    Push only on the user's "push".

If any agent reports the change needs a higher lane, stop and move up.
