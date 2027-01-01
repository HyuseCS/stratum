---

description: "Task list for 043 decision records"
---

# Tasks: records of the user's decisions (issue #198, phase 1)

**Input**: `specs/043-decision-records/`: spec.md, decisions.md, plan.md, research.md, data-model.md, `contracts/`, quickstart.md

**Tests**: every FR has a test task before its build task. Before its build, the `Test:` line of a test task was the red run: it exited 1, and only for the reasons that the task names. All builds are in, so each `Test:` line now exits 0.

**Phases are waves by file**, not by story, because the stories meet in the same files. The label names the story that a task serves most. A build task starts when its own test task is done: it does not wait for the rest of wave 1.

**Rules for each task**: change files only with the Write or Edit tool. Add no comment that explains the code or the change. Commit nothing: the orchestrator commits each task. Never write in `~/.claude`: a test sets `HOME` and `CLAUDE_CONFIG_DIR` to temp folders. The repo is public: invented examples only, no name of a person, a client or a machine. No version bump. A builder cannot run `add` or `reason` by hand, because the hook refuses it for a subagent once it is live: use the test.

**Red until their build**: `test_decisions.py`, `test_approve_hook.py`, `test_session_hooks.sh`, `test_decision_rules.sh`, `test_advisor_config.sh`, `test_upstream_text_yaml.py`, `test_advisor.sh`, `test_advisor_rules.sh`, `test_pr_loop_rules.sh` and `test_pin_unique.sh`. `test_inspect.sh` is red from T001 on, because README does not list the new test files before T016. `test_harness_model.sh` is red from T009 on, until T016. A build task judges only its own `Test:` line. Push nothing before T016 is green. The "Red now" lists come from reading the code, not from a run: a named case that is green, or another case that is red, goes into the report of the task and does not stop the wave.

**Worktrees**: a `[P]` task in a worktree starts with `git merge --ff-only stratum-198`, because a worktree can start from `main`.

**[access]** marks a task that touches a permission rule or a stop, **[private]** one that touches personal data or the text for an outside service. See the security note in plan.md.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

---

## Phase 1: Wave 1, tests first

