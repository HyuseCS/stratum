# Decisions: 031-atlas-count-check (#140 C1, Q-N1)

The worker brief says: answer each grill question with the recommended answer. Each line below is that answer, taken by worker-140 on 2026-12-11.

- D158 (Q1): Scope is C1 (a test for the typed atlas counts) and Q-N1 (close the question). C2, C3, C4a to C4d, C5, the "17 agents" text in `skills/st-init/SKILL.md:28` and a PR that closes #140 are out. Rejected: also fix the other #140 parts.
- D159 (Q2): The check goes in `c_atlas` of `tests/test_harness_model.sh`, the check that already lists the harness files and reads `data.mjs` and `atlas.html`. Rejected: a new check name or a new test file (R6 allows a new test file, but one more runner for one atlas is more code).
- D160 (Q3): A real count comes from the repo, never from the atlas: each harness folder through the same `listing()` the coverage checks use, the structures as the length of `NODES`, the open questions as the `cond` items with no `r` and no `to`, the resolved questions as the rest. Rejected: counts typed in the test, which go stale the same way.
- D161 (Q4): The check reads the raw text of `data.mjs`, `SYSTEM.md` and `atlas.html` and finds each typed count by the words next to it (for example "N skill folders"). Each phrase must be found at least once in each file that has it today, and each number found must equal the real count. A count that is removed or reworded fails too, so the check cannot go silent. Rejected: compare whole lines, which fails on a wording change that keeps the count right.
- D162 (Q5): Q-N1 closes as resolved in the system-atlas form `{ q, r }`: the question text stays, `r` says the copy is gone and cites `hooks/ponytail/ponytail-activate.js:104` and `:123`, with the date. `SYSTEM.md` and `atlas.html` get the lines the builder would write for a resolved question, and the question status becomes 9 open, 1 resolved. Rejected: delete the question, which loses the record.
- D163 (Q6): The word count "eight files" in the N structure text is not in the check. The brief lists the typed counts, and a word-to-number map is more code for one word. Rejected: also check number words.
- D164 (Q7): No program, no privacy or access change, no version bump (R2). Done means: the full test command exits 0, and a count changed by hand in a copy turns the atlas check red.

## Gate answers and findings (worker-140, 2026-12-11)

- Spec gate: agreed. FR-005 was reworded after the Define commit to name the builder form of a resolved question (the index line drops the question text).
- Plan gate: no open decisions. Codex plan review: REVISE, two LOW. Taken: drop the base compare task. Dropped: a lighter check at the count-check task (the full mutation run is that task's proof and takes under a minute).
- Inspect: four LOW. Taken: the caught rule names the count key, four rows are anchored to the weOwn sentence, T003 and T004 are one commit. Dropped: a numstat pin of the atlas diff (breaks on any harmless line fix). The plan point was waived; not exact, because the Codex fix removed a task, and not re-run, since Codex asked for it.
- Build gate: OK, as the brief says.
- US1 review: two LOW, dropped. A missing SYSTEM.md gives a traceback, not a clean FAIL line, but the test still exits 1. The checklist ticks in the T001 commit are true and in the feature folder.
- US2 review: one LOW, taken. The chapter story said the Open questions tab "lists the 10 gaps"; the number is dropped in `data.mjs` and `atlas.html`, so the text cannot drift. Noted, not changed: Q-N2 cites `ponytail-activate.js:125`, and the copy is now at `:123`.
