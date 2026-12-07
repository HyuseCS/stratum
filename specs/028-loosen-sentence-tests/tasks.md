---

description: "Task list for 028-loosen-sentence-tests"
---

# Tasks: Loosen sentence tests

**Input**: `specs/028-loosen-sentence-tests/` (spec.md, plan.md, research.md, data-model.md, quickstart.md)

**Tests**: test first. T001 writes `tests/test_pin_unique.sh`, which is red until the US3 and US1 tasks are done.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- "Shrink" below means: apply `plan.md` "Rules for each pin" 1 to 12 to every in-scope pin of the file, and add the `log` and `has` helpers of `data-model.md` "Pin log row" where it says. Report each `long` row with the run that rule 7 found, and each pin that moved from prose to token with its old and new text.
- `bash tests/test_pin_unique.sh tests/<file>` runs `tests/<file>` with the pin log on and fails when that file fails, so it is the only Test command a wired file needs.
- No task changes a skill, agent (other than `agents/st-test.md`), procedure, template, `DESIGN.md` or `docs/`. `README.md` gets only the one line of T001 (D112). No comment lines. No version bump.
- Change files only with the Write or Edit tool.

---

## Phase 2: Foundational (Blocking Prerequisites)

- [X] T001 Write `tests/test_pin_unique.sh` as `data-model.md` "tests/test_pin_unique.sh" says: the list of 19 files, the file-argument mode (which also fails when a named file exits non-zero, and then shows its output) and the no-argument mode, the token rule of `data-model.md` "Token rule", the line count (FR-007), the 5-word limit with `long` exceptions (FR-001, SC-002), the duplicate check (FR-006), the `shortest key words` pin on `agents/st-test.md` (FR-008, no-argument mode only), the line count for rule-5-only tokens and `item` rows (at least one line), the skip of every target outside `skills/`, `agents/`, `procedures/` and `templates/`, the census line, and the 5 controls. Root from its own path. Also add the line `bash tests/test_pin_unique.sh` to the `## Tests` block of `README.md`, right after `bash tests/test_shell_writes.sh` (the last `bash tests/` line), and change nothing else in `README.md` (D112). Changes `tests/test_pin_unique.sh` and `README.md`. Test: `bash tests/test_inspect.sh; bash tests/test_pin_unique.sh` (`tests/test_inspect.sh` exits 0; `tests/test_pin_unique.sh` is red now: each of the 19 files logs no row and the FR-008 pin is missing; the 5 control checks print `ok`).

**Checkpoint**: the test exists and fails for the right reason.

---

## Phase 3: User Story 3 - New tests follow the rule (Priority: P3)

Runs first after T001: it owns only `agents/st-test.md`, and the US1 wave then runs against the final agent file.

**Goal**: the st-test agent has the rule of D106.

**Independent Test**: `grep -cF -- "shortest key words" agents/st-test.md` prints `1`.

- [X] T002 [US3] Add the line of `plan.md` "agents/st-test.md rule" as the last bullet of `## A test that can fail` in `agents/st-test.md`. Test: `[ "$(grep -cF -- "shortest key words" agents/st-test.md)" = 1 ] && bash tests/test_lock_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_session_hooks.sh && bash tests/test_model_files.sh && bash tests/test_on_demand.sh && bash tests/test_inspect.sh && bash tests/test_state.sh && bash tests/test_test_scope.sh && bash tests/test_local_files.sh && bash tests/test_harness_model.sh && bash tests/test_worker_rules.sh && bash tests/test_no_frontend_design.sh && python3 tests/test_model_hook.py`.

**Checkpoint**: the rule line is on one line of `agents/st-test.md`, and the files that read it are still green.

---

## Phase 4: User Story 1 - Rewording a skill does not fail tests (Priority: P1) MVP

**Goal**: every long prose pin is a token, key words on one line, or gone.

**Independent Test**: `quickstart.md` step 3 (the issue repro): red at `072ade8`, green at HEAD.