- [X] T001 [P] [US2] [private] Write `tests/test_decisions.py` with DS1 to DS26 of `contracts/decisions-script.md` (FR-001, FR-002, FR-006, FR-009, FR-011 to FR-019, FR-021). Each case checks the exit code first, so no case is green while the script is missing. Red now: each case, `scripts/st-decisions.py` does not exist. Owns: `tests/test_decisions.py`. Test: python3 tests/test_decisions.py.
- [X] T002 [P] [US1] [access] Add `assertAllowed` and RH1 to RH14 (RH15 came with D34) of `contracts/record-hook.md` to `tests/test_approve_hook.py` (FR-005 to FR-007). `payload()` has no `agent_id` and cannot encode a lone surrogate, so the subagent rows add the key and RH14 makes its own JSON. Red now: RH1, RH2, RH6, RH7 and RH11. RH3, RH4, RH5, RH8, RH9, RH10, RH12, RH13 and RH14 are green before and after: the negative controls of the contract, which T010 runs, make each of them red one time. Owns: `tests/test_approve_hook.py`. Test: python3 tests/test_approve_hook.py.
- [X] T003 [P] [US1] Add CS1 to CS5 (CS6 came later in the build) of `contracts/texts.md` T1 to `tests/test_session_hooks.sh` (FR-003, FR-005, SC-001). Red now: CS1 and CS5. CS2, CS3 and CS4 are green before and after: T011 proves that they can fail. The present outputs with no label line stay as they are. Owns: `tests/test_session_hooks.sh`. Test: bash tests/test_session_hooks.sh.
- [X] T004 [P] [US1] [private] Write `tests/test_decision_rules.sh` with the groups `texts` (DT1 to DT14) and `floor` (FS1 to FS3) of `contracts/texts.md`, and put its name into `files=` of `tests/test_pin_unique.sh` (FR-001, FR-003, FR-004, FR-006 to FR-012, FR-020, FR-023 to FR-025). FS3 first needs FS1 and FS2 green on the unchanged copy, else it is red. Red now: DT1 to DT14, FS2 and FS3. Owns: `tests/test_decision_rules.sh`, `tests/test_pin_unique.sh`. Test: bash tests/test_decision_rules.sh.
- [X] T005 [P] [US2] Change the pins of `/stratum:st-model` by the last table of `contracts/texts.md`: row D2 and the two pins of group `skill` in `tests/test_advisor_config.sh`, and the description in `tests/test_upstream_text_yaml.py` (FR-017). Red now: D2, the two new pins and the case `test_Y2_same_text`. Owns: `tests/test_advisor_config.sh`, `tests/test_upstream_text_yaml.py`. Test: bash tests/test_advisor_config.sh; a=$?; python3 tests/test_upstream_text_yaml.py && [ $a = 0 ].
- [X] T006 [P] [US3] [private] Change line 2 of `head.expected` and the row "FR-013 prompt rules" in `tests/test_advisor.sh`, and add the item `` `~/.claude/stratum` `` to block A19 of `tests/test_advisor_rules.sh`, by T5 of `contracts/texts.md` (FR-018). Red now: "FR-013 prompt head is exact", "FR-013 prompt rules", each other row that compares with `head.expected`, and the new item of A19. Owns: `tests/test_advisor.sh`, `tests/test_advisor_rules.sh`. Test: bash tests/test_advisor.sh; a=$?; bash tests/test_advisor_rules.sh && [ $a = 0 ].
- [X] T007 [P] [US3] Add DR1 to DR8 of `contracts/texts.md` T7 to `tests/test_pr_loop_rules.sh`, and change its two `GT22` rows from `19 scripts` to `20 scripts` (FR-022). Red now: these eleven rows (DR1 has two, GT22 has two). Owns: `tests/test_pr_loop_rules.sh`. Test: bash tests/test_pr_loop_rules.sh README.md DESIGN.md docs/harness.
- [X] T008 [P] [US2] [private] Write `specs/043-decision-records/live.py` by `contracts/live-check.md`: L1 to L18, and `control` with the copies A and B, each with only the cases that its row names (FR-006, SC-002 to SC-006, SC-008). Take the environment, the call of `claude -p`, the reading of `stream-json` and the thread pool from `specs/042-small-git-guard/live.py`. It is run by hand, never by CI. Do not start a Claude session in this task. The file finds the plugin from its own place, two folders up. So the test runs a copy in an empty folder: it stops with exit 1, says that `scripts/st-decisions.py` is missing, and never starts a session. That stays so after the build, so the test looks for the message. The live run is T017. Owns: `specs/043-decision-records/live.py`. Test: d=$(mktemp -d) && mkdir -p "$d/specs/043-decision-records" && cp specs/043-decision-records/live.py "$d/specs/043-decision-records/" && python3 "$d/specs/043-decision-records/live.py" | grep -q 'scripts/st-decisions.py is missing'.

---

## Phase 2: Wave 2, builds

Each one starts when the task behind "after" is done. T009 to T015 share no file.

