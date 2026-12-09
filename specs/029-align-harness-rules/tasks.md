# Tasks: Align harness rules

**Input**: Design documents from `specs/029-align-harness-rules/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/interfaces.md, quickstart.md

**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command. No task runs the full test suite.

**Organization**: each story has a Tests phase, then a Build phase. The exact text of each edit (E1 to E15) is in [plan.md](plan.md) under Edits.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- A test task says which rows are red at base and which are guards (green at base, kept so the rule cannot drift). Each guard is in the same task as a row that is red at base, so every test task goes red first.
- A row written as `name<TAB>phrase` has a tab between the name and the phrase, as the existing rows of that file have.
- No task changes the YAML frontmatter (the lines between the first two `---`) of `skills/st-init/SKILL.md`, `skills/st-status/SKILL.md` or `skills/st-design/SKILL.md`.
- Each new pin through `has` or `log` has 5 words or fewer and is on one line of its file (`tests/test_pin_unique.sh`).

## Phase 1: Setup

No setup tasks. At base 83c042f every test named below is green.

## Phase 2: Foundational

No foundational tasks.

---

## Phase 3: User Story 1 - Plans follow one test rule (P1) - Tests

**Goal**: the procedure, the template and the Plan check give one test rule, and the three overviews name the same four gates.

**Independent Test**: `bash tests/test_plan_rules.sh && bash tests/test_inspect.sh` exit 0.

- [X] T001 [P] [US1] FR-001 test in tests/test_plan_rules.sh. Add to the first `ROWS` block: `DL21|procedures/tasks.md|**Tests are REQUIRED**:` and `DL21|templates/tasks.md|Every FR has a test`. Add to the `Gone` block: `procedures/tasks.md|Tests are OPTIONAL`, `procedures/tasks.md|If tests requested`, `procedures/tasks.md|(if requested)`, `templates/tasks.md|Tests are OPTIONAL`, `templates/tasks.md|only if tests requested`, `templates/tasks.md|(if requested)`, `templates/tasks.md|(if tests requested)`, `templates/tasks.md|(if included)`. Before `exit $fail` add three checks: "FR-001 CORRECT examples have Test:" (procedures/tasks.md has at least one `✅ CORRECT:` line, and no such line lacks `Test:`), "FR-001 template tasks have Test:" (no line of templates/tasks.md that matches `^- \[ \] T` lacks `Test:`), "SC-001 no optional tests" (`grep -rqiF "tests are optional"` finds nothing in `skills`, `agents`, `procedures` and `templates`). Red at base: all new rows and checks. Owns: `tests/test_plan_rules.sh`. Test: `bash tests/test_plan_rules.sh` (red now: FAIL on the new rows only).
- [X] T002 [P] [US1] FR-002 test in tests/test_inspect.sh. Before `exit $fail` add four checks. "#139 FR-002 README four gates": `$readme` has `five phases and four gates` and no `three gates`. "#139 FR-002 README gate column": `$readme` has `| You agree the spec |`, `| You answer its open decisions |`, `| You OK the build |` and `| Push only when you say`. "#139 FR-002 atlas gates": docs/harness/atlas/data.mjs has `five phases and four gates`, `gate: you agree the spec`, `gate: you answer each open decision`, `gate: OK to build` and `gate: push`. "#139 FR-002 st-status gates": step 2 of skills/st-status/SKILL.md, read with `sed -n "/^2\. /,/^3\. /p"` and joined with `tr -s " \n" "  "`, has `you agree the spec`, `you answer its open decisions`, `you OK the build` and `push on your word`. Put each loop in a subshell, so `exit 1` ends only that check. Red at base: "README four gates". Guards: the other three. Owns: `tests/test_inspect.sh`. Test: `bash tests/test_inspect.sh` (red now: one FAIL, "#139 FR-002 README four gates").

## Phase 4: User Story 1 - Build

- [X] T003 [P] [US1] FR-001 build: apply E1 to procedures/tasks.md and E2 to templates/tasks.md. Write no "full suite" words. Owns: `procedures/tasks.md`, `templates/tasks.md`. Test: `bash tests/test_plan_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_test_scope.sh && bash tests/test_pin_unique.sh test_plan_rules.sh test_lane_steps.sh test_test_scope.sh`.
- [X] T004 [US1] FR-002 build: apply E3 to README.md line 98. Run it after T003: T003's test `tests/test_lane_steps.sh` reads README.md. Test: `bash tests/test_inspect.sh && bash tests/test_harness_model.sh readme`.

**Checkpoint**: US1 done. `grep -rniF "tests are optional" skills agents procedures templates` prints nothing.

---

## Phase 5: User Story 2 - Setup "no" keeps the documented models (P1) - Tests

**Goal**: st-init "no" writes no `models.json`, and the README agent table stays equal to the agent files.

**Independent Test**: `bash tests/test_model_files.sh` exits 0.

- [X] T005 [P] [US2] FR-003 and FR-004 test in tests/test_model_files.sh, after the "st-init step 4 skips an existing file" check. Add three checks. "st-init step 4 no writes no file": ``log "$init" "No: write no \`.stratum/models.json\`"``, then step 4's range (`sed -n "/^4\. /,/^5\. /p" "$init"`) has that phrase. "st-init step 4 no copy gone": step 4's range has no `No: copy`. "st-init step 4 yes writes the file": `log "$init" "write the result to"`, then step 4's range has `write the result to`. "README agent table matches agent files": in a subshell, for each `agents/*.md`, its `model:` value `m` gives a README row ``| `<name>` | ${m^} |``, else `exit 1`. Red at base: the three step 4 checks. Guard: the README table check (FR-004). Prove the guard can fail: in a scratch copy of the repo, change one Model cell of the README table with the Edit tool and run the copy's tests/test_model_files.sh. It prints FAIL. Owns: `tests/test_model_files.sh`. Test: `bash tests/test_model_files.sh` (red now: FAIL on the three step 4 checks only).

## Phase 6: User Story 2 - Build

- [X] T006 [P] [US2] FR-003 build: apply E4 to step 4 of skills/st-init/SKILL.md, body only. The "Yes" sentence names ``<plugin root>/templates/models.json`` and ends ``then write the result to `.stratum/models.json`.``, with `write the result to` on one line. Owns: `skills/st-init/SKILL.md`. Test: `python3 tests/test_git_guard.py && bash tests/test_model_files.sh && bash tests/test_lane_steps.sh && bash tests/test_inspect.sh && bash tests/test_advisor_config.sh && bash tests/test_design_lane.sh && bash tests/test_update_rules.sh && bash tests/test_on_demand.sh && bash tests/test_st_update.sh && bash tests/test_update_items.sh && bash tests/test_pin_unique.sh test_model_files.sh test_lane_steps.sh test_inspect.sh test_advisor_config.sh test_design_lane.sh test_update_rules.sh test_on_demand.sh`.
- [X] T007 [US2] FR-003 docs: apply E5 to README.md (lines 182 to 184 and 317) and DESIGN.md (line 274). Keep `templates/models.json` in README, and keep the pinned line ``st-inspect` and `st-review` have no entry and keep the plugin default``. Run it after T006: T006's tests read README.md and DESIGN.md. Test: `python3 tests/test_model_hook.py && bash tests/test_inspect.sh && bash tests/test_local_files.sh`.

**Checkpoint**: US2 done. Step 4 "No" writes no file.

---

## Phase 7: User Story 3 - Quick lane state matches the work (P2) - Tests

**Goal**: only the parent sets `done`, after `st-verify.sh` and the commit pass.

**Independent Test**: `python3 tests/test_phase_hook.py PhaseHookTest.test_agents_write_done` exits 0.

- [X] T008 [P] [US3] FR-005 test in tests/test_phase_hook.py, method `test_agents_write_done`. Change the agents/st-quick.md assertion from exactly 1 line with "set `phase` to `done`" to none (`assertNotIn(key, ...)`). Add `"st-quick"` to the `for name in ("st-close", "st-fast")` loop, so skills/st-quick/SKILL.md has exactly one line with "`Phase: done` on its own line". Add: in skills/st-quick/SKILL.md that line comes after the line with `st-verify.sh` and after the line with `commits the one file`, and it holds `After st-verify.sh passes and the commit lands` and `fails, do not say it`. Red at base. Owns: `tests/test_phase_hook.py`. Test: `python3 tests/test_phase_hook.py PhaseHookTest.test_agents_write_done` (red now).

## Phase 8: User Story 3 - Build

- [X] T009 [P] [US3] FR-005 build: apply E6 to agents/st-quick.md and E7 to skills/st-quick/SKILL.md. Owns: `agents/st-quick.md`, `skills/st-quick/SKILL.md`. Test: `python3 tests/test_phase_hook.py PhaseHookTest.test_agents_write_done && bash tests/test_worker_rules.sh && bash tests/test_on_demand.sh && bash tests/test_verify.sh && bash tests/test_pin_unique.sh test_worker_rules.sh test_on_demand.sh`.
- [X] T010 [US3] FR-005 docs: apply E8 to README.md line 349 and DESIGN.md line 306. Keep the pinned st-close and st-fast sentences as they are. Run it after T009: T009's tests read README.md and DESIGN.md. Test: `bash tests/test_inspect.sh`.

**Checkpoint**: US3 done. A failed check or commit leaves `phase` as it was.

---

## Phase 9: User Story 4 - Both PR paths use one test rule (P2) - Tests

**Goal**: CI is the check on both PR paths, the full suite runs once only with no CI, and checks from an app are waited for.

**Independent Test**: `bash tests/test_pr_skill.sh && node tests/test_pr_workflow.mjs && bash tests/test_test_scope.sh && bash tests/test_inspect.sh` exit 0.

- [X] T011 [P] [US4] FR-006 and FR-007 test in tests/test_pr_skill.sh. Add heredoc rows: ``029-FR-006 ci rule<TAB>runs on `pull_request` or``, ``029-FR-006 ci line<TAB>`CI: yes` or `CI: no` ``, `029-FR-006 ci check<TAB>CI is the check.`, `029-FR-006 ci tests<TAB>run no tests.`, ``029-FR-006 ci arg<TAB>and `ci`: `true` when``, `029-FR-007 app checks<TAB>report checks from an app`, ``029-FR-007 first look<TAB>in place of `seq 45` ``, `029-FR-007 none ready<TAB>No check by then:`, ``029-FR-007 pending<TAB>Any `fail`, `cancel` or `pending` ``. After the heredoc add a check "029-FR-007 draft first" that prints FAIL when the skill still has ``create without `--draft` ``. Red at base: all new rows and the check. Owns: `tests/test_pr_skill.sh`. Test: `bash tests/test_pr_skill.sh` (red now: FAIL on the new rows only).
- [X] T012 [P] [US4] FR-006 test in tests/test_pr_workflow.mjs. Add a check "ci arg". A run with `{ ci: true }` has no agent call labelled `facts:tests`, and the `refute:commands` prompt has `facts:tests result:` and `CI is the check`. A run with `{ ci: false }` has a `facts:tests` call whose prompt has `PYTHONDONTWRITEBYTECODE=1` and `full test suite once`. Leave the "agent count" check as it is (default args, 15 calls). Red at base. Owns: `tests/test_pr_workflow.mjs`. Test: `node tests/test_pr_workflow.mjs` (red now: FAIL ci arg).
- [X] T013 [P] [US4] FR-006 test in tests/test_test_scope.sh. Add ``A6='With `CI: no`, run the project'\''s full test suite once'`` and `*"$A6"*` to the allowed list in `suite_bad`. Add `S10='full test suite once'` and a check "S10 skills/st-pr/SKILL.md" with `has`. Red at base: S10. Owns: `tests/test_test_scope.sh`. Test: `bash tests/test_test_scope.sh` (red now: FAIL S10).
- [X] T014 [P] [US4] FR-006 README test in tests/test_inspect.sh. Add the check "#139 FR-006 README test scope": the `$readme` line with `**Test scope:**` has `CI is the check`. Red at base. Owns: `tests/test_inspect.sh`. Test: `bash tests/test_inspect.sh` (red now: one FAIL, "#139 FR-006 README test scope").

## Phase 10: User Story 4 - Build

- [X] T015 [P] [US4] FR-006 and FR-007 build: apply E9 to skills/st-pr/SKILL.md. The first look uses `seq 6` (D2). Keep the line with `run the project's full test suite once` whole, so A6 matches it. Owns: `skills/st-pr/SKILL.md`. Test: `bash tests/test_pr_skill.sh && bash tests/test_test_scope.sh && bash tests/test_on_demand.sh && bash tests/test_pin_unique.sh test_pr_skill.sh test_test_scope.sh test_on_demand.sh`.
- [X] T016 [P] [US4] FR-006 build: apply E10 to workflows/pr.js. The `facts:tests` job keeps index 0 in `factJobs`. With `ci` true its thunk returns the fixed string and calls no `ask()`. With default args the agent count stays 15. Owns: `workflows/pr.js`. Test: `node tests/test_pr_workflow.mjs`.
- [X] T017 [US4] FR-006 build: apply E11 to README.md line 122. Run it after T015: T015's test `tests/test_on_demand.sh` reads DESIGN.md and README.md. Test: `bash tests/test_inspect.sh`.

**Checkpoint**: US4 done. Both PR paths state one rule, and so does the README.

---

## Phase 11: User Story 5 - Standalone Design has its own label (P3) - Tests

**Goal**: a standalone `/stratum:st-design` is labelled `[Design lane]`, a screen task inside Build keeps the Build label, st-status names the Design gate, and the preflight stop says why.

**Independent Test**: `python3 tests/test_phase_hook.py && bash tests/test_design_lane.sh` exit 0.

- [X] T018 [P] [US5] FR-008 test in tests/test_phase_hook.py, three new methods. `test_design_standalone_label`: state `feature_directory="specs/001-x", phase="plan", lane="full"`. `self.prompt("/stratum:st-design a page")` gives `Start your reply with [Design lane].`, and the state has `phase` and `lane` `design` and keeps `feature_directory`. The same start through `self.skill("stratum:st-design")`, then `self.prompt("next")`, gives `[Design lane]`. With a saved `lane="fast"` the label is still `[Design lane]`. `test_design_inside_build_keeps_parent`: state `phase="build", lane="full"`. `self.skill("stratum:st-design")` leaves the file byte-for-byte the same, and `self.prompt("go on")` gives `[Full lane | Build]`. Then state `phase="done", lane="none", skill="st-build", skill_session="s1"`: the same Skill start leaves the file the same, and the next prompt gives `[st-build]`. `test_design_ends_at_next_lane`: from `phase="design", lane="design"`, `/stratum:st-fast x` gives `[Fast lane]`. `/stratum:st-full x` gives `phase` null, `lane` `full` and no label. With a `feature_directory`, `self.skill("stratum:st-plan")` gives `lane` `full`, and the next prompt gives `[Full lane | Plan]`. From `phase="design", lane="design"` with a `feature_directory`, `self.prompt("/stratum:st-build x")` gives `Start your reply with [Full lane | Build].`, with `phase` `build`, `lane` `full` and one out-of-order note (review fix c955823). With no `feature_directory`, `/stratum:st-build x` gives `Start your reply with [st-build].`, and the state has `phase` null, `lane` `none`, `skill` `st-build` and `skill_session` `s1`. `/stratum:st-worker x` with a `feature_directory` gives `[st-worker]` and `skill` `st-worker`. Red at base: the standalone and ends tests. Guard: the inside-Build test. Owns: `tests/test_phase_hook.py`. Test: `python3 tests/test_phase_hook.py PhaseHookTest.test_design_standalone_label PhaseHookTest.test_design_inside_build_keeps_parent PhaseHookTest.test_design_ends_at_next_lane` (red now: the standalone and ends tests fail).
- [X] T019 [P] [US5] FR-009 and FR-010 test in tests/test_design_lane.sh, before `exit $fail`. A `phrases` block with `029-FR-009 st-status<TAB>skills/st-status/SKILL.md<TAB>you OK the reference screen` and `029-FR-009 st-status<TAB>skills/st-status/SKILL.md<TAB>none in autonomous.`. Then `items "029-FR-010 message" skills/st-design/SKILL.md 'not a design file: say'` with the items ``has no `.impeccable/design.json` ``, `never writes over it`, `leaves the file untouched` and `and stop.`. Red at base: the two FR-009 rows and the four items (at base the message wraps, so `and stop.` is not on the lead's line). Green at base: the `items` lead check (`not a design file: say` is already on one line), so the task still goes red overall through its other rows. Owns: `tests/test_design_lane.sh`. Test: `bash tests/test_design_lane.sh` (red now: FAIL on the 029 rows only).

## Phase 12: User Story 5 - Build

- [X] T020 [P] [US5] FR-008 build: apply E12 to hooks/st-phase.py. Owns: `hooks/st-phase.py`. Test: `python3 tests/test_phase_hook.py`.
- [X] T021 [P] [US5] FR-009 and FR-010 build: apply E14 to step 2 of skills/st-status/SKILL.md and E15 to section 1 step 3 of skills/st-design/SKILL.md, body only. Wrap step 2 so `you OK the build`, `you OK the reference screen` and `none in autonomous.` are each on one line. Write step 3 as one line. Owns: `skills/st-status/SKILL.md`, `skills/st-design/SKILL.md`. Test: `bash tests/test_design_lane.sh && bash tests/test_inspect.sh && bash tests/test_model_files.sh && bash tests/test_advisor_config.sh && bash tests/test_on_demand.sh && bash tests/test_screen_rules.sh && bash tests/test_triage_rules.sh && bash tests/test_pin_unique.sh test_design_lane.sh test_inspect.sh test_model_files.sh test_advisor_config.sh test_on_demand.sh test_screen_rules.sh test_triage_rules.sh`.
  Amended by Q32: the FR-009 phrases in T019 and T021 changed. See D116 in `decisions.md` and FR-009.
- [X] T022 [US5] FR-008 docs: apply E13 to README.md (lines 346 to 347) and DESIGN.md (D20 lines 282 to 283 and 300 to 301, the new D20 bullet, and D21). Run it after T020 and T021: T021's tests read README.md and DESIGN.md. Test: `bash tests/test_inspect.sh && python3 tests/test_model_hook.py`.

**Checkpoint**: US5 done. The quickstart hook command prints `[Design lane]`.

---

## Phase 13: Polish - Harness docs (D1)

**Goal**: the atlas and the LikeC4 model state the new rules.

- [X] T023 [P] Atlas: apply E16 to docs/harness/atlas/data.mjs (count 13 to 10, the line 41 row, drop Q-S1 with node `S`'s `cond` array, drop Q-R1 and relabel the node `R` question left from Q-R2 to Q-R1 (the builder numbers questions by place), drop Q-G1 with node `G`'s `cond` array, move the quick flow's `phase done` hop to `/st-quick` after the commit). Then rebuild docs/harness/atlas/atlas.html and docs/harness/atlas/SYSTEM.md with the README build command in E16. Edit neither generated file by hand. Owns: `docs/harness/atlas/data.mjs`, `docs/harness/atlas/atlas.html`, `docs/harness/atlas/SYSTEM.md`. Test: `! grep -rqiF "tests are optional" docs/harness/atlas && ! grep -rqE "Q-R2|Q-S1|Q-G1" docs/harness/atlas && grep -qF "Its 10 open questions" docs/harness/atlas/SYSTEM.md && ! grep -qF "['C', 'S', 'phase done'" docs/harness/atlas/data.mjs && bash tests/test_harness_model.sh atlas readme`.
- [X] T024 [P] LikeC4: apply E17 to docs/harness/model/agents.c4, docs/harness/model/data.c4 (lines 100 and 355), docs/harness/model/skills-core.c4, docs/harness/model/skills-tools.c4, docs/harness/model/hooks.c4 and docs/harness/views/3-quick.c4. Then re-export docs/harness/README.md with `npx -y likec4@1.60.0 export markdown docs/harness`. Edit the generated README.md by neither hand nor script. Owns: `docs/harness/model/agents.c4`, `docs/harness/model/data.c4`, `docs/harness/model/skills-core.c4`, `docs/harness/model/skills-tools.c4`, `docs/harness/model/hooks.c4`, `docs/harness/views/3-quick.c4`, `docs/harness/README.md`. Test: `! grep -rqF "agents.st-quick -[writes]-> stratum.state-json" docs/harness/model && ! grep -qF "agents.st-quick -> stratum.state-json" docs/harness/views/3-quick.c4 && ! grep -qF "st-quick agent sets phase done" docs/harness/model/data.c4 && ! grep -qF "st-init and /st-model copy it" docs/harness/model/data.c4 && grep -qF "skills.st-quick -[passes]-> hooks.st-phase-py 'Phase: done line'" docs/harness/model/skills-core.c4 && grep -qF "standalone st-design" docs/harness/model/hooks.c4 && bash tests/test_harness_model.sh coverage missing summaries links kinds vendored screen-links views page nomcp validate rebuild`.

## Phase 14: Polish - Cross-story checks

- [X] T025 Run the cross-story checks and the commands in quickstart.md. Change no file outside the files of T001 to T024. Test: `bash tests/test_pin_unique.sh && bash tests/test_harness_model.sh && bash tests/test_local_files.sh && bash tests/test_no_frontend_design.sh && bash tests/test_session_hooks.sh && python3 tests/test_git_guard.py`.

---

## Dependencies & Execution Order

### Phase Dependencies

- Each story's Build phase needs its Tests phase: the tests must be red first.
- Stories run one after another in priority order: US1, US2, US3, US4, US5.
- Phase 13 (T023, T024) runs after Phase 12. It owns no file that a story edits, but its checks read `README.md` and the skill and hook files that the stories change.
- Phase 14 (T025) runs last.

### User Story Dependencies

- No two stories are free of shared files, so no stories run at the same time:
  - `README.md`: US1, US2, US3, US4, US5.
  - `DESIGN.md`: US2, US3, US5.
  - `tests/test_inspect.sh`: US1, US4.
  - `tests/test_phase_hook.py`: US3, US5.
- No story needs another story's result. The order only keeps one writer per file.

### Within Each Phase

- Tests phases (3, 5, 7, 9, 11): every task is `[P]`. The tasks own different files, and each test task's test reads only its own test file and product files that no task in the phase changes.
- Build phases (4, 6, 8, 10, 12): the `[P]` tasks own different files and run at the same time. The task that edits `README.md` or `DESIGN.md` (T004, T007, T010, T017, T022) is not `[P]`. It runs after the `[P]` tasks of its phase, because their tests read `README.md` or `DESIGN.md`.
- Phase 13: T023 and T024 are `[P]`. One case is close: T023's `atlas` check reads the element ids and view names of the `.c4` files T024 edits. E17 changes no id and no view name, so the result does not depend on T024. Run T023's test again after T024 if T024 was mid-edit.
- No test needs `[lock]`: each test works in its own temp folder or only reads files.
- No `[screen]` task: the feature makes no page or view.

## Parallel Example: User Story 4

```text
Tests phase:  T011 tests/test_pr_skill.sh | T012 tests/test_pr_workflow.mjs | T013 tests/test_test_scope.sh | T014 tests/test_inspect.sh
Build phase:  T015 skills/st-pr/SKILL.md | T016 workflows/pr.js, then T017 README.md
```

## Implementation Strategy

### MVP First

1. US1 (Phases 3 and 4): one test rule and one gate count. This is the item that makes the Plan check send back a plan written from the template.
2. Stop and check: `bash tests/test_plan_rules.sh && bash tests/test_inspect.sh`.

### Incremental Delivery

1. US1, then US2 (both P1).
2. US3, then US4 (P2).
3. US5 (P3).
4. Harness docs: T023 and T024, after US5.
5. Cross-story checks: T025.

## Notes

- `[P]` tasks = no shared file in the phase and no other task's result. Each names the files it owns (`Owns:`).
- Commit after each task through the st-git agent, with exact paths.