- [X] T003 [P] [US1] Shrink `tests/test_advisor_config.sh`. Owns: `tests/test_advisor_config.sh`. Test: `bash tests/test_pin_unique.sh tests/test_advisor_config.sh`.
- [X] T004 [P] [US1] Shrink `tests/test_advisor_rules.sh`. Keep A4, A5, A7 (duplicate table). Owns: `tests/test_advisor_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_advisor_rules.sh`.
- [X] T005 [P] [US1] Shrink `tests/test_design_lane.sh`. Owns: `tests/test_design_lane.sh`. Test: `bash tests/test_pin_unique.sh tests/test_design_lane.sh`.
- [X] T006 [P] [US1] Shrink `tests/test_inspect.sh`. Drop the row `H2 st-close skill phase` (D1.1). Keep the row `rename skills/st-plan/SKILL.md:35` (D1.20). Owns: `tests/test_inspect.sh`. Test: `bash tests/test_pin_unique.sh tests/test_inspect.sh`.
- [X] T007 [P] [US1] Shrink `tests/test_lane_steps.sh`: add `log "$root/$file" "$phrase"` in the `has` branch of `rows()`. Drop rows 9, 10, 11, 13, 15, 18, 20 and 24 (D1.12, D1.6, D1.15, D1.19, D1.3, D1.4, D1.16, D1.7). Leave rows 28, 29 and 37 (out of scope). Leave all `gone` rows as they are, also the 14 negative duplicates (D111). Owns: `tests/test_lane_steps.sh`. Test: `bash tests/test_pin_unique.sh tests/test_lane_steps.sh`.
- [X] T008 [P] [US1] Shrink `tests/test_lock_rules.sh`: its `check()` calls `has "$root/$2" "$3"`. Keep L1 on `agents/st-test.md` and `skills/st-build/SKILL.md` (D1.6, D1.7). Owns: `tests/test_lock_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_lock_rules.sh`.
- [X] T009 [P] [US1] Shrink `tests/test_model_files.sh`. Keep the 17 agent-name tokens of line 43 (D1.30 to D1.46). Owns: `tests/test_model_files.sh`. Test: `bash tests/test_pin_unique.sh tests/test_model_files.sh`.
- [X] T010 [P] [US1] Shrink `tests/test_on_demand.sh`. Drop row `#18 FR-005 revise` (line 269, D1.11). Drop the `w10` heredoc (lines 257 to 259) and the `grep -qF -- "$w10"` part of check `#17 FR-014 build skill` (line 260), and keep its count `= 1` (D1.8). Keep line 284 (D1.16). Owns: `tests/test_on_demand.sh`. Test: `bash tests/test_pin_unique.sh tests/test_on_demand.sh`.
- [X] T011 [P] [US1] Shrink `tests/test_plan_rules.sh`. Keep DL9 (D1.19). Owns: `tests/test_plan_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_plan_rules.sh`.
- [X] T012 [P] [US1] Shrink `tests/test_pr_skill.sh` (it reads `$skill`, overridable by `ST_PR_SKILL`). Owns: `tests/test_pr_skill.sh`. Test: `bash tests/test_pin_unique.sh tests/test_pr_skill.sh`.
- [X] T013 [P] [US1] Shrink `tests/test_research.sh`. The `read -r` variables of lines 22 to 39 are commands and stay as they are. Owns: `tests/test_research.sh`. Test: `bash tests/test_pin_unique.sh tests/test_research.sh`.
- [X] T014 [P] [US1] Shrink `tests/test_risk_rules.sh`. Drop R3 (D1.2). Keep R1 (D1.3). Owns: `tests/test_risk_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_risk_rules.sh`.
- [X] T015 [P] [US1] Shrink `tests/test_screen_rules.sh`, also its variable pins of lines 7 to 43. `v8` and `v8a` (line 24) feed the outcome check at line 84 and the negative at line 86: those checks keep the old text in their own variables (rule 3). Leave the README, DESIGN, `specs/010` and THIRD_PARTY_NOTICES pins (out of scope). Owns: `tests/test_screen_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_screen_rules.sh`.
- [X] T016 [P] [US1] Wire `tests/test_shortcuts.sh`: route its positive pins of lines 131 to 135 through `has`. Line 69 (extract and run) stays. Owns: `tests/test_shortcuts.sh`. Test: `bash tests/test_pin_unique.sh tests/test_shortcuts.sh`.
- [X] T017 [P] [US1] Shrink `tests/test_state.sh`. Keep S1 and S3 (D1.1, D1.2): S1 and S2 keep the token `` `Phase: done` ``, S3 the token `` `Lane:` ``, S5 and S6 the token `` `Build done.` ``, each with the fewest words that make it one line. Owns: `tests/test_state.sh`. Test: `bash tests/test_pin_unique.sh tests/test_state.sh`.
- [X] T018 [P] [US1] Shrink `tests/test_test_scope.sh` (variables S1 to S6 of lines 6 to 11). `suite_bad` (line 18) reads `$S1`, `$S3`, `$S4` and `$S5` for the repo rule at line 28 (an outcome): it keeps the old texts in their own variables (rule 3). Line 28 stays. Owns: `tests/test_test_scope.sh`. Test: `bash tests/test_pin_unique.sh tests/test_test_scope.sh`.
- [X] T019 [P] [US1] Shrink `tests/test_triage_rules.sh`. Drop the row `keep st-inspect` (D1.20). Keep TP1 (D1.4). Owns: `tests/test_triage_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_triage_rules.sh`.
- [X] T020 [P] [US1] Shrink `tests/test_update_rules.sh`: `scoped()` calls `log "$root/$2" "$5"`; the CS rows of lines 72 to 74 call `log` too. Owns: `tests/test_update_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_update_rules.sh`.
- [ ] T021 [P] [US1] Shrink `tests/test_worker_rules.sh`: its `check()` calls `has "$root/$2" "$3"`; the section, step-4 and step rows (lines 124 to 159, 219, 221, 225, 226) call `log`. Keep W10 (D1.8). Apply rule 8 to W1, W3, W5 and the other approval rows: find the list line by its lead key words, then check each listed item on that line only, and log each item check with `log "$root/<file>" "<item>" item`. W1 and W3 pin `skills/st-worker/SKILL.md:39`, a line with many approval and never rules: give each of those rule sentences its own key-word pin (for example one for `Never pick an option that says "don't ask again"`). Lines 166 and 169 (whole-line report format), 171 to 176 (outcomes) and the `gone` table stay. Owns: `tests/test_worker_rules.sh`. Test: `bash tests/test_pin_unique.sh tests/test_worker_rules.sh`.
- [ ] T022 [P] [US1] Shrink `tests/test_session_hooks.sh` line 55 to the token `` `[$n]` `` per agent. No wiring. Owns: `tests/test_session_hooks.sh`. Test: `bash tests/test_session_hooks.sh`.
- [X] T023 [P] [US1] Shrink `tests/test_phase_hook.py` as `research.md` R4 says: the two `done` pins become `` `Phase: done` ``; the `agents/st-quick.md` pin becomes key words with an assert that they are on exactly one line; the `agents/st-close.md` negative keeps the old text in its own variable. Owns: `tests/test_phase_hook.py`. Test: `python3 tests/test_phase_hook.py`.
- [ ] T024 [US1] Run the duplicate check over all 19 wired files. For each duplicate line, drop the copy as `plan.md` "Duplicate pins" says for overlaps. Then review the raw positive greps of `quickstart.md` step 2 and route any prose pin left outside `has` or `log`. Do this before the commits that T025 and T026 use. Test: `bash tests/test_pin_unique.sh tests/test_advisor_config.sh tests/test_advisor_rules.sh tests/test_design_lane.sh tests/test_inspect.sh tests/test_lane_steps.sh tests/test_lock_rules.sh tests/test_model_files.sh tests/test_on_demand.sh tests/test_plan_rules.sh tests/test_pr_skill.sh tests/test_research.sh tests/test_risk_rules.sh tests/test_screen_rules.sh tests/test_shortcuts.sh tests/test_state.sh tests/test_test_scope.sh tests/test_triage_rules.sh tests/test_update_rules.sh tests/test_worker_rules.sh`.
- [ ] T025 [US1] After T002 to T024 are committed, run the issue repro of `quickstart.md` step 3: `git worktree add --detach <scratch>/wt-base 072ade8` and `git worktree add --detach <scratch>/wt-head HEAD` (never a plain copy), change `After the commit lands` to `After the commit succeeds` in `skills/st-close/SKILL.md` of each worktree with the Edit tool, run the test, then `git worktree remove --force` both. Writes nothing in the repo. Test: `for w in <scratch>/wt-base <scratch>/wt-head; do echo "== $w"; bash $w/tests/test_state.sh; echo rc=$?; bash $w/tests/test_inspect.sh; echo rc=$?; python3 $w/tests/test_phase_hook.py; echo rc=$?; bash $w/tests/test_shortcuts.sh; echo rc=$?; done` (wt-base: `FAIL S1` and `FAIL H2 st-close skill phase`, each with `rc=1`; wt-head: four `rc=0`).

