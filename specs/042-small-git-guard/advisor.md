## plan | 2026-12-27T17:02:22Z | sha256 3dd58ec368ff2ec7eacb0fdc49ca48c7210451fbc85c49615c0fce7fe5f55d13 | REVISE
summary: Keep the proposed architecture and single release. Two changes would simplify implementation and shorten the build.
- [MEDIUM] specs/042-small-git-guard/contracts/rules-script.md:15-21,31-32,58-63: Have the rules script supply the missing and total rule counts directly to the audit. Evidence: The script already computes both counts for `check`, including rules added for default branches and extra remotes. Its `show` command returns individual missing rules, while the audit needs both counts. Adding a summary row to `show` when rules are missing would let the audit and status command reuse that calculation.
- [LOW] specs/042-small-git-guard/tasks.md:52-60,96-109; specs/042-small-git-guard/research.md:53-55: Replace the global tests-first barrier with dependencies between each test task and its implementation. Evidence: Wave 1 waits for six independent tasks, and the worker test alone previously took more than ten minutes. Start T009 after T002, T010 after T003, and T007 after T001 and T006. Keep T008 dependent on T004 and T007. This preserves test-first development while allowing unrelated implementation work to start sooner.
session: 01a2b873-3f1a-77e2-97e6-2de3fdbd3d25

## plan | 2026-12-27T17:26:53Z | sha256 b8510c506bc3bcde1ac8503238c995def9f49bf60886ecf32a0899a0c2177671 | REVISE
summary: Keep the proposed architecture. Simplify the task sequence by removing temporary test setup, combining documentation work and running the local replay independently.
- [MEDIUM] specs/042-small-git-guard/tasks.md:31-34,66: Merge T004 and T008 into one test-first task after T007. Evidence: T004 introduces conditional fixture setup solely because the rules script may be absent. Waiting for T007 lets both suites use the real script immediately, while retaining a red run before implementing the audit and session hooks.
- [LOW] specs/042-small-git-guard/tasks.md:77-78: Combine T012 and T013 into one documentation task with a final shared test run. Evidence: The tasks are already sequential because the full text checks read both sets of documentation. Combining them removes a handoff and repeated runs of the worker and inspect tests while preserving the generated-file steps.
- [LOW] specs/042-small-git-guard/tasks.md:57,79,105: Run the local replay as soon as T006 and T009 finish, leaving the paid live sessions as a separate release check. Evidence: The replay loads the hook directly and needs only the saved commands. T014 currently places it behind a live run costing about 25 Sonnet sessions. Separating the runs gives earlier feedback and allows either check to be repeated independently.
session: 01a2b889-86ff-7731-8e5f-fb714d2f087c

## plan | 2026-12-27T17:48:25Z | sha256 2476138c7fe66d90d1f8613a0cd168f9a4a983f28386b0362ce34284eba76b2e | WAIVED
reason: Inspect changed the plan only by fixes of its findings F1 to F15, with no approach change
