## plan | 2026-12-10T18:28:43Z | sha256 a23542bdbc7e925853f05b09b3ad828b7e371650f170bb58be46ebfcfee6c1ff | REVISE
summary: The adopt MVP can start sooner. The plan can also share guard-file construction, combine the reply-text tasks, and run cross-hook tests once both hooks are ready.
- [MEDIUM] specs/032-worker-adopt-push/tasks.md:144: Move T001 and T002 to the start of US3 so work on adopt can begin immediately. Evidence: Phase 2 names US3 as the consumer of `autonomous_live`, yet the execution order makes both the adopt MVP and the reply-text change wait for that refactor. T001 and T002 can retain their test-first order immediately before the push work.
- [MEDIUM] specs/032-worker-adopt-push/plan.md:110: Use one function in `st-worker.sh` to construct the guard JSON for both `adopt` and `start`. Evidence: The adopt design at line 110 builds the guard as `start` does. The start design at line 129 repeats the commit, branch, and push-field rules and handles an empty input file. T007 can extract the common construction for both callers, leaving T021 to enable the push field only for autonomous `start`.
- [LOW] specs/032-worker-adopt-push/tasks.md:73: Combine T012 through T014 into one test-first task for the autonomous-on reply. Evidence: AU12 and AU13 check the same scope statement in the skill and README. The current split creates two phases and requires filtered test output while the edits land separately. One task can observe both checks fail, update both copies, and run `tests/test_worker_rules.sh` once to confirm the change.
- [LOW] specs/032-worker-adopt-push/tasks.md:105: Keep the US3 implementation edits parallel and run their cross-file checks at the Phase 8 checkpoint. Evidence: T019, T020, and T021 each prescribe a retry when a test reads a sibling task’s unfinished hook. Moving those three suite commands to the checkpoint gives each suite a completed set of inputs and removes the retry instructions.

## plan | 2026-12-10T21:04:15Z | sha256 7b226f998ff86b376ed7d720492179b1f3ba239b5456b191389d37852ae0b130 | WAIVED
reason: Inspect changes are fixes of findings only (D197-D202, pin lengths, test rows, wording); the approach of the plan is unchanged.

## decisions | 2026-12-10T22:31:35Z | /advisor
summary: D203-D210 hold; checked live: start makes branches from a sha so branch.B.merge is unset until push -u sets refs/heads/B, push.followTags unset; st-status reads the guard file with Read, cat or jq, all allowed.

## diff | 2026-12-10T22:35:03Z | /advisor
summary: Diff df5b560..HEAD (D209 adopt hardening, D210 git dir check) holds: git() and stratum_dir() always return strings so own_push cannot raise, exit 3 fails before any write, A22 reads the agent list before tab list. CLAUDE_PROJECT_DIR is unset in Bash, so the hook env stays a W4 live check.
