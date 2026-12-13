# Inspect proposals for 034 (orchestrator picks, for Codex and agy review)

Source: the `## Validate` section at the end of plan.md (st-inspect, verdict CONDITIONAL). Read it with spec.md, decisions.md, plan.md, contracts/*.md, quickstart.md and tasks.md.

For each item: agree or disagree with the pick, with a reason. A MEDIUM is fixed only if both reviewers agree to fix it.

## HIGH (orchestrator verified, will fix)

- F1 tasks.md:44, T002 case I1: the interrupt case never checks that `<tmp>/mark` appeared before the kill, so it passes at base (rc 127) and if the check never starts. Pick: add `[ -e "$tmp/mark" ]` after the wait and before the kill.
- F2 tasks.md:44 and :72, T002 and T006 argument tables: `IFS='|' read` stops at the first newline (probed: `$'x|true\n'` reads as `true`), so the newline rows test the wrong rule, and three rows get cut to valid values and stay red after a correct build. Pick: build rows as array elements, not with `read`, and add one row whose only defect is a newline, such as `$'grep -q x f.py\ntrue'`.

## MEDIUM (fix only if both agree)

- F3 tasks.md:42, 44, 72: `! bash <file>` also passes when a guard case breaks or the file crashes. Pick: fix. Each test task's `Test:` checks which cases are red, as T007 does: for T001 the `^FAIL` lines are exactly V1 to V4; for T002 every `^FAIL` label is one of its new cases; for T006 no `^FAIL` line has a T002 label.
- F4 / D1 spec.md:100-103 (FR-012 to FR-015): no real check gives no line, move-up, refused edit, and "no" at the commit prompt are proven only by phrase pins in goal.md. O1: accept as a limit of the attended pilot and record it in decisions.md; the user watches every run and a broken branch only leaves the goal unmet. O2: add a live Goal 5 to quickstart.md ("no" at the commit prompt gives a real QUICK NEEDS USER line and no commit). Pick: O1, because the spec scopes live proof to Goals 1 to 4 and each extra goal is a new attended step.
- F5 contracts/goal-skill.md:35: goal-run step 4 shows `st-verify.sh '<check>' <path>` with the path unquoted, but spec.md:69 says a path with a space or a `'` works. Pick: fix. Step 4 says each argument is quoted for the shell, as goal step 3 does; change the T007 pin if needed.

## LOW (orchestrator will fix when confirmed)

- F6 contracts/st-goal-check.md:28 and goal-line.md:9: a backtick in check or path becomes `\`` under printf %q and ends the backtick span around `<PASS>`. Pick: refuse a backtick in check and path (input rule, exit 2), with refusal rows.
- F7 tasks.md:98, T011: add `bash tests/test_local_files.sh` and `python3 tests/test_model_hook.py` (both read changed paths).
- F8 spec.md:54 against tasks.md:90: US3 independent test says Goals 1 and 3; T010 says Goals 1 to 4. Pick: spec US3 line names Goals 1, 3 and 4 (Goal 2 is US2's proof), tasks keep the operator gate on Goals 1 to 4.
- F9 plan.md:55: "step `head`" does not exist; use the data-model step name.
- F10 tasks.md:72, T006 G1: compare `<plugin>` with `pwd -P`, as the script does.
- F11 tasks.md:23 against :62: the Write/Edit rule applies to hand edits; T005's rebuild commands are allowed. Fix the wording.
- F12 spec.md:97 against contracts/st-verify-base.md:7: FR-009 says "as today" when the variable is not set, but the contract adds the fail-closed diff exit rule. Pick: FR-009 names that rule.
