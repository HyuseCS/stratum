---

description: "Task list for 025 UI skills swap"
---

# Tasks: UI skills swap

**Input**: Design documents from `specs/025-ui-skills-swap/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/phrases.md, quickstart.md

**Tests**: The spec asks for pins that can fail (FR-013, SC-003). Every FR has a test task before the task that builds it. Exact strings and check ids (V, UI, DL, R, G, S, P, U, H) are in contracts/phrases.md.

**Organization**: Grouped by user story. US1, US2 and US3 write the same step 5 lines, so one test task and one build task serve all three. US4 is built in the Foundational phase, because the vendored copy must not land without its license, lock entry and notices row; its `st-sync` dry run is an orchestrator check at the Phase 3 checkpoint. The harness model is built once, in T005, so `docs/harness/README.md` is exported once.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: Can run in parallel: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[lock]**: none in this feature: no test uses a shared fixed path or port (research.md R6)
- **[screen: <mode>]**: none in this feature: it makes no page or view
- **[US1] [US2] [US3]**: a task that serves more than one story carries each label
- A task with an operator check as a gate names its action (the first release); quickstart.md carries the same gate

Decisions used: D63 to D73 in decisions.md. D68: copy with `cp`, change lines with the Edit tool, prove the bytes with a diff; the same holds for the generated atlas files. D69: rules only (UI3). D70: `st-status` names `emil@emilkowalski`. D71: no change to `tests/test_test_scope.sh`. D72: the four model-invocable forks end `description:` with "Load it only when a Stratum agent step says to or the user names it." D73: `st-mobile-native` loads only for web screen files.

`<scratch>` is the build session's scratchpad folder. T001 makes `<scratch>/emilskills`; T004, the Phase 3 checkpoint and T015 use the same path. Files in the repo are written with the Write or Edit tool, except the `cp` copies of D68 and the generators (`npx -y likec4@1.60.0 export markdown`, the README atlas build line).

The feature test command is `bash tests/test_screen_rules.sh && bash tests/test_harness_model.sh && bash tests/test_test_scope.sh`. Each task's `Test:` line also names every other test that greps a file the task changes (research.md R6). Every test a task names is green when the task ends, except test tasks, which end red.

## Phase 1: Setup

**Purpose**: The upstream text at the pin, outside the repo.

- [ ] T001 Clone the upstream into the scratchpad and check the pin (D66, D68): `git clone -q https://github.com/emilkowalski/skills <scratch>/emilskills`, then `git -C <scratch>/emilskills checkout -q cdc447ac47ade70daa931b5134a56f9ba0b26e95`. Report the clone path. No file in the repo changes. Test: test "$(git -C <scratch>/emilskills rev-parse HEAD)" = cdc447ac47ade70daa931b5134a56f9ba0b26e95.

---

## Phase 2: Foundational - failing tests

**Purpose**: The pins for the vendored copy and the harness model, red before the copy.

