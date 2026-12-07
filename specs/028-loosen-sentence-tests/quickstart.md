# Quickstart: Loosen sentence tests

Run every command from the project root. `<scratch>` is the session scratchpad, outside the repo. Base commit: `072ade8`.

Gate: steps 3 and 4 run only after the build commits of T002 to T024: `git worktree add` checks out a commit, so uncommitted test changes are not in the worktree. Check first: `git status --porcelain -- tests/ agents/st-test.md` prints nothing.

## 1. One test file (each US1 task)

```bash
bash tests/test_pin_unique.sh tests/test_state.sh
```

Expected: exit 0. It runs `tests/test_state.sh` with the pin log on, so it fails with `FAIL test_state.sh exits <rc>` and that file's output when the test file itself fails. Before the task it prints `FAIL` (no rows logged, or a row that is long or not unique).

## 2. Duplicates across files (T024)

```bash
bash tests/test_pin_unique.sh tests/test_advisor_config.sh tests/test_advisor_rules.sh tests/test_design_lane.sh tests/test_inspect.sh tests/test_lane_steps.sh tests/test_lock_rules.sh tests/test_model_files.sh tests/test_on_demand.sh tests/test_plan_rules.sh tests/test_pr_skill.sh tests/test_research.sh tests/test_risk_rules.sh tests/test_screen_rules.sh tests/test_shortcuts.sh tests/test_state.sh tests/test_test_scope.sh tests/test_triage_rules.sh tests/test_update_rules.sh tests/test_worker_rules.sh
```

Expected: exit 0, no duplicate line.

Raw positive greps left outside `has` (CHK007), also in T024, before the commits. Review each line printed: each must be a negative, an outcome, a whole-line `-x` token, a token by the token rule, a rule 8 item check on its list line, or an out-of-scope target. Route any other one through `has` or `log`:

```bash
grep -nE 'grep -[a-zA-Z]*F' tests/test_advisor_config.sh tests/test_advisor_rules.sh tests/test_design_lane.sh tests/test_inspect.sh tests/test_lane_steps.sh tests/test_lock_rules.sh tests/test_model_files.sh tests/test_on_demand.sh tests/test_plan_rules.sh tests/test_pr_skill.sh tests/test_research.sh tests/test_risk_rules.sh tests/test_screen_rules.sh tests/test_shortcuts.sh tests/test_state.sh tests/test_test_scope.sh tests/test_triage_rules.sh tests/test_update_rules.sh tests/test_worker_rules.sh tests/test_session_hooks.sh
```

## 3. Issue repro, SC-001 (T025)

```bash
git worktree add --detach <scratch>/wt-base 072ade8
git worktree add --detach <scratch>/wt-head HEAD
```

In each worktree, with the Edit tool, change `After the commit lands` to `After the commit succeeds` in `skills/st-close/SKILL.md`. Then, for `<wt>` = each worktree:

```bash
bash <wt>/tests/test_state.sh; echo rc=$?
bash <wt>/tests/test_inspect.sh; echo rc=$?
python3 <wt>/tests/test_phase_hook.py; echo rc=$?
bash <wt>/tests/test_shortcuts.sh; echo rc=$?
```

Expected: in `wt-base`, `FAIL S1` with `rc=1` and `FAIL H2 st-close skill phase` with `rc=1` (the control: the repro is real). In `wt-head`, all four `rc=0`.

## 4. Mutation run, SC-004 (T026)

```bash
git worktree add --detach <scratch>/wt-mut HEAD
python3 -I <scratch>/mutate.py <scratch>/wt-mut
```

`<scratch>/mutate.py` (written with the Write tool) does this for each of the 21 changed test files, one at a time:

1. Run the test file from the worktree. It must exit 0 with no `FAIL` line (green baseline), else the file counts as failed.
2. Pick the row. Wired file (the 19 of `tests/test_pin_unique.sh`): the run of step 1 is made with `ST_PIN_LOG=<scratch>/<file>.log`; take the first logged row whose target is in scope and whose text is on exactly one line of the target. In a grouped file this is a row of the first group. `tests/test_session_hooks.sh`: `agents/st-build.md`, text `` `[st-build]` ``. `tests/test_phase_hook.py`: `skills/st-close/SKILL.md`, text `` `Phase: done` ``.
3. Read the target bytes, write them back without the one line that holds the text, and run the test file again.
4. Write the old bytes back.

Expected: each run of step 3 exits non-zero and prints at least one `FAIL` line (in a grouped file, the first group's line). The script prints `<file> red: <FAIL lines>` per file and exits 1 when any file had no green baseline or stayed green. It writes only inside `<scratch>/wt-mut`.

## 5. Full checks (T027)

```bash
bash tests/test_pin_unique.sh
```

Expected: exit 0, the census line, and one line per `long` row. Each `long` row is in `plan.md` "Exceptions" with rule 7 as its reason.

## 6. Kept checks, FR-002 to FR-004 and FR-009 (T028)

```bash
git diff -U0 072ade8 -- tests/ | grep -E '^-' | grep -E '! grep|	gone	|assertNotIn|grep -c|grep -n|grep -qx|diff '
git diff --quiet 072ade8 -- procedures/tasks.md; echo rc=$?
```

Expected: for each removed line printed, a `+` line keeps the same negative or outcome part (or the line is a planned duplicate drop). `rc=0` for `procedures/tasks.md`.

## 7. Every changed test and every reader of agents/st-test.md, SC-005 (T029)

```bash
for t in tests/test_pin_unique.sh tests/test_advisor_config.sh tests/test_advisor_rules.sh tests/test_design_lane.sh tests/test_inspect.sh tests/test_lane_steps.sh tests/test_lock_rules.sh tests/test_model_files.sh tests/test_on_demand.sh tests/test_plan_rules.sh tests/test_pr_skill.sh tests/test_research.sh tests/test_risk_rules.sh tests/test_screen_rules.sh tests/test_shortcuts.sh tests/test_state.sh tests/test_test_scope.sh tests/test_triage_rules.sh tests/test_update_rules.sh tests/test_worker_rules.sh tests/test_session_hooks.sh tests/test_local_files.sh tests/test_harness_model.sh tests/test_no_frontend_design.sh; do bash $t </dev/null >/dev/null 2>&1 || echo FAIL $t; done; for t in tests/test_phase_hook.py tests/test_model_hook.py; do python3 $t </dev/null >/dev/null 2>&1 || echo FAIL $t; done
```

Expected: no output. The other test files read no changed file, so their base result (pass) holds.

## Clean up

```bash
git worktree remove --force <scratch>/wt-base
git worktree remove --force <scratch>/wt-head
git worktree remove --force <scratch>/wt-mut
```
