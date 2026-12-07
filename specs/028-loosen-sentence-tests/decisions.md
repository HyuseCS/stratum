# Decisions: 028-loosen-sentence-tests (#141)

- D102 (Q18): O3. Fix all existing sentence checks in this feature (about 850 rows in 12 test files): each row is kept, shrunk to the token that matters, or cut. Also change `procedures/tasks.md:93`. Rejected: O4, change only the rule, fix S1 and H2, and shrink other checks when an edit breaks them.
- D103 (Q19): O5. A check on a prose rule stays, shrunk to the shortest key words unique in its file. Text that only explains why is cut. Tool names, hook tokens, step order and visible outcomes stay. Rejected: O6, cut every prose-rule check.
- D104 (Q20): O7. `procedures/tasks.md:93` stays as it is; this replaces the "also change `procedures/tasks.md:93`" part of D102. Shrunk checks make the named test runs cheap. Rejected: O8, delete the line and rely on CI.
- D105 (Q21): O9. Proof has two controls. (1) Each shrunk phrase matches exactly one line in its target file, checked by a script over every row. (2) A mutation run in a git worktree: the issue repro ("lands" to "succeeds") passes S1 and H2, and in each changed test file, deleting one guarded rule line turns it red. Rejected: O10, only all-green plus the repro.

From here the user said: "ok yes do that yourself" (technical questions are decided by the orchestrator and shown at the spec gate).

- D106 (Q22): O11. Add one rule to `agents/st-test.md`: a test of a skill or doc file checks tokens, tool names, step order and outcomes; a prose rule gets the shortest key words unique in that file, never a whole sentence. Rejected: O12, change only the existing tests.
- D107: Negative checks (text that must be absent) stay as they are. Rewording cannot break them.
- D108: Checks on hook output and other outcomes stay as they are. The issue keeps outcomes.
- D109: When two test files pin the same text (like S1 in `tests/test_state.sh` and H2 in `tests/test_inspect.sh`), one check stays and the copy is cut. This applies to prose pins only (29 groups in the census). Token pins pinned twice, like the 17 agent names in `tests/test_model_files.sh:43` and `tests/test_model_hook.py:268`, stay, because rewording cannot break them.
- D110: Version: one patch bump on main after the PR merges, because `agents/st-test.md` is plugin text. Rejected: no bump (D100 had no plugin change).
- D111 (plan D1): A. Both copies of the 14 negative pins that two test files share (census D1.5, D1.9, D1.10, D1.13, D1.14, D1.21 to D1.29) stay (FR-004, D107). D109 applies to the 13 positive prose groups only. Rejected: B, cut the `tests/test_lane_steps.sh` copy.
- D112 (Inspect F1): O1. Add one `README.md` line, `bash tests/test_pin_unique.sh`, in the `## Tests` block, after the last `bash tests/` line, so the block keeps its order. `tests/test_inspect.sh:129-132` needs every `tests/test_*` file named in `README.md`. It is the only README change. Rejected: O2, a checker name outside the `tests/test_*` glob.
