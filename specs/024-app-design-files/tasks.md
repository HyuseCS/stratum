---

description: "Task list for 024 app design files"
---

# Tasks: app design files

**Input**: Design documents from `specs/024-app-design-files/`

**Prerequisites**: plan.md, spec.md, research.md, contracts/, quickstart.md

**Tests**: Every FR has a test task that can fail, in Phase 1, before the task that builds it in Phase 2. Text changes are pinned by phrase rows (`tests/test_design_lane.sh`, `tests/test_update_rules.sh`); script changes by cases (`tests/test_figcraft.sh`, `tests/test_st_update.sh`). No new test file.

**Organization**: The build runs in waves by file (Inspect F11): Phase 1 writes every failing test, one `[P]` task per test file; Phase 2 builds, one `[P]` task per file group; Phase 3 syncs the old contract and runs the live checks. Story labels name the stories each task serves.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: shares no file with another task of its phase and needs no other task of its phase; ends with `Owns:`
- **[lock]**: none: each figcraft case has its own port and run folder, each st-update case its own temp folder, and the phrase tests only read files
- **[screen: <mode>]**: none: the feature makes no page or view
- A task with an operator check as a gate names its action (the first release); quickstart.md carries the same gate

Decisions used: D59 to D62 in decisions.md, D1 in plan.md (A: the skill makes the app's design folder before Start). D2 = A (the migration skips an app that has its own saved design) and D3 = A (the Install line stays at v0.16.0) in plan.md. No open decisions.

A `[P]` task that runs a phrase test sees `FAIL` on rows that another `[P]` task of the same phase still owns. Each task checks its own rows; the phase is done when the whole test is green.

---

## Phase 1: Failing tests (US1 to US7)

**Purpose**: Every test that can fail, before any build. All four tasks run at the same time.

- [X] T001 [P] [US1] [US4] [US5] Write the failing rows in `tests/test_design_lane.sh` (contracts/design-text.md 4a to 4e): replace the rows at lines 159, 161, 163, 167, 168, 170, 186 and 194 with the new phrases under the same names (4a); add one `phrases` block after the 011 rows with the `AD-` rows of 4b, 4d and 4e (the `AD-FR-004` row of the "names an app" definition and the two `AD-FR-012` link-check rows included); add the check `AD-FR-007 one fixed path` of 4c next to the other checks. Expected red before Phase 2: `C-FR-007 design-tool.md`, `C-FR-009 design-tool.md`, `C-FR-010 design-tool.md`, `C-FR-012 design-tool.md`, `C-FR-007 agent`, `C-FR-011 SKILL.md`, every `AD-` row and `AD-FR-007 one fixed path`. Every other row stays green. Owns: `tests/test_design_lane.sh`. Test: bash tests/test_design_lane.sh.
- [X] T002 [P] [US2] [US3] Write the failing cases in `tests/test_figcraft.sh` (contracts/figcraft-start.md, Test cases): the `F1 record: one line` check after F1's checks, F16 right after F3, F13 (with `apps/a[1]/design`), F14 and F15 as a new case after F12, then F17 (linked app design folders) and F18 (linked root `design/`). Add lines only: no line of F1 to F12 changes, and `started()` does not change. Expected red before T007: `F13 args`, `F13 record`, `F15`, `F16`, `F17 args`, `F17 record` and `F18`. `F1 record: one line`, F13's exit line, F14, F17's second Start and every old case stay green. F14 turns red only under its negative control in T007 (the unquoted match). Owns: `tests/test_figcraft.sh`. Test: bash tests/test_figcraft.sh.
- [X] T003 [P] [US6] [US7] Add to `tests/test_update_rules.sh` the step-scoped helper and the new `id|file|start|end|phrase` block of contracts/update-text.md section 4, with rows `OQ1`, `FV1`, `FV2`, `DM1` to `DM13`, `SY1` and `SY2` (lesson L3, Inspect F17). Each row greps only its step's range: step 1 for `OQ1`, `FV1`, `FV2`, `DM1`, `DM2`; the `Never:` line up to `## Design migration` for `DM3`; the Design migration section for `DM4` to `DM12`; st-sync step 4 for `SY1`, `SY2`; the whole README for `DM13`. `DM4`, `DM6` and `DM8` pin the `moves` preview, the one-time rule (no question when no page moves) and "a no asks again". Existing rows do not change. Negative control: move the `FV1` sentence into step 8 of a copy of the skill and `FV1` goes red. Expected red before T009: every new row. Owns: `tests/test_update_rules.sh`. Test: bash tests/test_update_rules.sh.
- [ ] T004 [P] [US6] [US7] Write the failing cases of contracts/update-text.md section 5 at the end of `tests/test_st_update.sh`, before `exit "$fail"`, in the contract's order: DM-a, DM-b, DM-d, DM-e, DM-f, DM-c, then FV-a to FV-e with the one fake `figcraft-cli`, then the `moves` cases MV-a to MV-h on the `$tmp/mv` fixture with the fake `info` output (one app, two apps, unclear page, page in two apps, quoted name, app with a saved design, failed `info`, usage). Existing cases do not change. Expected red before T008: DM-a's `new` row, DM-d (the run after a migration: one check that needs the `new` row before and no row after), DM-e's `new` row, FV-a's and FV-d's `outdated` rows, FV-b's `current` rows, and MV-a to MV-h (no `moves` subcommand yet: exit 2 with the old usage line). DM-b, DM-c, DM-f, FV-c, FV-e and every old case stay green. Owns: `tests/test_st_update.sh`. Test: bash tests/test_st_update.sh.

**Checkpoint**: every named row and case is red, every other one is green.

---

## Phase 2: Builds (US1 to US7)

**Purpose**: One task per file group, all at the same time.

- [X] T005 [P] [US1] [US4] [US5] Edit `skills/st-design/design-tool.md` to the text of contracts/design-text.md 1a to 1f: the new Saved design line of 1a, with the "names an app" sentence, the link check, and the last sentence ``Make `<dir>` with `mkdir -p` before Start.`` (D1); the Start lines of 1b; the Draw lines of 1c; the Save line of 1d; the seven Read lines of 1e; the Files line of 1f. Keep the line breaks of the contract. No `figcraft` word goes into another file. Then every row of `tests/test_design_lane.sh` for `design-tool.md` and `AD-FR-007 one fixed path` are green. Negative control: put `design/app.figcraft` back on the Save line and `AD-FR-007 one fixed path` goes red. Owns: `skills/st-design/design-tool.md`. Test: bash tests/test_design_lane.sh.
- [X] T006 [P] [US1] Edit `skills/st-design/SKILL.md` (contracts/design-text.md 2: section 6 line 108 setup stops; section 6 step 2 at line 115; section 4 step 1 lines 72 to 74, where line 72 keeps its text) and `agents/st-design.md` (contracts/design-text.md 3: Inputs line 20, the last Never line). `C-FR-014 one place` stays green: neither file gets the word `figcraft`. Then the `SKILL.md` and `agent` rows of `tests/test_design_lane.sh` are green. Owns: `skills/st-design/SKILL.md`, `agents/st-design.md`. Test: bash tests/test_design_lane.sh.
- [X] T007 [P] [US2] [US3] Change `start` in `scripts/st-figcraft.sh` as contracts/figcraft-start.md, Behavior, says: after `mkdir` (line 62), the root link check (exit 1 when `<proj>/design` is linked) and the roots, skipping each linked app design folder by the real-path compare (FR-012); the record compare in the `figcraft` branch (lines 64 to 70) after the project check, with the root quoted in the match; the launch at line 74 with one `--automation-write-root` per root; and the record write at line 76. Bash builtins only. Run the eight negative controls of the contract, one at a time, and see each named case go red, then undo each. Owns: `scripts/st-figcraft.sh`. Test: bash tests/test_figcraft.sh.
- [ ] T008 [P] [US6] [US7] Add the `design-move` and `figcraft-app` rows to the audit of `scripts/st-update.sh`, and the read-only `moves <checkout>` subcommand with its usage line (contracts/update-text.md section 1). `moves` reads `cli info` once, walks each app's paths once with `os.walk` (no `find` per page), and prints the `move` and `stay` lines. `items`, `plugin` and `fix` do not change. The `design-move` row needs a root file that is not empty (Inspect F21). New code uses only Python modules and programs the script already uses. Run the ten negative controls of contracts/update-text.md section 5, one at a time, then undo each. Owns: `scripts/st-update.sh`. Test: bash tests/test_st_update.sh && bash tests/test_update_items.sh.
- [X] T009 [P] [US6] [US7] Edit `skills/st-update/SKILL.md` (contracts/update-text.md section 2: the four own-question lines in step 1 after `Exit 1: show the line and stop.`, the line after `Never:`, and the new `## Design migration` section at the end; steps 2 to 8 do not change) and `skills/st-sync/SKILL.md` (section 3: two lines at the end of step 4; no step number moves, so row S6 of `tests/test_test_scope.sh` and `skills/st-design/engine.md:5` stay true, Inspect F14), and add the upgrade line of section 3b to `README.md` as a line of its own right after line 112 (`In the Full lane, a task that makes a new screen goes to the Design lane ...`), the end of the Design lane paragraph (Inspect F1, F23). Owns: `skills/st-update/SKILL.md`, `skills/st-sync/SKILL.md`, `README.md`. Test: bash tests/test_update_rules.sh && bash tests/test_design_lane.sh && bash tests/test_test_scope.sh && bash tests/test_lane_steps.sh.

**Checkpoint**: `bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh` and `bash tests/test_st_update.sh && bash tests/test_update_rules.sh` are green.

---

## Phase 3: Polish, and US3 checks

- [ ] T010 [US3] Bring `specs/011-custom-design-mode/contracts/custom-mode.md` in line with the built text (plan.md P-5, research.md R7): section 1 (line 34 brief, line 52 setup stops, step 2), section 2 (the design-tool.md block, copied from the built file), section 3 (lines 187 and 200), section 4 (start steps 2, 4 and 6 from contracts/figcraft-start.md), section 8 (lines 329 and 330: `<file>`, never `<dir>/.read/`), section 9 (the 8 replaced rows) and section 10 (the F1 record line and F13 to F18). Commit it alone as `docs(011): ...`, apart from the `feat` commits (Inspect F7). Then check SC-002 (FR-003): `git diff "$(git merge-base main HEAD)" -- tests/test_figcraft.sh | grep -c '^-[^-]'` prints `0`; `F1 args`, `F2 same project` and `F3 another project` print `ok` with their old names; the `AD-FR-004 design-tool.md` rows (the root rule) are green. A red line sends the fix back to T005 or T007. Last, every phrase row of section 9 is a line of `tests/test_design_lane.sh`, and `git status --short` shows only the files of plan.md, Source Code, and this feature folder. Test: bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh.
- [ ] T011 Live runs, quickstart.md sections 2 to 4, by the operator: an operator check that gates the first release (the version bump after the merge). Not run in it, by name: the FR-009 commit with `git rm` (quickstart.md section 2, "Not run here"). Write the result of each step under `## Live run (T011)` in `specs/024-app-design-files/research.md`. Test: bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh.

---

## Dependencies & Execution Order

### Phase Dependencies

- No Setup or Foundational phase: every change edits a file that exists.
- Phase 1: T001 to T004 at the same time.
- Phase 2 needs Phase 1. T005 to T009 at the same time.
- Phase 3 needs Phase 2. T011 needs T010 and a merged build.

### User Story Dependencies

- US1, US4 and US5 share `skills/st-design/design-tool.md` and `tests/test_design_lane.sh`, so one task per phase serves them together (T001, T005).
- US2 and US3 share `scripts/st-figcraft.sh` and `tests/test_figcraft.sh` (T002, T007).
- US6 and US7 share `scripts/st-update.sh`, `skills/st-update/SKILL.md` and their tests (T003, T004, T008, T009).
- The three groups share no file.

### Parallel Example

```text
Wave 1: T001 | T002 | T003 | T004
Wave 2: T005 | T006 | T007 | T008 | T009
Then:   T010 -> T011
```

## FR to task map

| FR | Test task | Build task |
|----|-----------|------------|
| FR-001 | T002 (F13 args), T001 (`AD-FR-001`) | T007, T005 |
| FR-002 | T002 (F15, F16), T001 (`AD-FR-002`) | T007, T005 |
| FR-003 | T002 (F1 args unchanged, F1 record: one line), T010 (SC-002 diff check) | T007 |
| FR-004 | T001 (`AD-FR-004`) | T005 |
| FR-005 | T001 (`AD-FR-005`) | T005 |
| FR-006 | T001 (`AD-FR-006`) | T005, T006 |
| FR-007 | T001 (`AD-FR-007`, one fixed path, C-FR-009, C-FR-010) | T005, T006 |
| FR-008 | T001 (`AD-FR-008`, C-FR-009 import, C-FR-012) | T005 |
| FR-009 | T001 (`AD-FR-009`) | T005 |
| FR-010 | T001 (`AD-FR-010`) | T005 |
| FR-011 | T002 (F13 args: no root outside a design folder, no `apps/lib/design` made), T001 (`C-FR-007 agent`) | T007, T006 |
| FR-012 | T002 (F17, F18), T001 (`AD-FR-012`) | T007, T005 |
| FR-013 | T004 (DM-a to DM-f, DM-d: no row on the run after a migration; MV-a to MV-h: the per-app groups), T003 (OQ1, DM1, DM2, DM4 to DM8) | T008, T009 |
| FR-014 | T004 (MV-f: no page into an app with a saved design), T003 (DM3, DM9 to DM12) | T008, T009 |
| FR-015 | T004 (FV-a to FV-e), T003 (OQ1, FV1, FV2) | T008, T009 |
| FR-016 | T003 (SY1, SY2) | T009 |

Inspect F1 (README line): T003 (DM13), T009.

## Implementation Strategy

MVP: the US1 to US3 tasks (T001, T002, T005, T006, T007). Then a screen of an app saves into its
own saved design and FigCraft can write there. The US6 and US7 tasks run in the same waves and
add the migration and the version row.
