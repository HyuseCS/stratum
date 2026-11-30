---

description: "Task list for 024 app design files"
---

# Tasks: app design files

**Input**: Design documents from `specs/024-app-design-files/`

**Prerequisites**: plan.md, spec.md, research.md, contracts/, quickstart.md

**Tests**: Every FR has a test task that can fail, before the task that builds it. Text changes are pinned by phrase rows and one check in `tests/test_design_lane.sh`; script changes by cases in `tests/test_figcraft.sh`.

**Organization**: US1, US4 and US5 are all text in `skills/st-design/design-tool.md`, pinned in `tests/test_design_lane.sh`, so one phase does them together: one test task writes the failing rows of all three, one task writes the final text (Codex plan review, advisor.md). US2 shares no file with that phase, so the two run at the same time. US3 is a set of checks in the Polish phase.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: none in this feature: each phase's tasks share a file or need the task before them
- **[lock]**: none: each figcraft case has its own port and run folder, and the phrase test only reads files
- **[screen: <mode>]**: none: the feature makes no page or view
- A task with an operator check as a gate names its action (the first release); quickstart.md carries the same gate

Decisions used: D59 to D62 in decisions.md, and D1 in plan.md (A: the skill makes the app's design folder before Start).

---

## Phase 1: User Stories 1, 4 and 5 - the lane uses each app's saved design (Priority: P1, P2, P3) 🎯 MVP

**Goal**: The lane picks the screen's saved design, asks when it cannot tell the app, and every step uses that file; the `[P]` rule follows it (FR-004 to FR-010).

**Independent Test**: `bash tests/test_design_lane.sh` is green with every `AD-` row and the `AD-FR-007 one fixed path` check; quickstart.md section 2 steps 1 to 3 and 5.

- [ ] T001 [US1] [US4] [US5] Write the failing rows in `tests/test_design_lane.sh` (contracts/design-text.md 4a to 4e): replace the rows at lines 159, 161, 163, 167, 168, 170, 186 and 194 with the new phrases under the same names (4a); add one `phrases` block after the 011 rows with the `AD-` rows of 4b, 4d and 4e; add the check `AD-FR-007 one fixed path` of 4c next to the other checks. Expected red before T002 and T003: `C-FR-007 design-tool.md`, `C-FR-009 design-tool.md`, `C-FR-010 design-tool.md`, `C-FR-012 design-tool.md`, `C-FR-007 agent`, `C-FR-011 SKILL.md`, every `AD-` row and `AD-FR-007 one fixed path`. Every other row stays green. Test: bash tests/test_design_lane.sh.
- [ ] T002 [US1] [US4] [US5] Edit `skills/st-design/design-tool.md` to the final text of contracts/design-text.md 1a to 1f: the new Saved design line of 1a, with its last sentence ``Make `<dir>` with `mkdir -p` before Start.`` (D1); the Start lines of 1b; the Draw lines of 1c; the Save line of 1d; the Read lines of 1e; the Files line of 1f. Keep the line breaks of the contract. No `figcraft` word goes into another file. Then every row of `tests/test_design_lane.sh` for `design-tool.md` and `AD-FR-007 one fixed path` are green. Negative control: put `design/app.figcraft` back on the Save line and `AD-FR-007 one fixed path` goes red. Test: bash tests/test_design_lane.sh.
- [ ] T003 [US1] Edit `skills/st-design/SKILL.md` (contracts/design-text.md 2: section 6 line 108 setup stops, section 6 step 2, section 4 step 1 lines 73 and 74) and `agents/st-design.md` (contracts/design-text.md 3: Inputs line 20, the last Never line). `C-FR-014 one place` stays green: neither file gets the word `figcraft`. Then every row of `tests/test_design_lane.sh` is green. Test: bash tests/test_design_lane.sh.

**Checkpoint**: The lane text is whole: a screen of an app or of the root, the app question, and the `[P]` rule.

---

## Phase 2: User Story 2 - FigCraft can write into every design folder (Priority: P1)

**Goal**: Start gives one write root for each design folder and asks for a restart when one is missing, and gives no write root through a link (FR-001, FR-002, FR-003, FR-011, FR-012).

**Independent Test**: `bash tests/test_figcraft.sh` is green with F13 to F18.

- [ ] T004 [US2] Write the failing cases in `tests/test_figcraft.sh` (contracts/figcraft-start.md, Test cases): the `F1 record: one line` check after F1's checks, F16 right after F3, F13, F14 and F15 as a new case after F12, then F17 (linked app design folders) and F18 (linked root `design/`) as new cases (FR-012). Add lines only: no line of F1 to F12 changes, and `started()` does not change. Expected red before T005: `F13 args`, `F13 record`, `F15`, `F16`, `F17 args`, `F17 record` and `F18`. `F1 record: one line`, F13's exit line, F14, F17's exit line and second Start, and every old case stay green. Test: bash tests/test_figcraft.sh.
- [ ] T005 [US2] Change `start` in `scripts/st-figcraft.sh` as contracts/figcraft-start.md, Behavior, says: after `mkdir` (line 62), the root link check (exit 1 when `<proj>/design` is linked) and the roots, skipping each linked app design folder by the real-path compare (FR-012); the record compare in the `figcraft` branch (lines 64 to 70) after the project check; the launch at line 74 with one `--automation-write-root` per root; and the record write at line 76. Bash builtins only. Run the seven negative controls of the contract, one at a time, and see each named case go red, then undo each. Test: bash tests/test_figcraft.sh.

**Checkpoint**: FigCraft can save into each app's design folder.

---

## Phase 3: Polish, and User Story 3 - a project with one design file works as before (Priority: P1)

- [ ] T006 [US3] Bring `specs/011-custom-design-mode/contracts/custom-mode.md` in line with the built text (plan.md P-5, research.md R7): section 1 (line 34 brief, line 52 setup stops, step 2), section 2 (the design-tool.md block, copied from the built file), section 3 (lines 187 and 200), section 4 (start steps 2, 4 and 6 from contracts/figcraft-start.md), section 8 (lines 329 and 330: `<file>`, never `<dir>/.read/`), section 9 (the 8 replaced rows) and section 10 (the F1 record line and F13 to F18). Then check SC-002 (FR-003): `git diff "$(git merge-base main HEAD)" -- tests/test_figcraft.sh | grep -c '^-[^-]'` prints `0`; `F1 args`, `F2 same project` and `F3 another project` print `ok` with their old names; the `AD-FR-004 design-tool.md` rows (the root rule) are green. A red line sends the fix back to T002 or T005. Last, every phrase row of section 9 is a line of `tests/test_design_lane.sh`, and `git status --short` shows only the files of plan.md, Source Code, and this feature folder. Test: bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh.
- [ ] T007 Live two-app run, quickstart.md section 2, by the operator: an operator check that gates the first release (the version bump after the merge). Write the result of each step under `## Live run (T007)` in `specs/024-app-design-files/research.md`. Test: bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh.

---

## Dependencies & Execution Order

### Phase Dependencies

- No Setup or Foundational phase: every change edits a file that exists.
- Phase 1 (US1, US4, US5) and Phase 2 (US2) share no file. They run at the same time.
- Phase 3 needs Phases 1 and 2. T007 needs T006 and a merged build.

### User Story Dependencies

- US1, US4 and US5 share `skills/st-design/design-tool.md` and `tests/test_design_lane.sh`, so one task pair builds them together.
- US2: no shared file with them, runs at the same time.
- US3: checks only, in T006, after US1 and US2.

### Within Each Phase

- The test task first, red as named, then the build task, green.

### Parallel Example

```text
Lane A: T001 -> T002 -> T003
Lane B: T004 -> T005
Join:   T006 -> T007
```

## FR to task map

| FR | Test task | Build task |
|----|-----------|------------|
| FR-001 | T004 (F13 args), T001 (`AD-FR-001`) | T005, T002 |
| FR-002 | T004 (F15, F16), T001 (`AD-FR-002`) | T005, T002 |
| FR-003 | T004 (F1 args unchanged, F1 record: one line), T006 (SC-002 diff check) | T005 |
| FR-004 | T001 (`AD-FR-004`) | T002 |
| FR-005 | T001 (`AD-FR-005`) | T002 |
| FR-006 | T001 (`AD-FR-006`) | T002, T003 |
| FR-007 | T001 (`AD-FR-007`, one fixed path, C-FR-009, C-FR-010) | T002, T003 |
| FR-008 | T001 (`AD-FR-008`, C-FR-009 import, C-FR-012) | T002 |
| FR-009 | T001 (`AD-FR-009`) | T002 |
| FR-010 | T001 (`AD-FR-010`) | T002 |
| FR-011 | T004 (F13 args: no root outside a design folder, no `apps/lib/design` made), T001 (`C-FR-007 agent`) | T005, T003 |
| FR-012 | T004 (F17 args, record and second Start; F18) | T005 |

## Implementation Strategy

MVP: Phases 1 and 2 together. Then a screen of an app saves into its own saved design, the lane
asks when the app is unclear, and FigCraft can write there. Phase 3 syncs the 011 contract, checks
SC-002, and runs the live check.
