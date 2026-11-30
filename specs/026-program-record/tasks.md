---
description: "Tasks for 026 program record"
---

# Tasks: program record

**Input**: `specs/026-program-record/` (spec.md, decisions.md, plan.md, research.md, data-model.md, contracts/rule-text.md, quickstart.md)

**Tests**: required (every FR has a test task before its build task). Each phrase test task must show exactly its red rows (quickstart.md section 1) before its build task.

**Build rules (plan.md)**: copy the text of contracts/rule-text.md byte for byte, at the place each contract names. Each `text` block line is one line in the target file, no wrap. Keep every other line of each file. Do not edit `skills/st-grill/SKILL.md`, `skills/st-research/SKILL.md`, `hooks/st-phase.py`, `README.md`, `DESIGN.md` or `docs/harness/`. Add no comment to any file.

**Row rules**: a phrase is the contract line with its leading spaces removed. In `tests/test_plan_rules.sh`, a row is `<ID>|skills/st-define/SKILL.md|<phrase>` in the first `ROWS` heredoc, after row `DL20`. In `tests/test_inspect.sh`, a row is `<name><TAB><target><TAB><phrase>` in a new `phrases <<'EOF'` block placed right before the final `exit $fail`.

**Baseline**: every test named below passes on commit `f5f980d`.

**Task test command** (`<TC>`): `bash tests/test_lane_steps.sh && bash tests/test_inspect.sh && bash tests/test_plan_rules.sh && python3 tests/test_phase_hook.py`.

**Reader tests** (`<RD>`): `bash tests/test_plan_rules.sh && bash tests/test_inspect.sh && bash tests/test_lane_steps.sh && bash tests/test_research.sh && bash tests/test_state.sh && bash tests/test_shortcuts.sh && bash tests/test_test_scope.sh && bash tests/test_worker_rules.sh && bash tests/test_local_files.sh && bash tests/test_on_demand.sh && bash tests/test_triage_rules.sh && bash tests/test_harness_model.sh coverage-data missing && python3 tests/test_phase_hook.py`. These are the tests that read a touched file by path or by a glob over all skills and agents (research.md R6).

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

---

## Phase 1: Setup

None.

## Phase 2: Foundational

None.

---

## Phase 3: User Story 1 - Start a program and keep its decisions at Define (Priority: P1) MVP

**Goal**: Define finds or asks the program, makes `specs/programs/<name>/decisions.md`, writes `Program: <name>` into `spec.md`, writes program decisions as `P` lines only on the user's word, and commits the program file with the spec. The phase hook never takes the program folder as a feature.

**Independent Test**: T001 green; T002 rows red, then green after T003; quickstart.md M1, M2, M3, M9, M10.

- [X] T001 [P] [US1] Test for FR-002 in tests/test_phase_hook.py. In `test_feature_directory_on_define`, add a subtest `program folder` right after the subtest `folder without spec.md`, in the same style: (a) `self.spec_folders_reset(old, phase="define", define_before=old)`, make `specs/programs/demo/decisions.md` (folders with `os.makedirs`, an empty file), then `before = self.raw()`, `self.assertEqual(self.post_tool("Write"), "")`, `self.assertEqual(self.raw(), before)`; (b) reset the same way, make `specs/programs/demo/decisions.md` and `self.spec_folder("017-w")`, then `self.assertEqual(self.post_tool("Write"), "")` and `self.assertEqual(self.read_state()["feature_directory"], "specs/017-w")`. Green at once: the hook already meets FR-002 (research.md R1). Negative control N8 in T010 proves it can fail. Owns: `tests/test_phase_hook.py`. Test: python3 tests/test_phase_hook.py.
- [X] T002 [P] [US1] Tests for FR-001, FR-003 to FR-009 in tests/test_plan_rules.sh, red until T003. Add 11 rows (Row rules), one per contract line, in this order: `PG1` C1 step 4 line 1 (FR-005, redo: no question, keep the line); `PG2` C1 step 4 line 2 (FR-003, program words); `PG3` C1 step 4 line 3 (FR-004, one question); `PG4` C1 step 4 line 4 (FR-006, no folder no question); `PG5` C1 step 4 line 5 (FR-003, FR-005, name form for every source, nothing written for a bad name); `PG6` C1 step 4 line 6 (FR-003, make the folder); `PG7` C2 line 1 (FR-007); `PG8` C2 line 2 (FR-008); `PG9` C2 line 3 (FR-009); `PG10` C3 (FR-005, the program line); `PG11` C4 (FR-001, commit). Owns: `tests/test_plan_rules.sh`. Test: bash tests/test_plan_rules.sh.
- [X] T003 [US1] Build FR-001, FR-003 to FR-009 in skills/st-define/SKILL.md: insert contracts/rule-text.md C1 step 4 (all 6 lines), C2, C3 and C4, each at the place the contract names. Needs T002. Test: `<RD>`.

