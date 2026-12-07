## plan | 2026-12-07T05:57:36Z | sha256 ef3c6cad558bc662988a87739d0e5ea9b801d63b65191150592c57f6dc37adec | REVISE
summary: Three changes would simplify the build while preserving the repro and deletion proofs.
- [MEDIUM] specs/028-loosen-sentence-tests/plan.md:163: Define `log` and `has` once in `tests/pin_helpers.sh` and source it from each wired test. Evidence: All 19 shell files would receive identical functions that encode the same four-field log format. A shared helper lets each test keep its existing assertions and gives maintainers one place to change that format.
- [MEDIUM] specs/028-loosen-sentence-tests/data-model.md:67: Make the single-file checker report both the underlying test result and the pin audit in one invocation. Evidence: T002 through T020 each run the test directly, then ask the checker to run it again. The checker already captures the pins on the second run but discards the test output and exit status. Propagating failures and showing their output would remove one execution per task, including a measured 9.7 seconds for `test_inspect.sh`.
- [LOW] specs/028-loosen-sentence-tests/tasks.md:105: Move the one-line agent edit immediately after T001 demonstrates the expected failure, then fold exception reporting into T023. Evidence: T026 waits for US1 because its validation runs the full checker. Its edit owns a separate file and has a one-line independent check. Landing it before the parallel edits lets T023 use the default checker invocation, remove duplicates, and record exceptions from the successful run. That cuts the explicit 19-file command and the separate T027 census run while preserving T029 as the final regression check.

## plan | 2026-12-07T06:20:23Z | sha256 58bdeceb50e4b9740a6c7efee1904dc40ef9d2dc50eb9a6fada0429f58ea430a | REVISE
summary: Two simplifications remain: share the pin-log helpers and collect the exception report during the duplicate check.
- [MEDIUM] specs/028-loosen-sentence-tests/plan.md:164: Define `log` and `has` once in `tests/lib/pins.bash` and source it relative to each test script. Evidence: The plan puts identical definitions in 19 scripts. Both functions use the caller’s existing `root` and arguments, so one helper can serve all 19. A future change to the four-field log format would then require one producer edit.
- [LOW] specs/028-loosen-sentence-tests/tasks.md:70: Have the no-argument checker propagate child failures, then merge T027’s exception reporting into T024. Evidence: T024 passes all 19 filenames explicitly to get their exit statuses. T027 runs the same 19 files again to print the census and exceptions. The agent rule is already in place at T002, so after resolving duplicates T024 can use one successful default run to verify the files and record exceptions. T029 can still perform the final regression check.

## decisions | 2026-12-07T07:31:46Z | /advisor
summary: US1 small decisions: /advisor overloaded, no answer; decisions stand as listed

## diff | 2026-12-07T07:32:01Z | /advisor
summary: end-of-Build diff c5a6002..22f8a9a: /advisor overloaded, no answer; the US1 review fixes were each proved red on a mutated copy
