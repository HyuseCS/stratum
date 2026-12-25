---

description: "Task list for 040 st-pr review loop"
---

# Tasks: st-pr reviews each PR and fixes it until no glaring issue is left (issue #185)

**Input**: `specs/040-pr-review-loop/` (spec.md, decisions.md, plan.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: every FR has a test task before the task that builds it. The `Test:` command of a test task is the red run: it must exit 1, and only the named new cases may fail. A ticked test task keeps exit 1 until its build is merged. Then the same command must exit 0. T021 runs the `Test:` line of each ticked test task (L26). KEPT cases are green before and after.

**Exact strings and case IDs**: contracts C1 (`pr-loop-cli.md`, PL and PW), C2 (`push-guard.md`, NG and GF), C3 to C5 (`advisor-worker.md`, AB and SH), C6 (`texts.md`, LT). Grep that an ID is unused in its test file first.

**Phases are waves by file (D20)**, not by story, because most stories meet in one script. The label names the story that a task serves most.

**shellcheck** is not installed here. The `Test:` lines run the version of CI with `uvx --from shellcheck-py==0.11.0.1 shellcheck`.

**Environment in tests**: drop each `GIT_` and `CLAUDE_PLUGIN_OPTION_` variable, and set `CLAUDE_CODE_SESSION_ID` and `CLAUDE_PROJECT_DIR` in the test itself (L23, L29).

**Commits**: each red test task (T002 to T008) gets its own commit after its red run was seen, and that commit is merged into the feature branch before its build task starts. The reason: a `[P]` task in a worktree sees only committed files, and T015 to T019 all need the test file of T008. So some test files on the feature branch are red until their build is merged, and this is expected until T021. No task pushes, so no CI runs on a red commit.

**Worktrees** (`skills/st-build/SKILL.md`, "Parallel tasks `[P]`"): a worktree can start from `main`, but a task needs the newest commit of the feature branch. So the first step in each worktree is `git merge --ff-only feat/185-st-pr-review-loop`. Then `git -C <worktree> merge-base --is-ancestor <feature branch HEAD> HEAD` must succeed. A task that still fails this check runs in the feature checkout **alone**, never beside another task. The reason: T011 takes conditions out of `hooks/st-git-guard.py` one by one, and the test of T012 loads that file. In one folder T012 would see the broken file.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

---

## Phase 1: Setup

- [X] T001 Run the test files that the plan did not run (research.md R12): `tests/test_advisor.sh`, `tests/test_st_worker.sh`, `tests/test_harness_model.sh`, `tests/test_upstream_text_yaml.py`. Change nothing. One that is red here: stop and report it. Test: bash tests/test_advisor.sh && bash tests/test_st_worker.sh && bash tests/test_harness_model.sh && python3 tests/test_upstream_text_yaml.py.

---

## Phase 2: Wave 1, red tests

**Purpose**: each rule has a test that fails now. T002 and T004 to T008 run at the same time. T003 starts after the commit of T002 is merged, because it uses its fakes. Each task ends with its own commit.

- [X] T002 [P] [US1] Write `tests/test_pr_loop.sh` with cases PL1 to PL46 of contract C1, and the fakes for `gh`, `sleep` and the test repos in `tests/pr-loop-fakes.bash` (this name is not run by CI). The fake `gh` reads its answers from files, writes each call to a log, and gives the field names that `gh` 2.108.0 gives (`gh pr view --json` list in its help). Red now: `scripts/st-pr-loop.sh` does not exist. Green command: `bash tests/test_pr_loop.sh`. Owns: `tests/test_pr_loop.sh`, `tests/pr-loop-fakes.bash`. Test: bash tests/test_pr_loop.sh.
- [X] T003 [US4] Write `tests/test_pr_watch.sh` with cases PW1 to PW17 of contract C1, on the fakes of T002. The fake `sleep` changes the answer files between two looks. A 30-minute or 7-day case changes the times in the record, never the clock. Red now: `scripts/st-pr-loop.sh` does not exist. Green command: `bash tests/test_pr_watch.sh`. Test: bash tests/test_pr_watch.sh.
- [X] T004 [P] [US3] Add class `UserPushTest` to `tests/test_git_guard.py` with rows NG1 to NG45 of contract C2, on a fixture like the one of `WorkerPushTest` (main checkout, linked worktree, `origin/HEAD` set, no real remote). Each ask row of C2.2 is the row NG1 with one change. NG2 to NG14, NG16, NG18 to NG26 and NG30 to NG33 are KEPT rows: they ask today for another reason. Red now: NG1, NG15, NG17 and NG37 (the guard asks today), NG27 and NG34 (it is silent for the main checkout and the plugin option, and has the worker text for the guard file) and NG35, NG38 and NG39 (it is silent today). NG28, NG29, NG36 and NG40 are KEPT. Do not change `WorkerPushTest` or `CommentBorderTest`. Green command: `python3 tests/test_git_guard.py UserPushTest`. T011 runs the whole file. Owns: `tests/test_git_guard.py`. Test: python3 tests/test_git_guard.py UserPushTest.
- [X] T005 [P] [US3] Add rows GF1 to GF13 of contract C2.5 to `tests/test_approve_hook.py`, and take out `test_orchestrator_guard_file_write_is_silent`, which pins the old rule. Red now: GF1, GF2, GF6, GF9 and GF11 (the hook is silent today). GF3, GF4, GF5, GF7, GF8, GF10 and GF12 are KEPT. Green command: `python3 tests/test_approve_hook.py`. Owns: `tests/test_approve_hook.py`. Test: python3 tests/test_approve_hook.py.
- [X] T006 [P] [US1] Add cases AB1 to AB5 of contract C3 to `tests/test_advisor.sh`. Red now: AB1, AB4 and AB5 (`--brief` gives the usage line). AB2 is KEPT, AB3 too. Change the usage text in the helper `usage_rc2` only if AB5 needs it. Green command: `bash tests/test_advisor.sh`. Owns: `tests/test_advisor.sh`. Test: bash tests/test_advisor.sh.
- [X] T007 [P] [US4] Add cases SH1 to SH9 of contract C5 to `tests/test_st_worker.sh`, change the pinned text of team rule 4 (line 286) to the new one, and add the two new arguments to the exact argument list of `H1` (line 1342). The live marker of a test holds the id of a real `sleep` process that the test starts and stops. Red now: SH1, SH3, SH4, SH5, SH8, SH9 and `H1`. SH2, SH6 and SH7 are KEPT. Green command: `bash tests/test_st_worker.sh`. Owns: `tests/test_st_worker.sh`. Test: bash tests/test_st_worker.sh.
- [X] T008 [P] [US1] Write `tests/test_pr_loop_rules.sh` with rows LT1 to LT92 and the `gone` rows of contract C6, with the file filter (an argument that fits no row exits 1). Add its name to `files=` in `tests/test_pin_unique.sh`. Take the nine rows named in C6.2 out of `tests/test_pr_skill.sh`. Change PU1 in `tests/test_worker_rules.sh` to the sentence of LT71, `TD7` there to the words of C6.7, the row `D2` in `tests/test_advisor_config.sh` to the new `st-model` line, and the `st-model` line of `DESCRIPTIONS` in `tests/test_upstream_text_yaml.py`. Red now: `skills/st-pr/loop.md` does not exist and no other file has the new words. Green command: `bash tests/test_pr_loop_rules.sh`, and each text task names its own part. Owns: `tests/test_pr_loop_rules.sh`, `tests/test_pin_unique.sh`, `tests/test_pr_skill.sh`, `tests/test_worker_rules.sh`, `tests/test_advisor_config.sh`, `tests/test_upstream_text_yaml.py`. Test: bash tests/test_pr_loop_rules.sh.

**Checkpoint**: each red run fails only in the named cases, and the seven commits are in the feature branch. From here these files are red until their build: `test_pr_loop.sh`, `test_pr_watch.sh`, `test_git_guard.py`, `test_approve_hook.py`, `test_advisor.sh`, `test_st_worker.sh`, `test_pr_loop_rules.sh`, `test_pin_unique.sh`, `test_worker_rules.sh` (PU1), `test_advisor_config.sh` (D2) and `test_upstream_text_yaml.py`. A build task judges only the files of its own `Test:` line.

---

## Phase 3: Wave 2, builds

**Purpose**: ten groups of files with no shared file. T009 and T011 to T019 run at the same time, each after the commit of its red test is merged. T010 starts after T009 is merged, because it changes the same script.

- [X] T009 [P] [US1] Build `scripts/st-pr-loop.sh` by contract C1 and data-model.md: all commands but `wait` and `rerun` (these two print the usage line until T010). `next` reads the checks only at row 15 and the comments only at row 17 (C1, "What is read when", PL34). Bash that runs `python3 -I`, like `scripts/st-advisor-config.sh`. Atomic writes under a lock. Red before: PL cases of T002. Owns: `scripts/st-pr-loop.sh`. Test: bash tests/test_pr_loop.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-pr-loop.sh.
- [X] T010 [US4] Add `wait` with the marker, and `rerun`, to `scripts/st-pr-loop.sh` by contract C1. It calls `sleep` as a command, so the test can replace it. Test: bash tests/test_pr_watch.sh && bash tests/test_pr_loop.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-pr-loop.sh.
- [X] T011 [P] [US3] Build the push mode, the own-branch rule of a normal session and the rules on `git remote` and `git symbolic-ref` in `hooks/st-git-guard.py` by contract C2.1 to C2.4: take the git config loop out of `own_push()` into a function that both rules call, and pass `agent_id` to `judge()`. Do not read the push mode with `mode()` (C2.1). Skip a redirect in front of a command in `check()` (D41, NG38 to NG40). Add `push` to `userConfig` in `.claude-plugin/plugin.json`. After green: take each condition of C2.2 out one time, see its row go red, and put it back. List the result in the report. Owns: `hooks/st-git-guard.py`, `.claude-plugin/plugin.json`. Test: python3 tests/test_git_guard.py && claude plugin validate . && bash tests/test_st_update.sh.
- [X] T012 [P] [US3] Build the ask on a guard file write in `hooks/st-approve.py` by contract C2.5: one function that `lock2()` and `main()` call, and the plain git forms for a normal session only. `tests/test_git_guard.py` loads this file, so run its worker class too. `UserPushTest` in the same file is red until T011 is merged: do not run it here. Owns: `hooks/st-approve.py`. Test: python3 tests/test_approve_hook.py && python3 tests/test_git_guard.py WorkerPushTest.
- [X] T013 [P] [US1] Add `review <base> --brief <file>` to `scripts/st-advisor.sh` by contract C3. Owns: `scripts/st-advisor.sh`. Test: bash tests/test_advisor.sh && bash tests/test_advisor_matrix.sh && bash tests/test_advisor_waive.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-advisor.sh.
- [X] T014 [P] [US4] Add the marker check to `wait` and `watch`, the two brief texts, and the denied `git push` of `headless`, to `scripts/st-worker.sh` by contract C5. The check runs through `rx`, so it works for a saved machine. Owns: `scripts/st-worker.sh`. Test: bash tests/test_st_worker.sh && bash tests/test_lane_steps.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-worker.sh.
- [X] T015 [P] [US1] Write `skills/st-pr/loop.md` (LT1 to LT35, LT79 to LT83) and change `skills/st-pr/SKILL.md` (LT36 to LT42) by contract C6.1 and C6.2. The commands are those of contract C1. Keep steps 1 to 4. Owns: `skills/st-pr/loop.md`, `skills/st-pr/SKILL.md`. Test: bash tests/test_pr_loop_rules.sh skills/st-pr && bash tests/test_pr_skill.sh && bash tests/test_on_demand.sh && bash tests/test_test_scope.sh.
- [X] T016 [P] [US5] Change `skills/st-advisor/SKILL.md`, `skills/st-build/advisor.md`, `skills/st/commit.md`, `agents/st-review.md` and `agents/st-build.md` by contract C6.3 (LT43 to LT51). Add parts, and keep the forms and rules of today. Owns: `skills/st-advisor/SKILL.md`, `skills/st-build/advisor.md`, `skills/st/commit.md`, `agents/st-review.md`, `agents/st-build.md`. Test: bash tests/test_pr_loop_rules.sh skills/st-advisor skills/st-build skills/st/commit.md agents/st-review.md agents/st-build.md && bash tests/test_on_demand.sh && bash tests/test_advisor_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_research.sh && bash tests/test_risk_rules.sh && bash tests/test_design_lane.sh && bash tests/test_goal_check.sh && bash tests/test_lock_rules.sh && bash tests/test_screen_rules.sh && bash tests/test_test_scope.sh.
- [X] T017 [P] [US4] Change `skills/st-worker/SKILL.md`, `agents/st-monitor.md` and the fenced block of `specs/022-worker-monitors/contracts/monitor-agent.md` by contract C6.4 (LT52 to LT57). Add no pointer to `skills/st/commit.md` in the worker skill: `D6` counts two. Owns: `skills/st-worker/SKILL.md`, `agents/st-monitor.md`, `specs/022-worker-monitors/contracts/monitor-agent.md`. Test: bash tests/test_pr_loop_rules.sh skills/st-worker agents/st-monitor.md && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_lock_rules.sh && bash tests/test_state.sh.
- [X] T018 [P] [US6] Change `skills/st-init/SKILL.md`, `skills/st-model/SKILL.md`, `skills/st-status/SKILL.md` and `skills/st/SKILL.md` by contract C6.5 (LT58 to LT64). Owns: `skills/st-init/SKILL.md`, `skills/st-model/SKILL.md`, `skills/st-status/SKILL.md`, `skills/st/SKILL.md`. Test: bash tests/test_pr_loop_rules.sh skills/st-init skills/st-model skills/st-status skills/st/SKILL.md && bash tests/test_design_lane.sh && bash tests/test_inspect.sh && bash tests/test_lane_steps.sh && bash tests/test_lock_rules.sh && bash tests/test_model_files.sh && bash tests/test_on_demand.sh && bash tests/test_risk_rules.sh && bash tests/test_screen_rules.sh && bash tests/test_state.sh && bash tests/test_test_scope.sh && bash tests/test_triage_rules.sh && bash tests/test_update_items.sh && bash tests/test_update_rules.sh && bash tests/test_verify.sh && python3 tests/test_upstream_text_yaml.py.
- [X] T019 [P] [US1] Change `README.md`, `DESIGN.md`, `docs/commands.md` and `docs/workflow-architecture.svg` by contract C6.6 (LT65 to LT78, LT84 to LT87). Add the three new test files to the test list of README.md. Leave the README bullet "Autonomous build mode" as it is. Look at the changed picture one time as an image: no text may leave its box. Owns: `README.md`, `DESIGN.md`, `docs/commands.md`, `docs/workflow-architecture.svg`. Test: bash tests/test_pr_loop_rules.sh README.md DESIGN.md docs/commands.md docs/workflow-architecture.svg && bash tests/test_inspect.sh && bash tests/test_design_lane.sh && bash tests/test_screen_rules.sh && bash tests/test_triage_rules.sh && bash tests/test_no_frontend_design.sh && bash tests/test_research.sh && bash tests/test_model_files.sh && python3 tests/test_model_hook.py.

**Checkpoint**: `tests/test_worker_rules.sh`, `tests/test_advisor_config.sh`, `tests/test_pin_unique.sh` and `tests/test_local_files.sh` need the files of more than one task, so T021 runs them. The first two run inside `tests/test_pin_unique.sh`, which fails when one of them fails.

---

## Phase 4: Wave 3, the harness model

- [X] T020 [US1] After T009, T015 and T018: add `st-pr-loop.sh` and `review-limit` to the model in `docs/harness/model/scripts.c4`, `docs/harness/model/data.c4`, `docs/harness/model/hooks.c4` and `docs/harness/model/skills-tools.c4`, rebuild `docs/harness/README.md` with `npx -y likec4@1.60.0 export markdown docs/harness`, change the counts and stories in `docs/harness/atlas/data.mjs` and `docs/harness/atlas/SYSTEM.md`, and rebuild `docs/harness/atlas/atlas.html`, by contract C6.7 (LT88 to LT92). Red before this task: `tests/test_harness_model.sh` misses an element for `scripts/st-pr-loop.sh`, and the rows LT88 to LT92 of T008. Test: bash tests/test_harness_model.sh && bash tests/test_pr_loop_rules.sh docs/harness.

---

## Phase 5: Finish

- [X] T021 Run the tests that need more than one task, and the `Test:` line of each test task T002 to T008 (all exit 0 now). Check that each case ID of contracts C1 to C6 is in its test file (the first part of the command: it prints `MISSING <id>` and exits 1) and in the output of its run (L27, L31). Send a red one to the owner of its file. Test: bash -c 'C=specs/040-pr-review-loop/contracts; bad=0; chk() { for i in $(grep -ohE "\b$1[0-9]+[a-j]?\b" $C/$2 | sort -u); do grep -qiE "(^|[^A-Za-z0-9])$i([^A-Za-z0-9]|$)" tests/$3 || { echo "MISSING $i in $3"; bad=1; }; done; }; chk PL pr-loop-cli.md test_pr_loop.sh; chk PW pr-loop-cli.md test_pr_watch.sh; chk NG push-guard.md test_git_guard.py; chk GF push-guard.md test_approve_hook.py; chk AB advisor-worker.md test_advisor.sh; chk SH advisor-worker.md test_st_worker.sh; chk LT texts.md test_pr_loop_rules.sh; exit $bad' && bash tests/test_pr_loop_rules.sh && bash tests/test_pin_unique.sh && bash tests/test_local_files.sh.
- [X] T022 After the reviews of the Build and their fixes: the full test suite one time, as `.github/workflows/ci.yml` runs it. This is the only task that runs it. Not while a Codex review runs. The command prints each failing file and exits 1 when there is one. It runs in the background, because it takes longer than one Bash call may. Test: bash -c 'bad=0; for t in tests/*.sh tests/*.py tests/*.mjs; do case $t in *.sh) run=bash ;; *.py) run=python3 ;; *) run=node ;; esac; $run "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED: $t"; bad=1; }; done; exit $bad'
- [X] T023 The live checks of quickstart.md, the local rows first (L1, L2a, L5a, L6a, L7, L8a), then the GitHub rows (L2b, L3, L4, L5b, L6b, L8b). The operator check is a gate for the first release (the version bump on main), not for the build. L1 to L6b must pass before it. L7, L8a and L8b are reported. The user said yes to the scratch repo, with the limits and the order of D56: L2b, L3 and L5b come first, before the st-pr gate of #185, and the rows that need the user are one list. Test: no command proves this task: write the result seen for each row, pass or fail, under the table of quickstart.md. A row with no result is not passed.

---

## Dependencies

- T001 first. T002, T004 to T008 at the same time. T003 after T002.
- "After" means: the commit of the earlier task is merged into the feature branch, and the worktree of the later task holds it (see "Worktrees" above). Else the later task runs in the feature checkout.
- Each build after its red test: T009 after T002; T010 after T003 and T009; T011 after T004; T012 after T005; T013 after T006; T014 after T007; T015 to T019 after T008.
- A build of phase 3 may start when the commit of its own red test is merged. It does not wait for the whole wave.
- T020 after T009, T015 and T018. T021 after T010 to T020. T022 after T021 and the reviews. T023 after T022.
- **Stories that share no file and run at the same time**: US3 (T004, T005, T011, T012) shares no file with any other story. US6 (T018), US5 (T016) and the worker part of US4 (T007, T014, T017) share no file with each other or with US1. US1, US2 and the watch of US4 share `scripts/st-pr-loop.sh` and `skills/st-pr/loop.md`, so T009 then T010 go in order. US2 has no task of its own: its cases are PW1 to PW5, PW6a to PW6c, PL24, LT6 to LT8, LT81 and LT82.
- One contract joins the lanes: T015 writes the commands that T009 and T010 build. Both follow contract C1, so neither waits for the other.

## Parallel example

```text
Wave 1:  T002 | T004 | T005 | T006 | T007 | T008     then T003
Wave 2:  T009 | T011 | T012 | T013 | T014 | T015 | T016 | T017 | T018 | T019     then T010
Wave 3:  T020
Finish:  T021, T022, T023
```

## FR to test to build

| FR | Test task (cases) | Build task |
|----|-------------------|------------|
| FR-001 | T002 (PL4, PL30), T008 (LT1, LT2, LT41) | T009, T015 |
| FR-002 | T002 (PL4), T008 (LT38, LT39) | T009, T015 |
| FR-003 | T008 (LT37) | T015 |
| FR-004 | T002 (PL8), T008 (LT40) | T009, T015 |
| FR-005 | T002 (PL29a), T003 (PW1 to PW5, PW6a to PW6c), T008 (LT1, LT6 to LT8, LT10) | T009, T010, T015 |
| FR-006 | T002 (PL9, PL12, PL35c, PL38), T003 (PW2, PW3, PW4e), T008 (LT9, LT43, LT45, LT46) | T009, T010, T015, T016 |
| FR-007 | T008 (LT9, LT44, LT45, LT49, LT91) | T015, T016, T020 |
| FR-008 | T002 (PL10, PL11), T006 (AB1), T008 (LT43, LT49) | T009, T013, T016 |
| FR-009 | T002 (PL11, PL45), T006 (AB4) | T009, T013 |
| FR-010 | T002 (PL13a), T008 (LT12) | T009, T015 |
| FR-011 | T002 (PL13a), T008 (LT7, LT13) | T009, T015 |
| FR-012 | T002 (PL13a, PL13b, PL22d), T008 (LT14, LT50) | T009, T015, T016 |
| FR-013 | T002 (PL16), T008 (LT15) | T009, T015 |
| FR-014 | T002 (PL14), T008 (LT19, LT20) | T009, T015 |
| FR-015 | T008 (LT21) | T015 |
| FR-016 | T008 (LT19, LT22, LT51) | T015, T016 |
| FR-017 | T002 (PL15a, PL15b), T008 (LT17) | T009, T015 |
| FR-018 | T002 (PL17, PL18c, PL46), T008 (LT18, LT23) | T009, T015 |
| FR-019 | T002 (PL19, PL36), T008 (LT25) | T009, T015 |
| FR-020 | T002 (PL18a to PL18f, PL38, PL41), T008 (LT25, LT26, LT83) | T009, T015 |
| FR-021 | T002 (PL20, PL21, PL30, PL39), T008 (LT2, LT9, LT23) | T009, T015 |
| FR-022 | T002 (PL1, PL5, PL22a to PL22j, PL23 to PL26), T008 (LT3, LT16, LT53, LT57, LT79, LT80) | T009, T015, T017 |
| FR-023 | T002 (PL27, PL34, PL35a to PL35c, PL36, PL41), T003 (PW7), T006 (AB3), T008 (LT10, LT11) | T009, T010, T013, T015 |
| FR-024 | T002 (PL28a to PL28g, PL29a to PL29i, PL35a, PL42a to PL44, PL46), T003 (PW4a to PW4f), T008 (LT8, LT28, LT29, LT81, LT82) | T009, T010, T015 |
| FR-025 | T002 (PL32), T003 (PW9a, PW9d), T008 (LT27, LT28, LT34) | T009, T015 |
| FR-026 | T008 (LT30, LT42, LT64) | T015, T018 |
| FR-027 | T002 (PL31), T008 (LT35) | T009, T015 |
| FR-028 | T003 (PW8, PW9a to PW9d, PW10, PW17), T008 (LT31, LT32) | T010, T015 |
| FR-029 | T002 (PL40), T003 (PW8, PW11, PW12), T008 (LT33) | T009, T010, T015 |
| FR-030 | T002 (PL38), T003 (PW16), T008 (LT24, LT48) | T009, T015, T016 |
| FR-031 | T002 (PL33), T006 (AB1), T008 (LT5, LT49) | T009, T013, T015, T016 |
| FR-032 | T002 (PL44), T003 (PW13), T008 (LT4) | T010, T015 |
| FR-033 | T002 (PL4 to PL7, PL18a, PL37), T003 (PW14), T008 (LT2, LT75) | T009, T010, T015, T019 |
| FR-034 | T004 (NG11, NG15 to NG20, NG30 to NG33, NG37), T008 (LT62, LT72, LT76, LT84, LT86, LT89, LT90, LT92) | T011, T018, T019, T020 |
| FR-035 | T004 (NG1 to NG14, NG38 to NG45, kept rules NG21 to NG23) | T011 |
| FR-036 | T004 (NG27 to NG29, NG34 to NG36), T005 (GF1 to GF13), T008 (LT85, LT88) | T011, T012, T019, T020 |
| FR-037 | T004 (NG24 to NG26, `WorkerPushTest`), T007 (SH9) | T011, T014 |
| FR-038 | T003 (PW15, PW17), T007 (SH1 to SH8), T008 (LT52 to LT57) | T010, T014, T017 |
| FR-039 | T002 (PL3), T008 (LT58, LT59, LT61, LT87) | T009, T018, T019 |
| FR-040 | T002 (PL1 to PL3), T008 (LT60, LT68, LT75) | T009, T018, T019 |
| FR-041 | T006 (AB2, AB5), T007 (SH8), T008 (LT36, LT47, LT48, LT62 to LT78, LT84 to LT92 and the `gone` rows) | T013 to T020 |

## Implementation strategy

The first part of value is US1 with US2: T002, T003, T009, T010, T013, T015 and T016. With push `ask` it works, and the user clicks at each push. US3 takes the clicks away. Nothing is released before all tasks are done, because the texts of T008 are one set.