- [ ] T002 [P] Write the failing vendoring and model pins in `tests/test_screen_rules.sh` (FR-001, FR-008, FR-009, FR-010, FR-012, FR-016), as contracts/phrases.md says. Vendoring: V1 (five `skills/st-<s>/SKILL.md`, line 2 exactly `name: st-<s>`), V2 (`skills/st-break-ui/CATALOG.md`, `skills/st-animate-expo/RECIPES.md`), V3 (`disable-model-invocation: true` in `skills/st-pick-ui-library/SKILL.md`), V4 (the `emilkowalski-skills` entry of `vendor.lock`: `repo` `emilkowalski/skills`, `ref` `main`, `commit` `cdc447ac47ade70daa931b5134a56f9ba0b26e95`, `license` `MIT`, `path` exactly `["skills/emil-design-eng", "skills/mobile-native", "skills/break-ui", "skills/pick-ui-library", "skills/animate-expo"]`, read with `python3 -I` and `json` as `lock()` in `tests/test_design_lane.sh:18-24` does), V5 (`licenses/emilkowalski-skills.MIT.txt` line 1 `MIT License`, a line `Copyright (c) 2026 Emil Kowalski`), V6 (N1 and N2 in `THIRD_PARTY_NOTICES.md`), V7 (`st-ui-ux` stays: folder, lock key `ui-ux-pro-max`, `licenses/ui-ux-pro-max.MIT.txt`, the V7a row), V8 (D72: line 3 of the four model-invocable forks starts with V8a, `description: Load it only when a Stratum agent step says to or the user names it. `; line 3 of `skills/st-pick-ui-library/SKILL.md` does not hold the sentence). Model: H1 `docs/harness/model/agents.c4` (each of the seven M2 lines, and the old line `agents.st-build -[starts]-> skills.st-ui-ux 'screen task to build'` gone), H2 `docs/harness/model/data.c4` (both M3 summaries). Name each check `<id> <file or word>`. Add the `ONLY` filter of contracts/phrases.md to `check()`: with `ONLY` set, run only checks whose name matches `^(<ONLY>) `, and at the end print `FAIL no check matches <ONLY>` and fail when none ran. Keep every existing check as it is. Expected red: V1 to V6, V8, H1, H2; V7 ok. Negative controls: `ONLY=ZZ bash tests/test_screen_rules.sh` fails with `FAIL no check matches ZZ`; in a copy (`ST_ROOT`), `rm` `licenses/ui-ux-pro-max.MIT.txt` and V7 goes red. Owns: `tests/test_screen_rules.sh`. Test: bash tests/test_screen_rules.sh.
- [ ] T003 [P] Write the failing model list check (FR-012): in `tests/test_harness_model.sh:128` add `"st-emil-design-eng", "st-mobile-native", "st-break-ui", "st-pick-ui-library", "st-animate-expo"` to `VENDORED` after `"st-hallmark"`; in `c_vendored` (`:278-286`) add one loop that calls `fail(f"{p} has no element")` for each path in `want` that no element has, before `done(...)`. In `specs/013-harness-diagram/data-model.md`, change `on the 11 vendored skills` (line 19) to `on the 16 vendored skills`, and set the row at line 170 to `skills-vendored.c4` (16, all `#vendored`) with `skills.st-emil-design-eng`, `skills.st-mobile-native`, `skills.st-break-ui`, `skills.st-pick-ui-library`, `skills.st-animate-expo` after `skills.st-hallmark` (the comment at `tests/test_harness_model.sh:127` asks to edit both). Expected red: five `FAIL vendored: skills/st-<s> has no element` lines. Owns: `tests/test_harness_model.sh`, `specs/013-harness-diagram/data-model.md`. Test: bash tests/test_harness_model.sh vendored.

**Checkpoint**: V1 to V6, V8, H1, H2 and `vendored` are red, for the right reason.

---

## Phase 3: Foundational - the vendored copy and the model (also builds US4)

**Purpose**: Five forks with their license, lock entry, notices row and README row, and the whole harness model change. Blocks all stories.

- [ ] T004 Vendor the five skills (FR-001, FR-008, FR-009, FR-010, FR-016; D64, D66, D67, D68, D72). With `cp` from `<scratch>/emilskills`: `skills/emil-design-eng/SKILL.md` to `skills/st-emil-design-eng/SKILL.md`, `skills/mobile-native/SKILL.md` to `skills/st-mobile-native/SKILL.md`, `skills/break-ui/SKILL.md` and `CATALOG.md` to `skills/st-break-ui/`, `skills/pick-ui-library/SKILL.md` to `skills/st-pick-ui-library/SKILL.md`, `skills/animate-expo/SKILL.md` and `RECIPES.md` to `skills/st-animate-expo/`, and `LICENSE` to `licenses/emilkowalski-skills.MIT.txt` (make each new folder with `mkdir -p`). With the Edit tool: change line 2 of each of the five `SKILL.md` to `name: st-<s>`; in line 3 of `skills/st-emil-design-eng/SKILL.md`, `skills/st-mobile-native/SKILL.md`, `skills/st-break-ui/SKILL.md` and `skills/st-animate-expo/SKILL.md`, insert `Load it only when a Stratum agent step says to or the user names it. ` (with one trailing space) right after `description: `, before the upstream text, so the line starts with V8a (D72); change nothing else in the forks. With the Edit tool: add the `emilkowalski-skills` entry to `vendor.lock` after `claude-powerline`, before `synced`, with the fields of data-model.md "`vendor.lock` entry" (`synced` does not change, the file stays valid JSON); add N1 after the `hallmark` row and N2 after the `hallmark` item in `THIRD_PARTY_NOTICES.md`; add R1 after the `st-ui-ux` row of the skills table in `README.md` (the "README skills" checks of `tests/test_inspect.sh:112` and `tests/test_no_frontend_design.sh:12` need every skill folder in a README row). Do not touch `skills/st-ui-ux`, its lock entry, its license or its notices row (D63). Then run quickstart.md section 2: it must print `same`, `name`, `desc` and `files` for all five, `same-catalog`, `same-recipes`, `same-license`, and no `DIFF`, `BADNAME`, `BADDESC` or `FILES` line. `tests/test_harness_model.sh` coverage, atlas and vendored, and H1 and H2, stay red until T005. Test: ONLY='V[1-8]' bash tests/test_screen_rules.sh && bash tests/test_test_scope.sh && bash tests/test_inspect.sh && bash tests/test_no_frontend_design.sh && bash tests/test_design_lane.sh && bash tests/test_triage_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_on_demand.sh && bash tests/test_advisor_rules.sh && bash tests/test_risk_rules.sh && bash tests/test_research.sh && bash tests/test_worker_rules.sh && bash tests/test_update_rules.sh && python3 tests/test_model_hook.py && python3 tests/test_phase_hook.py && bash tests/test_harness_model.sh readme.
- [ ] T005 Build the harness model change (FR-012): M1 in `docs/harness/model/skills-vendored.c4` (five `skill` elements after `st-hallmark`, each with `#vendored`, the M1 summary and `path 'skills/st-<s>'`); M2 in `docs/harness/model/agents.c4:117` (the seven lines in place of the old one); M3 in `docs/harness/model/data.c4` (the `design-system` and `package-json` summaries); M4 in `docs/harness/atlas/data.mjs` (`Eleven` to `Sixteen` on line 83, and both inserts on line 84). Then rebuild `docs/harness/atlas/atlas.html` and `docs/harness/atlas/SYSTEM.md` with the README build line (the line in `README.md` that starts `t=$(mktemp -d) && cp ~/.claude/skills/system-atlas`, D68), and `docs/harness/README.md` once with `npx -y likec4@1.60.0 export markdown docs/harness`. Test: ONLY='H[12]' bash tests/test_screen_rules.sh && bash tests/test_harness_model.sh.