**Checkpoint**: T001 and PG1 to PG11 green; `<RD>` green.

---

## Phase 4: User Story 2 - Plan and Inspect follow the program decisions (Priority: P1)

**Goal**: The `st-plan` agent reads the program file from the `Program:` line only, follows live `P` decisions and cites them; the `st-inspect` agent flags a line against a live `P` decision with its code; both treat `CHANGED by` lines as history and only note a missing program `decisions.md`.

**Independent Test**: T004 rows red, then green after T005; quickstart.md M4, M5, M8.

- [X] T004 [US2] Tests for FR-005, FR-006, FR-010, FR-011, FR-012 in tests/test_inspect.sh, red until T005. Add the new `phrases` block (Row rules) with 4 rows: `#83 FR-005 plan read` / `agents/st-plan.md` / C5 line; `#83 FR-005 inspect read` / `agents/st-inspect.md` / C5 line; `#83 FR-010 plan cites` / `agents/st-plan.md` / C6 line; `#83 FR-011 inspect flags` / `agents/st-inspect.md` / C7 line. Test: bash tests/test_inspect.sh.
- [X] T005 [US2] Build FR-005, FR-006, FR-010, FR-011, FR-012: in agents/st-plan.md insert contracts/rule-text.md C5 and C6; in agents/st-inspect.md insert C5 and C7, each at the place the contract names. One task for both files, because `tests/test_inspect.sh` exits 1 on any red row. Needs T004. Test: `<RD>`.

**Checkpoint**: the four `#83` rows of T004 green; `<RD>` green.

---

## Phase 5: User Story 3 - Close writes the phase report (Priority: P2)

**Goal**: For a program feature, Full Close tells the `st-close` agent to write the program report (Fast never does), and the agent writes `specs/programs/<name>/<NNN-feature>-report.md` with the five parts in order, `None` in an empty part, `<NNN>-F<n>` forward items and `## Closed forward items`; a rerun rewrites only its own report; the Close skill checks it and commits it.

**Independent Test**: T006 rows red, then green after T007; quickstart.md M3, M6, M11.

- [X] T006 [US3] Tests for FR-001, FR-006, FR-013, FR-014, FR-015, FR-018 in tests/test_inspect.sh, red until T007. Add to the T004 block, after its rows, 13 rows (Row rules): `#83 FR-013 close heading` / `agents/st-close.md` / `### 5. Program report`; `#83 FR-006 close no line` / `agents/st-close.md` / C8 line that starts `Only when` (the instruction and the `Program:` line); `#83 FR-013 close missing` / `agents/st-close.md` / C8 line that starts `If ` (bad name or missing folder); `#83 FR-018 close own report` / `agents/st-close.md` / C8 line that starts `Write `; `#83 FR-013 close parts` / `agents/st-close.md` / C8 line that starts `Its parts`; `#83 FR-014 close IDs` / `agents/st-close.md` / C8 line that starts `Each forward item`; `#83 FR-015 close closed items` / `agents/st-close.md` / C8 line that starts `An open forward item`; `#83 FR-013 close release` / `agents/st-close.md` / C8 line that starts `Release status`; `#83 FR-013 close report` / `agents/st-close.md` / C8 `## Report` line; `#83 FR-013 skill passes` / `skills/st-close/SKILL.md` / C9 step 2 line; `#83 FR-013 skill verify` / `skills/st-close/SKILL.md` / C9 step 3 line 1; `#83 FR-013 skill none` / `skills/st-close/SKILL.md` / C9 step 3 line 2; `#83 FR-001 skill commit` / `skills/st-close/SKILL.md` / C9 step 8 line. Needs T005 (same test file, and its block). Test: bash tests/test_inspect.sh.
- [X] T007 [US3] Build FR-001, FR-006, FR-013, FR-014, FR-015, FR-018: in agents/st-close.md insert contracts/rule-text.md C8 (step 5 with its heading and a blank line around it, and the `## Report` line); in skills/st-close/SKILL.md insert C9 (step 2, both lines of step 3, and step 8). Do not edit `skills/st-fast/SKILL.md`. One task for both files, because `tests/test_inspect.sh` exits 1 on any red row. Needs T006. Test: `<RD>`.

