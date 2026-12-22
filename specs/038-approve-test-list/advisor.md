## plan | 2026-12-22T02:48:11Z | sha256 e246a817727a4e09c975f0824cd7fda44ff6b21744b9e7eb90fb689fd80a100a | REVISE
summary: Let each file lane advance when its own tests are ready, and remove two duplicate test runs.
- [MEDIUM] specs/038-approve-test-list/tasks.md:174-186: Schedule work by file lane. Let each build task start after its own red run, and let the US2 hook work start once T005 is green. Evidence: The phase order makes T005 wait for the worker and documentation tests, then makes US2 wait for all three US1 builds. The task list already identifies the narrower dependencies: T005 needs T002, and T008 needs T005. The US1 checkpoint can still require all three lanes to be green.
- [LOW] specs/038-approve-test-list/tasks.md:63-65: Run each lock-2 case once against the real hook and once against the modified copy. Evidence: TL8 already checks that the real hook denies every case. TL9 repeats every real-hook invocation before checking the copy. Keep the shared case list, use TL8 for the real hook, and use TL9 for the copy. The two results still demonstrate the effect of removing the guard.
- [LOW] specs/038-approve-test-list/tasks.md:211: Use the T005–T007 green results for the US1 checkpoint and reserve the full rerun for T014 after the stories merge. Evidence: The test commands in T005–T007 collectively run all nine files listed in T014. The MVP instruction asks for those checks again immediately after Phase 4, with no intervening change identified.

## plan | 2026-12-22T03:59:07Z | sha256 c50fba08bccbbb8e99012af44a494a89c058ee373ff9119674b94761521e37a5 | REVISE
summary: Three changes would shorten the build schedule and reduce duplicate maintenance while preserving the planned checks.
- [MEDIUM] specs/038-approve-test-list/tasks.md:182: Let T010 start when T006 passes and T011 start when T007 passes. Each can proceed as soon as its own files are ready. Evidence: T010 exercises the worker script changed by T006. T011 checks documentation changed by T007. Requiring both predecessors for both tasks makes whichever lane finishes first wait for the other. T014 already checks the merged result.
- [LOW] specs/038-approve-test-list/tasks.md:89: Have W15 compare the README bullet directly with the fenced C8 text, using the same approach as the existing monitor contract check. Evidence: T004 asks W15 to copy the full C8 wording into the test, and T007 puts that wording in README.md. Reading the expected bullet from contracts/interfaces.md:82 preserves the exact-text check and removes a third copy that editors must keep in sync.
- [LOW] specs/038-approve-test-list/tasks.md:169: Use T014’s full hook-suite run as the final negative-control check. Keep the focused Q2 command for diagnosing a failure. Evidence: T014 calls for both Q1 and Q2. Q1 runs the full hook suite, and quickstart.md:28 confirms that it already executes TL9. Running the Q2 command immediately afterward repeats TL8 through TL11 on the same revision.

## plan | 2026-12-22T04:44:59Z | sha256 002319e49a069b18c8da169462e98b0f19d1d539a07a5f1f839c758901c6ff95 | REVISE
summary: W15c now compares the README directly with the contract. Two further changes would reduce build time without dropping checks.
- [MEDIUM] specs/038-approve-test-list/tasks.md:183: Let T010 start as soon as T006 passes. Keep the T007 dependency on T011, which tests the documentation. Evidence: T010 adds dialog cases to tests/test_st_worker.sh and exercises the worker script from T006. T007 updates documentation and rebuilds the harness page. The shared dependency at line 183 makes the worker tests wait for that rebuild even when their inputs are ready.
- [LOW] specs/038-approve-test-list/tasks.md:170: Run each suite once at the final gate. Use test_pin_unique.sh for its five constituent suites and count the full hook run as the Q2 negative-control check. Evidence: T014 lists five shell suites individually before test_pin_unique.sh. That runner lists all five at tests/test_pin_unique.sh:7, executes each at line 79 and reports failures. T014 also requests Q2 after Q1, although quickstart.md:28 confirms that Q1 already runs TL9. The focused commands remain available for diagnosing failures.

## decisions | 2026-12-22T06:02:45Z | /advisor
summary: US1 and US2 decisions: accepted; NUL item changed to a fail-closed catch in lock2 with a pin; process-substitution commit forms probed (dropped as unjudgeable) and to be pinned; end-of-Build diff from 01c2065 so 3cd560e is reviewed

## decisions | 2026-12-22T06:14:34Z | /advisor
summary: US3 decisions: accepted; folder removal turns off autonomous mode for answer and goal (named to user, not under D20 text); TW16 vacuous check fixed in final round

## diff | 2026-12-22T07:00:56Z | /advisor
summary: End-of-Build diff from 01c2065: split_commands, lock2 catch and answer check read correct; quoted ~ and leading - in the lock path word fixed in is_lock with pins; vacuous --never row removed