**Checkpoint**: The forks exist, quickstart.md section 2 shows only the `name:` lines and the D72 sentences differ, and the feature test command and every test T004 and T005 name are green. Then the orchestrator runs the US4 `st-sync` dry run by hand, with no build agent (it is green from the start, so `st-build` would stop on it): quickstart.md section 4 on `<scratch>/emilskills`, with the `path` list of the new `vendor.lock` entry (FR-010, SC-004). No file changes. Check: test "$(git -C <scratch>/emilskills log --abbrev=7 --format=%h 64eb3de..cdc447ac47ade70daa931b5134a56f9ba0b26e95 -- skills/emil-design-eng skills/mobile-native skills/break-ui skills/pick-ui-library skills/animate-expo)" = 3fea8f7 && ONLY=V4 bash tests/test_screen_rules.sh. Note (Inspect F5): this proves the list half of FR-010. The port half (US4 scenario 4) rests on the N2 mapping of upstream `skills/<name>` to `skills/st-<name>`, which V6 pins; no live port runs in this feature.

---

## Phase 4: User Stories 1, 2 and 3 - step 5 (Priority: P1, P2) 🎯 MVP

**Goal**: A non-`.dart` screen task loads `st-emil-design-eng` and `st-break-ui`, reads `st-pick-ui-library` as a file when it picks a library, loads `st-animate-expo` in an Expo project, and uses the forks as rules only (US1, D69). A `.dart` screen task loads `st-ui-ux` (US2). Web screen files also load `st-mobile-native` (D73) and build to the four checks of D65 (US3).

**Independent Test**: `ONLY='DL17|UI[1-5]' bash tests/test_screen_rules.sh` and quickstart.md section 6.

- [ ] T006 [US1] [US2] [US3] Write the failing step 5 pins in `tests/test_screen_rules.sh` (FR-002 to FR-007, FR-014): set `dl17` to the DL17 string of contracts/phrases.md; add checks `UI1 agents/st-build.md`, `UI2 agents/st-build.md`, `UI3 agents/st-build.md`, `UI4 agents/st-build.md` (`grep -qF --` of each string) and `UI5 agents/st-build.md` (the UI5 string is not in the file). Expected red: DL17, UI1 to UI5. Negative control: after T007, put the old line 48 back in a copy (`ST_ROOT`) and DL17 and UI5 go red (quickstart.md section 5). Test: ONLY='DL17|UI[1-5]' bash tests/test_screen_rules.sh.
- [ ] T007 [US1] [US2] [US3] Rewrite step 5 in `agents/st-build.md:48` as the DL17 line and, under it, the UI1, UI2, UI4 and UI3 lines in that order (UI3 last, so "these skills" covers `st-mobile-native`), each indented three spaces (contracts/phrases.md, exact text). Keep step 6 and the rest of the file as they are. `st-impeccable` review at the story's end does not change (`skills/st-build/SKILL.md:59`). Test: bash tests/test_screen_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_test_scope.sh && bash tests/test_st_update.sh && bash tests/test_lock_rules.sh && bash tests/test_on_demand.sh.