**Checkpoint**: the repro passes at HEAD, and each of the 21 files is green.

---

## Phase 5: User Story 2 - Deleting a rule still fails a test (Priority: P2)

**Goal**: proof that each shrunk file still guards its rules.

**Independent Test**: `quickstart.md` step 4.

- [ ] T026 [US2] After T002 to T024 are committed, write `<scratch>/mutate.py` with the Write tool (outside the repo) as `quickstart.md` step 4 says, add the worktree `<scratch>/wt-mut` at HEAD with `git worktree add`, run it, then remove the worktree. Writes nothing in the repo. Test: `python3 -I <scratch>/mutate.py <scratch>/wt-mut` (exit 0: each of the 21 files is green before the delete and prints `<file> red: <FAIL lines>` after it).

**Checkpoint**: 21 of 21 files go red on one deleted guarded line.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [ ] T027 Run `tests/test_pin_unique.sh` in full (`quickstart.md` step 5). Copy each `long` row it prints into `plan.md` "Exceptions", with its target, its run and rule 7 as the reason. Changes only `plan.md`. Test: `bash tests/test_pin_unique.sh`.
- [ ] T028 Write `<scratch>/kept.py` with the Write tool (outside the repo) as `quickstart.md` step 6 says: it compares the negative, outcome and token pins of the 22 changed test files at `072ade8` with HEAD and exits 1 when one is lost. Writes nothing in the repo. Test: `python3 -I <scratch>/kept.py 072ade8 && git diff --quiet 072ade8 -- procedures/tasks.md` (exit 0; the script's control prints `ok   control`).
- [ ] T029 Run every changed test file and every reader of `agents/st-test.md` (SC-005, FR-010). Test: `for t in tests/test_pin_unique.sh tests/test_advisor_config.sh tests/test_advisor_rules.sh tests/test_design_lane.sh tests/test_inspect.sh tests/test_lane_steps.sh tests/test_lock_rules.sh tests/test_model_files.sh tests/test_on_demand.sh tests/test_plan_rules.sh tests/test_pr_skill.sh tests/test_research.sh tests/test_risk_rules.sh tests/test_screen_rules.sh tests/test_shortcuts.sh tests/test_state.sh tests/test_test_scope.sh tests/test_triage_rules.sh tests/test_update_rules.sh tests/test_worker_rules.sh tests/test_session_hooks.sh tests/test_local_files.sh tests/test_harness_model.sh tests/test_no_frontend_design.sh; do bash $t </dev/null >/dev/null 2>&1 || echo FAIL $t; done; for t in tests/test_phase_hook.py tests/test_model_hook.py; do python3 $t </dev/null >/dev/null 2>&1 || echo FAIL $t; done` (no output).

---

## Dependencies & Execution Order

### Phase Dependencies

- Foundational (T001): first. It blocks all stories.
- US3 (T002): right after T001. It owns only `agents/st-test.md`. It runs before the US1 wave because several US1 files read `agents/st-test.md` (T006, T007, T008, T009, T010, T017, T018, T022), so the wave runs against the final agent file.
- US1: T003 to T023 after T002, all at the same time. T024 after all of them. T025 after T024 is committed.
- US2 (T026): after T024 is committed. It shares no file with T025 (both write only in scratch worktrees), so the two can run at the same time.
- Polish (T027 to T029): after US1, US2 and US3.

### FR coverage

| FR | Test that can fail (before the build) | Build |
|---|---|---|
| FR-001, FR-005, FR-007 | T001 (line count, 5-word limit) | T003 to T023 |
| FR-006 | T001 (duplicate check) | T006, T007, T010, T014, T019, T024 |
| FR-008 | T001 (`shortest key words` pin) | T002 |
| FR-002, FR-003, FR-004, FR-009 | keep requirements, no build task: T028 (`kept.py`) exits 1 on a lost negative, outcome or token pin, and `git diff --quiet` fails on a change to `procedures/tasks.md` | none |
| FR-010 | T029 | none |

## Parallel Example: User Story 1

```text
T003 to T023 at the same time: each owns one test file.
Each wired file runs: bash tests/test_pin_unique.sh tests/<file>
```

## Implementation Strategy

1. T001, see it red.
2. T002 (the agent rule).
3. US1 in one parallel wave (T003 to T023), then T024 and T025. Stop and check: the repro is green. This is the MVP.
4. US2.
5. Polish.