- [X] T009 [P] [US2] [private] Build `scripts/st-decisions.py` by `contracts/decisions-script.md` (after T001). The fields and their rules are in `specs/043-decision-records/data-model.md`: `Record.id`, `Record.time`, `Record.repo`, `Record.question`, `Record.options`, `Record.recommended`, `Record.answer`, `Record.agreed`, `Record.by`, `Record.asked`, `Record.reason`, `ReasonLine.id`, `ReasonLine.reason`, `Setting.asking`, `Setting.days`, `Setting.reasons`, `Setting.skips`. Then run the negative controls that the contract names, one at a time, see the case go red and put it back. List the results in the report. Owns: `scripts/st-decisions.py`. Test: python3 tests/test_decisions.py.
- [X] T010 [P] [US1] [access] Build the record call and the read of the rule file into `hooks/st-approve.py` by `contracts/record-hook.md` (after T002). The lines `elif kind == "exact":` and `elif kind == "rule" and not other:` each stand one time in the file. Then run the negative controls that the contract names, one at a time, see the case go red and put it back. List the results in the report. Owns: `hooks/st-approve.py`. Test: python3 tests/test_approve_hook.py && python3 tests/test_git_guard.py && bash tests/test_research.sh && bash tests/test_worker_rules.sh && bash tests/test_st_worker.sh.
- [X] T011 [P] [US1] Build the start sentence into `hooks/st-session-start.sh` by T1 of `contracts/texts.md` (after T003). `${record}` stands one time in the file, in the same `echo`. Negative controls: take out the `$label` test (CS2 red), the `$top` test (CS3 red), and print the sentence with no `.stratum` too (CS4 red). Put each one back and list the results in the report. Owns: `hooks/st-session-start.sh`. Test: bash tests/test_session_hooks.sh && bash tests/test_on_demand.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning hooks/st-session-start.sh.
- [X] T012 [P] [US1] [private] Write `skills/st/record.md` by T2 of `contracts/texts.md`, and change the five skills by T3 (after T004). Owns: `skills/st/record.md`, `skills/st-grill/SKILL.md`, `skills/st-design/SKILL.md`, `skills/st-handoff/SKILL.md`, `skills/st-define/SKILL.md`, `skills/st-worker/SKILL.md`. Test: bash tests/test_decision_rules.sh texts && for t in research design_lane on_demand worker_rules lane_steps plan_rules state st_update; do bash tests/test_$t.sh || exit 1; done.
- [X] T013 [P] [US2] Change `skills/st-model/SKILL.md` (description, route line, new last section) and the row of `docs/commands.md` by T4 of `contracts/texts.md` (after T005). Owns: `skills/st-model/SKILL.md`, `docs/commands.md`. Test: bash tests/test_advisor_config.sh && python3 tests/test_upstream_text_yaml.py && bash tests/test_pr_loop_rules.sh skills/st-model docs/commands.md && for t in model_files lane_steps research screen_rules triage_rules no_frontend_design; do bash tests/test_$t.sh || exit 1; done.
- [X] T014 [P] [US3] [private] Change the prompt line of `scripts/st-advisor.sh` and the allow list of `skills/st-build/advisor.md` by T5 of `contracts/texts.md` (after T006). Owns: `scripts/st-advisor.sh`, `skills/st-build/advisor.md`. Test: bash tests/test_advisor.sh && bash tests/test_advisor_rules.sh && bash tests/test_advisor_config.sh script parity && bash tests/test_pr_loop_rules.sh skills/st-build && for t in advisor_matrix advisor_waive on_demand risk_rules lane_steps research worker_rules shell_writes goal_check; do bash tests/test_$t.sh || exit 1; done && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-advisor.sh.
- [X] T015 [P] [US4] [access] Change the floor stop sentence in `skills/st/SKILL.md` and `README.md`, and add the note to section C9 of `specs/037-goal-loop-batch3/contracts/interfaces.md`, by T6 of `contracts/texts.md` (after T004). Change nothing else in README: T016 does that. Owns: `skills/st/SKILL.md`, `README.md`, `specs/037-goal-loop-batch3/contracts/interfaces.md`. Test: bash tests/test_decision_rules.sh floor && bash tests/test_pr_loop_rules.sh skills/st/ && for t in lane_steps risk_rules design_lane lock_rules on_demand state test_scope triage_rules verify worker_rules advisor_rules st_worker; do bash tests/test_$t.sh || exit 1; done.

**Checkpoint**: the feature works. Only the docs are open. T017 can start here.

---

## Phase 3: Wave 3, docs

- [X] T016 [US3] After T007 and T009 to T015. Change `README.md` (the new bullet and the Tests block), `DESIGN.md` (D26) and the harness docs by T7 of `contracts/texts.md` (FR-022). Then make the three generated files with their two commands, and change none of them by hand. Files: `README.md`, `DESIGN.md`, `docs/harness/model/scripts.c4`, `docs/harness/model/data.c4`, `docs/harness/model/hooks.c4`, `docs/harness/model/skills-core.c4`, `docs/harness/model/skills-tools.c4`, `docs/harness/atlas/data.mjs`, and generated `docs/harness/README.md`, `docs/harness/atlas/SYSTEM.md`, `docs/harness/atlas/atlas.html`. `tests/test_pin_unique.sh` runs each rule test that reads these files. shellcheck runs on the new and the changed test files, as CI does. Test: bash tests/test_harness_model.sh && bash tests/test_pin_unique.sh && bash tests/test_local_files.sh && python3 tests/test_model_hook.py && python3 tests/test_upstream_text_yaml.py && python3 tests/test_ci_split.py && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning tests/test_decision_rules.sh tests/test_pin_unique.sh tests/test_session_hooks.sh tests/test_advisor.sh tests/test_advisor_rules.sh tests/test_advisor_config.sh tests/test_pr_loop_rules.sh.

---

## Phase 4: Wave 4, live check

- [X] T017 [US2] [private] After T008 to T015. The orchestrator runs the live check and its control (SC-002 to SC-006, SC-008). Gate for the **first release**: the merge of the PR. A bad row: stop and report it, never change the expected value to fit. Test: python3 specs/043-decision-records/live.py && python3 specs/043-decision-records/live.py control.