**Checkpoint**: Step 5 holds DL17 and UI1 to UI4. The live proof is quickstart.md section 6, in T016.

---

## Phase 5: User Story 5 - failing doc pins (Priority: P3)

**Goal**: Every doc that names the old step 5 or the vendored list says the new rule (FR-011, FR-015, FR-017).

**Independent Test**: `bash tests/test_screen_rules.sh` after Phase 6.

- [ ] T008 [US5] Write the failing pins in `tests/test_screen_rules.sh` for contracts/phrases.md "Docs": set `dl13` to the new DL13 string; add `R2 README.md`, `R3 README.md`, `R4 README.md`, `R5 README.md` (gone), `G1 DESIGN.md` (the G1 pin), `G2 DESIGN.md`, `G3 DESIGN.md`, `G4 DESIGN.md` (gone), `S1 skills/st-status/SKILL.md`, `S2 skills/st-status/SKILL.md` and `S3 skills/st-status/SKILL.md` (D70), `P1`, `P2`, `P3` (two strings) and `P4` (gone) on `specs/010-workflow-overhaul/spec.md`, and `U1 skills/st-ui-ux/SKILL.md` and `U2 skills/st-ui-ux/SKILL.md` (gone). Expected red: every new row and DL13. Test: ONLY='DL13|R[2-5]|G[1-4]|S[1-3]|P[1-4]|U[12]' bash tests/test_screen_rules.sh.

---

## Phase 6: User Story 5 - doc builds (Priority: P3)

**Purpose**: Six edits that share no file. Each runs its own rows with `ONLY`.