**Checkpoint**: every `#83` row green; `<RD>` green.

---

## Phase 6: User Story 4 - Define shows the open forward items (Priority: P2)

**Goal**: At Define of a program feature, before the first grill question, the lane shows the live `P` decisions and each forward item that no report closed, with its ID and report, or says there are none.

**Independent Test**: T008 rows red, then green after T009; quickstart.md M7.

- [X] T008 [US4] Tests for FR-016 (and FR-012 at Define) in tests/test_plan_rules.sh, red until T009. Add 4 rows (Row rules) after `PG11`: `PG12` C1 step 5 line 1; `PG13` C1 step 5 line 2 (live decisions, history not shown); `PG14` C1 step 5 line 3 (open items, unknown closed ID); `PG15` C1 step 5 line 4 (no open items). Needs T002 (same file). Test: bash tests/test_plan_rules.sh.
- [X] T009 [US4] Build FR-016 in skills/st-define/SKILL.md: insert contracts/rule-text.md C1 step 5 (all 4 lines) right after the last line of step 4. Needs T003 and T008. Test: `<RD>`.

**Checkpoint**: PG1 to PG15 green; `<RD>` green.

---

## Phase 7: Polish & Cross-Cutting Concerns

- [X] T010 Negative controls N1 to N8, quickstart.md section 2. N1 to N7 together in one scratch copy (`c=$(mktemp -d) && git archive HEAD | tar -x -C "$c"`): make all seven breaks with the Edit tool in the copy, then run `bash "$c/tests/test_plan_rules.sh"` and `bash "$c/tests/test_inspect.sh"` once each; each suite prints one line per row. N8 alone in a second fresh copy. Never break the repo. The copy has no git data, so the `git grep` row `old names gone` in `tests/test_inspect.sh` fails there; it is not a control, and no N break touches it. Record each of the 8 `FAIL` lines in the task report. A row with no `FAIL` line goes back to the test task of its story (N8 to T001). Needs T009. Test: bash "$c/tests/test_plan_rules.sh"; bash "$c/tests/test_inspect.sh" on the N1 to N7 copy, and python3 "$c/tests/test_phase_hook.py" on the N8 copy.
- [X] T011 Readers green and only the planned test files changed (FR-006, SC-004), quickstart.md section 3. Needs T009. Test: `<RD>` && [ "$(git diff --name-only f5f980d -- tests/ | tr '\n' ' ')" = "tests/test_inspect.sh tests/test_phase_hook.py tests/test_plan_rules.sh " ].
- [ ] T012 Operator check, quickstart.md section 4: run M1 to M11 by hand in a scratch project (SC-001, SC-002, SC-003, SC-004). It gates the first release: the merge of the #83 PR into main. Needs T011. Test: quickstart.md section 4, by hand.

---

## Dependencies & Execution Order

- Phases 1 and 2 are empty.
- The stories run one after another, in this order: US1, US2, US3, US4, then Polish. One worker builds them, and each build task runs `<RD>`, which covers both phrase test files: a story run at the same time would show its red rows in the other story's checkpoint.
- US1 and US2 share no file, but they still run in order for the reason above. US4 shares `skills/st-define/SKILL.md` and `tests/test_plan_rules.sh` with US1, and its C1 step 5 goes after step 4. US3 shares `tests/test_inspect.sh` with US2 and adds to its block.
- Inside US1, T001 and T002 are `[P]`: different files, and neither needs the other.
- In each story the test task runs first and shows its red rows, then the build task makes them green. T001 is a guard that is green at once (FR-002 needs no build).
- No `[lock]` task: `tests/test_phase_hook.py` works in `tempfile.TemporaryDirectory()`, and the phrase tests only read files.
- FR-017 (one feature, one PR) has no task: this branch and its one PR meet it (plan.md).

## Parallel Example

```text
Phase 3: T001 (tests/test_phase_hook.py) and T002 (tests/test_plan_rules.sh) at once, then T003.
Then in order: T004 -> T005 -> T006 -> T007 -> T008 -> T009 -> T010, T011 -> T012
```

## Implementation Strategy

1. MVP: US1. A program can be started, its decisions kept, and the spec carries the `Program:` line.
2. US2 next, after US1: phase plans can no longer break a program decision with no warning.
3. US3 and US4 carry work from one phase to the next. All four ship in one PR (FR-017).
4. Polish proves, with N1 to N8, that one row per contract area can fail, that the readers stay green, and then the operator runs M1 to M11 before the merge.