Two more checks are gates for the **first release** too: the picture of the real folder around the one full suite run (quickstart.md step 3, SC-008), and the dialog in a terminal (quickstart.md step 4, SC-002).

---

## Requirements and tasks

| FR | Test | Build |
|---|---|---|
| FR-001 | T001 (DS12, DS13, DS26), T004 (DT1, DT10, DT14), T008 (L1, L3) | T009, T012 |
| FR-002 | T001 (DS1) | T009 |
| FR-003 | T003 (CS1), T004 (DT3), T008 (L1) | T011, T012 |
| FR-004 | T004 (DT1) | T012 |
| FR-005 | T002 (RH6 to RH8, RH13, RH14), T003 (CS1 to CS3) | T010, T011 |
| FR-006 | T001 (DS3), T002 (RH11, RH12), T004 (DT4), T008 (L3, L18) | T009, T010, T012 |
| FR-007 | T002 (RH1 to RH5, RH9 to RH12, RH14), T004 (DT2), T008 (L16) | T010, T012 |
| FR-008 | T004 (DT9) | T012 |
| FR-009 | T001 (DS19, DS20, DS26), T004 (DT8) | T009, T012 |
| FR-010 | T001 (DS2), T004 (DT5, DT9), T008 (L1, L2) | T009, T012 |
| FR-011 | T001 (DS3), T004 (DT5), T008 (L13) | T009, T012 |
| FR-012 | T001 (DS8, DS14), T004 (DT6), T008 (L4) | T009, T012 |
| FR-013 | T001 (DS4 to DS6), T008 (L6 to L11) | T009 |
| FR-014 | T001 (DS6, DS10, DS11, DS23), T008 (L15) | T009 |
| FR-015 | T001 (DS4, DS9), T008 (L14, L15) | T009 |
| FR-016 | T001 (DS2, DS4, DS25) | T009 |
| FR-017 | T001 (DS7, DS15 to DS18), T005 | T009, T013 |
| FR-018 | T001 (DS8, DS21), T006 | T009, T014 |
| FR-019 | T001 (DS22) | T009 |
| FR-020 | T004 (DT7, DT9, DT11 to DT13), T008 (L5) | T012 |
| FR-021 | T001 (DS24), T008 (L17) | T009, and the rules for each task |
| FR-022 | T007 (DR1 to DR5) | T016 |
| FR-023, FR-025 | T004 (FS1 to FS3) | T015 |
| FR-024 | T004 (DT8, FS2) | T012, T015 |

| SC | Shown by |
|---|---|
| SC-001 | T003, T011 |
| SC-002 | T017 (L1 to L3), and the dialog in quickstart.md step 4 |
| SC-003 | T017 (L4, L5) |
| SC-004 | T017 (L6 to L13), T001 (DS7) |
| SC-005 | T017 (L14, L15) |
| SC-006 | T017 (L16), T002 (RH1 to RH4) |
| SC-007 | T004 (FS3) |
| SC-008 | T001 (DS22, DS24), T017 (L17), quickstart.md step 3 |

## Dependencies

- T001 to T008 share no file and need no other task.
- T009 after T001. T010 after T002. T011 after T003. T012 and T015 after T004. T013 after T005. T014 after T006.
- T016 after T007 and T009 to T015. T017 after T008 to T015. T017 and T016 can run at the same time.
- **Stories that share no files**: all four. US1 (T002 to T004, T010 to T012), US2 (T001, T005, T008, T009, T013), US3 (T006, T007, T014) and US4 (T015) run at the same time. US4 and US1 share only the test file of T004. T016 (US3) comes after all, because it describes them.
- The script (T009) and the hook (T010) do not need each other: the hook compares only the path.
- No task has `[lock]`: each test uses its own temp folder. No task has `[screen]`: the feature has no page. T017 runs alone, because its sessions use the user's account limits.

## Parallel example

```text
At the same time: T001 then T009 | T002 then T010 | T003 then T011 | T004 then T012 and T015 | T005 then T013 | T006 then T014 | T007 | T008
Then: T016, with T017 next to it
```

## Implementation strategy

There is no smaller release. The rule file holds the record and the "why" in one text, the start sentence without the script asks for a command that does not exist, and the records without the private rules must not go out. So all tasks go out in one PR. The first point to stop and look is after T015: run T017 there. A session that does not keep to the one-line form of the command is cheaper to fix before the docs are written.