- [ ] T009 [P] [US5] Replace `skills/st-build/SKILL.md:38` with the DL13 string. Owns: `skills/st-build/SKILL.md`. Test: ONLY=DL13 bash tests/test_screen_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_advisor_rules.sh && bash tests/test_lock_rules.sh && bash tests/test_risk_rules.sh && bash tests/test_verify.sh && bash tests/test_on_demand.sh && bash tests/test_state.sh && bash tests/test_worker_rules.sh.
- [ ] T010 [P] [US5] In `skills/st-status/SKILL.md` step 5, set the brace list on line 28 to S1, line 29 to S2, and on line 30 add `emil@emilkowalski` to the plugins that get the `"<key>": false` line, as S3 (D70, FR-015); rewrap the lines after it only if needed. Owns: `skills/st-status/SKILL.md`. Test: ONLY='S[1-3]' bash tests/test_screen_rules.sh && bash tests/test_inspect.sh && bash tests/test_model_files.sh && bash tests/test_design_lane.sh && bash tests/test_triage_rules.sh && bash tests/test_on_demand.sh.
- [ ] T011 [P] [US5] In `README.md` (T004's R1 row moved the lines below line 150 down by one): the `st-ui-ux` row to R2, the line that starts `If ponytail, impeccable` to R3 (the paragraph keeps its next lines), the credits line that starts `Weather, hallmark,` to R4. Keep the R1 row. Owns: `README.md`. Test: ONLY='R[2-5]' bash tests/test_screen_rules.sh && bash tests/test_advisor_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_risk_rules.sh && bash tests/test_inspect.sh && bash tests/test_harness_model.sh readme && python3 tests/test_model_hook.py && bash tests/test_research.sh && bash tests/test_no_frontend_design.sh && bash tests/test_triage_rules.sh && python3 tests/test_phase_hook.py && bash tests/test_on_demand.sh && bash tests/test_worker_rules.sh && bash tests/test_update_rules.sh.
- [ ] T012 [P] [US5] In `DESIGN.md`: line 110 to G2, D11 (lines 179 to 183 before this edit) to the G1 block, and the G3 row after the `hallmark` row of the Licenses table (line 47). Edit by text, not line number, since the G3 row moves the later lines. No migration note (D63). Owns: `DESIGN.md`. Test: ONLY='G[1-4]' bash tests/test_screen_rules.sh && bash tests/test_inspect.sh && bash tests/test_local_files.sh && bash tests/test_design_lane.sh && python3 tests/test_model_hook.py && bash tests/test_triage_rules.sh && bash tests/test_on_demand.sh && bash tests/test_worker_rules.sh.
- [ ] T013 [P] [US5] In `specs/010-workflow-overhaul/spec.md`: FR-024 (line 347) to P1, FR-025 (lines 349 to 351) to end with P2, US scenario 3 (line 186) and 4 (line 189) to P3; rewrap each paragraph's other lines only as needed. No test other than these rows greps this file (research.md R6). Owns: `specs/010-workflow-overhaul/spec.md`. Test: ONLY='P[1-4]' bash tests/test_screen_rules.sh.
- [ ] T014 [P] [US5] In `skills/st-ui-ux/SKILL.md` line 3 (`description:`), replace `Deprecated: this skill is dated and a replacement is planned.` with U1 (`Deprecated: kept only for Flutter (.dart) screen tasks in st-build step 5.`) and keep the rest of the line (FR-017). No test greps this file by name; `tests/test_triage_rules.sh`, `tests/test_lane_steps.sh` and `tests/test_on_demand.sh` scan every `skills/*/SKILL.md`, and `tests/test_test_scope.sh` skips this one. Owns: `skills/st-ui-ux/SKILL.md`. Test: ONLY='U[12]' bash tests/test_screen_rules.sh && bash tests/test_triage_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_on_demand.sh && bash tests/test_test_scope.sh.

**Checkpoint**: `bash tests/test_screen_rules.sh` is green with every row.

---

## Phase 7: Polish

- [ ] T015 Check by hand, by the orchestrator, with no build agent (green from the start), and with no edits: run the feature test command, the loop of quickstart.md section 3, quickstart.md section 2 on `<scratch>/emilskills`, and every negative control of quickstart.md section 5 in a copy (`ST_ROOT`). For SC-003, cite as evidence for the pins with no negative control in section 5 the red outputs that T002, T003, T006 and T008 showed before their build tasks. Report each result. Test: bash tests/test_screen_rules.sh && bash tests/test_harness_model.sh && bash tests/test_test_scope.sh.
- [ ] T016 Operator check by the user: quickstart.md section 6 (three scratch projects, a live `st-build` brief in each, a library-pick brief in `web/`, a plain session in `web/` that must not load the four forks, the worktree copy of Stratum loaded). Gates the first release: the merge of the `stratum-120` PR. Test: operator check, quickstart.md section 6.

---

## Dependencies & Execution Order

- Phase 1 (T001) before everything that reads `<scratch>/emilskills` (T004, the Phase 3 checkpoint, T015).
- Phase 2: T002 and T003 at the same time. Phase 3 after Phase 2: T004, then T005 (the model `path` must exist), then the US4 dry run.
- T006 and T008 edit `tests/test_screen_rules.sh` and run one after another: T006, T007, T008.
- Phase 6 after T008. T009 to T014 run at the same time. They share no file with T007.
- Phase 7 after all. T016 gates the merge.

### User Story Dependencies

- US1, US2 and US3 share `agents/st-build.md` and are one milestone (T006, T007).
- US4 is built in T004 and checked at the Phase 3 checkpoint. It shares no file with any later task.
- US5 shares only `tests/test_screen_rules.sh` with US1 to US3 (test tasks). Its builds share no file with T007.

## Parallel Example

```text
Phase 2: T002 (tests/test_screen_rules.sh) and T003 (tests/test_harness_model.sh, specs/013-harness-diagram/data-model.md)
Phase 6: T009 skills/st-build/SKILL.md, T010 skills/st-status/SKILL.md, T011 README.md, T012 DESIGN.md, T013 specs/010-workflow-overhaul/spec.md, T014 skills/st-ui-ux/SKILL.md
```

## Implementation Strategy

1. MVP: Phases 1 to 4. Screen tasks then load the forks (or `st-ui-ux` for `.dart` files), and web files get `st-mobile-native` and the four checks.
2. Add US5 (Phases 5 and 6). Then T015, and T016 before the merge.

## FR to task map

| FR | Test task | Build task |
|---|---|---|
| FR-001 | T002 (V1 to V3) | T004 |
| FR-002, FR-003, FR-004, FR-005, FR-006, FR-007 | T006 (DL17, UI1, UI2, UI4, UI5) | T007 |
| FR-008 | T002 (V7) | T004 keeps it |
| FR-009 | T002 (V4 to V6) | T004 |
| FR-010 | T002 (V4 `path`, V6 N2 mapping), Phase 3 checkpoint dry run | T004 |
| FR-011 | T008 (DL13, R, G, S1, P) | T009, T011, T012, T013, T010 |
| FR-012 | T002 (H1, H2), T003 (`vendored`) | T005 |
| FR-013 | T002, T003, T006, T008 | T015 |
| FR-014 (D69) | T006 (UI3) | T007 |
| FR-015 (D70) | T008 (S2, S3) | T010 |
| FR-016 (D72) | T002 (V8) | T004 |
| FR-017 | T008 (U1, U2) | T014 |
