## plan | 2026-12-02T02:40:10Z | sha256 1176e726775f33fcd7681fe84891211a38805859519f39bea8c73f5d642c2d4d | REVISE
summary: The two-string implementation is already small. One test-first cycle and one expected prompt fixture would simplify the build while preserving the live worker check.
- [LOW] specs/027-worker-goal-check/tasks.md:69: Combine T001 and T003 into one test task, then T002 and T004 into one implementation task. Run the suite once at each stage and keep T005 as the separate live check. Evidence: T001 already records a scratch run that showed both sets of failures together and passed after both edits. The current sequence calls for four runs of the same roughly 90-second suite before T005.
- [LOW] specs/027-worker-goal-check/tasks.md:33: Keep one literal expected prompt in the test. Reuse P for followup and derive P94 by substituting the branch name in P. Evidence: T001 asks the implementer to copy the full prompt into three variables. P and fuP use the same test command and branch, and P94 differs only by branch. A single test fixture preserves the word-for-word assertions across commands and gives future wording changes one place to edit.

## plan | 2026-12-02T03:07:55Z | sha256 81c6741760767f77768a557d1339f8a0133c883f47fca27fb940e45d4558a1d5 | REVISE
summary: Keep the combined test and implementation tasks. Two small changes to the test commands would make the failing checks easier to observe and save a full suite run.
- [MEDIUM] specs/027-worker-goal-check/tasks.md:42: In T001, run the two scripts with new assertions independently. Run all five scripts together in T002. Evidence: T001 expects failures from both test_st_worker.sh and the W44 check in test_worker_rules.sh. The command joins them with &&, so the first expected failure stops execution before W44 runs. Two separate invocations show both results in the same test-first step.
- [LOW] specs/027-worker-goal-check/tasks.md:58: Let T003 proceed directly to the live worker run when the operator uses the revision that passed T002. Evidence: T002 already runs test_st_worker.sh as part of its five-script check. T003 asks the operator to repeat that roughly 90-second suite before opening the live pane. Reusing the passing result for the same revision leaves the operator with just the two-round live check.

## plan | 2026-12-02T03:08:25Z | sha256 24e8ba08b480f467221acb29987446bc8cea00afaa80452c0e4d07fe4c557f1e | WAIVED
reason: Codex plan round 2 REVISE had only MEDIUM and LOW findings; the fix changed only T001 and T003 test commands in tasks.md, no approach change

## decisions | 2026-12-02T04:24:56Z | /advisor
summary: /advisor on 027 story decisions: all 6 stand, none to the user; run T003 live before Close and add a followup round with no code change
