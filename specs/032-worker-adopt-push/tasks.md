---

description: "Task list for 032-worker-adopt-push"
---

# Tasks: Worker adopt, autonomous text and no-key push

**Input**: Design documents from `specs/032-worker-adopt-push/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/interfaces.md, quickstart.md

**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command. Run each command from the repo root. No `Test:` command holds `(` or `)`, because `st-worker.sh start --test` refuses them.

**Organization**: US1 and US3 each get a test phase and a build phase, so each phase is one wave of `[P]` tasks with one file each. US2 is one task. The shared `autonomous_live` refactor is the first US3 phase.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files>. Test: <cmd>.`

- **[P]**: no shared file in the phase and no other task's result
- **[lock]**: none in this feature. Each test file makes its own temp folders and fakes.
- **[screen]**: none. This feature makes no page or view.
- Exact strings and test cases are in `contracts/interfaces.md` ("C" below, for example C1.2 or C7). Use them as written.
- Change files only with the Write or Edit tool. Add no comment that tells what the code does.
- `tests/test_st_worker.sh` has negative controls that `sed` the script and expect exactly one changed line (NC1, NC5, NC6, NC7, NC8, NC20, NC21 at :1008-1018, :1434-1446, :2966-2970). New code in `scripts/st-worker.sh` must add no line that matches their patterns: write the worker files through `rx` with `$Q`, not with `>"$WT/.stratum/git-guard.json"` or `> "$WT/.stratum/worker"`.

## Phase 1: Setup

No setup task: the repo, the fakes and every test file exist, and each test file is green at `ef4583b`.

## Phase 2: Foundational

No foundational task. US1 and US2 need no shared base. The one shared refactor (`autonomous_live`) only US3 needs, so it is Phase 6.

---

## Phase 3: User Story 1 tests - adopt (Priority: P1)

**Goal**: tests for `st-worker.sh adopt` that fail now.

**Independent Test**: `bash tests/test_st_worker.sh` shows `FAIL ADP` rows and `FAIL GJ1` only.

- [X] T001 [P] [US1] In tests/test_st_worker.sh add the fake `agent rename` case, the helpers `adoptset` and `arun`, and the `ADP` rows of C7, before `exit $fail` at the end, and row `GJ1` of C7 item 5 after row B8 (:1505). Expect `FAIL ADP` rows and `FAIL GJ1`, and every other row `ok`. Owns: `tests/test_st_worker.sh`. Test: bash tests/test_st_worker.sh.
- [X] T002 [P] [US1] In tests/test_approve_hook.py add `"st-worker.sh adopt t9 --pane wA:p1 --roster r"` and `"bash scripts/st-worker.sh adopt t9 --pane wA:p1 --roster r --autonomous --task t"` to `LOCK2_WORKER_CALLS` (:155), and `"adopt"` to the sub list of `test_monitor_denies_fr013_control_commands` (:1116). Expect the first test to fail. Owns: `tests/test_approve_hook.py`. Test: python3 -m unittest tests.test_approve_hook.ApproveHookTest.test_worker_denies_st_worker_control_calls tests.test_approve_hook.ApproveHookTest.test_monitor_denies_fr013_control_commands.
- [X] T003 [P] [US1] In tests/test_worker_rules.sh add the item `` `adopt` `` to the W5 row (:288), set the W15 phrase (:38) to the US1 version of C5.3 item 4, and add rows AD1 and C4A of C6 to the first table. Expect FAIL only on `W5 items`, `W15`, `AD1` and `C4A`. Owns: `tests/test_worker_rules.sh`. Test: bash tests/test_worker_rules.sh.
- [X] T004 [P] [US1] In tests/test_on_demand.sh add the `#153 adopt` row of C6 to the `#17` phrases block (:242-283). Expect FAIL only on `#153 adopt`. Owns: `tests/test_on_demand.sh`. Test: bash tests/test_on_demand.sh.

---

## Phase 4: User Story 1 build - adopt (Priority: P1) 🎯 MVP

**Goal**: a hand-started or resumed pane session becomes a roster worker with all checks.

**Independent Test**: quickstart.md section 1.

- [X] T005 [P] [US1] In scripts/st-worker.sh build `adopt` as plan.md "Design, US1" steps 1 to 4 and C1 say: usage line, command case, option parse, required options, the worker block (always for `adopt`; the autonomous entry only with `--autonomous`), task-file check, roster parse for `start` and `adopt`, and the new `adopt)` branch with its checks (refusals A1 to A21 of C1.2), writes, renames, subshell check and undo. Move the remote autonomous entry block of `start` (:420-423) into one helper that `start` and `adopt` call. Make the function `guardjson` of C4 (steps 1, 2 and 4, no `push: auto` part yet) and call it from `start` in place of :402-403 and from `adopt`. Owns: `scripts/st-worker.sh`. Test: bash tests/test_st_worker.sh.
- [X] T006 [P] [US1] In hooks/st-approve.py add `"adopt"` to `RISKY` (:17). Do not change `MONITOR_SUBS`. Owns: `hooks/st-approve.py`. Test: python3 -m unittest tests.test_approve_hook.ApproveHookTest.test_worker_denies_st_worker_control_calls tests.test_approve_hook.ApproveHookTest.test_monitor_denies_fr013_control_commands.
- [X] T007 [P] [US1] In skills/st-worker/SKILL.md change the never list of line 45 and add step 13 after step 12, as C5.1 says. Rows W15 and C4A of `tests/test_worker_rules.sh` belong to T008 and T009 and can be red while they run. Owns: `skills/st-worker/SKILL.md`. Test: bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_state.sh && bash tests/test_worker_rules.sh 2>&1 | grep -cxE 'ok   W5 items|ok   AD1|ok   O1 never list once' | grep -qx 3 && bash tests/test_worker_rules.sh 2>&1 | grep '^FAIL' | grep -cvxE 'FAIL W15|FAIL C4A' | grep -qx 0 && bash tests/test_pin_unique.sh test_worker_rules.sh 2>&1 | grep -qx 'ok   pin rows'.
- [X] T008 [P] [US1] In README.md line 311 make the C5.3 item 4 change. Owns: `README.md`. Test: bash tests/test_worker_rules.sh 2>&1 | grep -qx 'ok   W15'.
- [X] T009 [P] [US1] In docs/harness/model/skills-tools.c4:160 set the label of C5.4 (text only, no new element or relation), then make docs/harness/README.md again with `npx -y likec4@1.60.0 export markdown docs/harness`. Owns: `docs/harness/model/skills-tools.c4`, `docs/harness/README.md`. Test: bash tests/test_harness_model.sh && bash tests/test_worker_rules.sh 2>&1 | grep -qx 'ok   C4A'.

**Checkpoint**: quickstart.md section 1 passes.

---

## Phase 5: User Story 2 - autonomous-on reply (Priority: P2)

**Goal**: the on reply says what the mode covers (D192).

**Independent Test**: quickstart.md section 2.

- [X] T010 [P] [US2] Test first, then build, in one task: in tests/test_worker_rules.sh add rows AU12, AU12a and AU13 of C6 to the first table after AU3, and run `bash tests/test_worker_rules.sh` to see FAIL on `AU12`, `AU12a` and `AU13` only. Then in skills/st-autonomous/SKILL.md step 2 replace the reply as C5.2 says (step 2 stays one line), and in README.md line 120 add the sentence of C5.3 item 1 at the end. Owns: `tests/test_worker_rules.sh`, `skills/st-autonomous/SKILL.md`, `README.md`. Test: bash tests/test_worker_rules.sh && bash tests/test_pin_unique.sh test_worker_rules.sh.

---

## Phase 6: User Story 3 base - `autonomous_live` (Priority: P3)

**Purpose**: the one autonomous test that the approve hook and the git guard both call (D189).

- [X] T011 [P] [US3] Add `test_autonomous_live_is_one_function` to class `ApproveHookTest` in tests/test_approve_hook.py. Load `hooks/st-approve.py` with `importlib.util.spec_from_file_location`, as `hooks/st-git-guard.py:46-53` does, and check `autonomous_live(root)` against C2.3: true for `self.root` of `setUp`; true for `self.make_linked("lk", "S1")`; false after `remove(os.path.join(self.auto, "S1"))`; false when `.stratum/approve/session` holds `a.b`; false when `.stratum/approve` is a symlink to a real folder that holds `session`; false when the main checkout's `.stratum/autonomous` is a symlink to a folder that holds `S1`; false for a new `git init` repo with no `.stratum`. It fails now: the function does not exist. Owns: `tests/test_approve_hook.py`. Test: python3 -m unittest tests.test_approve_hook.ApproveHookTest.test_autonomous_live_is_one_function.
- [X] T012 [US3] In hooks/st-approve.py add `autonomous_live(root)` (C2.3) with the lines of `request()` :293-306, and make `request()` call it. `request()` keeps `root = find_root(cwd)` and its `approve` path for the rest of its work. Runs after T011. Owns: `hooks/st-approve.py`. Test: python3 tests/test_approve_hook.py.

**Checkpoint**: `autonomous_live` exists and every approve hook test is green.

---

## Phase 7: User Story 3 tests - no-key push (Priority: P3)

**Goal**: tests for D188 to D191 that fail now.

- [X] T013 [P] [US3] In tests/test_git_guard.py add class `WorkerPushTest` with its fixture helper, its `run_guard` and tests 1 to 4 of C8. Expect tests 1, 2 and 4 to fail. Owns: `tests/test_git_guard.py`. Test: python3 -m unittest tests.test_git_guard.WorkerPushTest.
- [X] T014 [P] [US3] In tests/test_approve_hook.py set `DENY_REASON` (:18) to the C3 reason and add tests 1 to 4 of C9. The new reason makes every deny test red until T018. Expect test 1 to fail. Owns: `tests/test_approve_hook.py`. Test: python3 -m unittest tests.test_approve_hook.ApproveHookTest.test_worker_denies_guard_file_writes tests.test_approve_hook.ApproveHookTest.test_worker_reads_guard_file tests.test_approve_hook.ApproveHookTest.test_orchestrator_guard_file_write_is_silent tests.test_approve_hook.ApproveHookTest.test_push_stays_on_the_never_list.
- [X] T015 [P] [US3] In tests/test_st_worker.sh add rows `PK1`, `PK2`, ... (C4) after row B8 (:1505): `start "${oargs[@]}"` with no main file gives exactly `{commit:"auto",branch:"repo-t004",push:"auto"}`; with the main file `{"push":"auto","force_push":"deny"}`, `start "${oargs[@]}"` gives `{force_push:"deny",commit:"auto",branch:"repo-t004",push:"auto"}`; an empty main file with `oargs` gives `{commit:"auto",branch:"repo-t004",push:"auto"}`; `axrun` (`STUB_SSH_EXEC=1`) gives a `$rw/.stratum/git-guard.json` with `push` `auto`. Remove the main file after each row. Also add the C5.5 sentence at the end of the rule 4 pin (:268, D202). Expect FAIL on every `PK` row, on `S1 brief has the five team rules` and on `R1 brief on ssh stdin`, and no other FAIL. Owns: `tests/test_st_worker.sh`. Test: bash tests/test_st_worker.sh.
- [X] T016 [P] [US3] In tests/test_worker_rules.sh set W15 to the US3 version of C5.3 (items 4 and 5), add rows PU1 to PU5 and C4B of C6 to the first table, and row PUG to the "gone" table (:342). Expect FAIL only on `W15`, `PU1`, `PU2`, `PU3`, `PU4`, `PU5`, `C4B` and `PUG gone`. Owns: `tests/test_worker_rules.sh`. Test: bash tests/test_worker_rules.sh.

---

## Phase 8: User Story 3 build - no-key push (Priority: P3)

**Goal**: an autonomous worker pushes its own branch with no question; every other push keeps the rule of today.

**Independent Test**: quickstart.md section 3.

- [X] T017 [P] [US3] In hooks/st-git-guard.py build C2.1 and C2.2 as plan.md "Design, US3" item 4 says: bind `autonomous_live` in the load `try` (`None` on a load error); pass `only` (the push is the whole command, C2.1 condition 0) from the main loop to `check()`, and `bare` from `check()` to `judge()`; add `own_push(args, gitdir)` and use it in the push branch after the delete and force checks; add the `remote` branch. Read `push` from `GUARD` only, never through `mode()`. Owns: `hooks/st-git-guard.py`. Test: python3 -m unittest tests.test_git_guard.WorkerPushTest tests.test_git_guard.GitGuardTest.
- [X] T018 [P] [US3] In hooks/st-approve.py set `REASON` to the C3 reason and add the guard-file lock of C3 to `lock2()`: the Edit-tool path check apart from `locked_path`, and the read test for a Bash command whose normalized words name `git-guard.json`, both in lower case (D201). Owns: `hooks/st-approve.py`. Test: python3 -m unittest tests.test_approve_hook.ApproveHookTest.test_worker_denies_guard_file_writes tests.test_approve_hook.ApproveHookTest.test_worker_reads_guard_file tests.test_approve_hook.ApproveHookTest.test_orchestrator_guard_file_write_is_silent tests.test_approve_hook.ApproveHookTest.test_push_stays_on_the_never_list tests.test_approve_hook.ApproveHookTest.test_worker_denies_approve_and_autonomous_writes tests.test_approve_hook.ApproveHookTest.test_worker_denies_file_tools_on_approve_and_autonomous.
- [X] T019 [P] [US3] In scripts/st-worker.sh give `guardjson` its `<auto>` argument (C4 step 3: set `push: auto` only when it is not empty) and make `start` pass `$auto`. Add the C5.5 sentence at the end of brief rule 4 (:383, D202). No other line changes. Owns: `scripts/st-worker.sh`. Test: bash tests/test_st_worker.sh 2>&1 | awk '/^ok   PK/{k++} /^ok   S1 brief has the five team rules/{s++} /^ok   R1 brief on ssh stdin/{r++} /^FAIL PK/ || /^FAIL S1 / || /^FAIL R1 /{f++} END{exit f || !k || !s || !r}'.
- [X] T020 [P] [US3] In README.md make the C5.3 changes of items 2, 3 and 5. Owns: `README.md`. Test: bash tests/test_worker_rules.sh 2>&1 | grep -cxE 'ok   W15|ok   PU1|ok   PU2|ok   PU3|ok   PU4|ok   PU5|ok   PUG gone' | grep -qx 7.
- [X] T021 [P] [US3] In docs/harness/model/hooks.c4:52 set the summary of C5.4 (text only), then make docs/harness/README.md again with `npx -y likec4@1.60.0 export markdown docs/harness`. Owns: `docs/harness/model/hooks.c4`, `docs/harness/README.md`. Test: bash tests/test_harness_model.sh && bash tests/test_worker_rules.sh 2>&1 | grep -qx 'ok   C4B'.

**Checkpoint**: when T017 to T021 are done, run the three whole files, each to exit 0: `python3 tests/test_git_guard.py`, `python3 tests/test_approve_hook.py`, `bash tests/test_st_worker.sh`. Then quickstart.md sections 3 and 4 pass.

---

## Phase 9: Polish & Cross-Cutting Concerns

- [ ] T022 Operator checks W4 (live push) and live adopt, gate: the first release that ships this change. They need a live herdr, a live remote and the user, after the merge to main. T022 is given to the orchestrator: do not run it, and name it on the Open line of result.md. Steps and expected results: quickstart.md section 6. Owns: none. Test: the steps of quickstart.md section 6, run by the user.
- [X] T023 Run the full suite once, after every other task. Owns: none. Test: f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f.
- [X] T024 Review fix round (brief round 2): the 11 Codex review fixes, each test first, D211 to D221 (pane key, submodule keys, project guard file for `git remote`, whole-text push, bare read tools, adopt A27 and A28, hard links, undo line, symlinked `result.md`, followup with no `brief.md`, saved-machine repo path). Owns: the round 2 Owns list of brief.md. Test: the T023 command.
- [X] T025 Last review fix round (brief round 3): the 8 fixes, each test first, D222 to D229 (comment, ANSI-C and substitution quotes in both hook readers, pinned push `url`, receivepack and sshCommand, zsh-safe request check, unreadable or bad marker and guard file, roster-only marker id, `result.md` refusal at adopt, regular-file check in `watch` and remote `result`, isolated test git config), and the known limits of D230. Owns: the round 3 Owns list of brief.md. Test: the T023 command.
- [X] T026 Regression round (brief round 4): the research autonomous check and the advisor file path no longer ask the git guard (D231), each with a guard test, and the known limits of D232. Owns: the round 4 Owns list of brief.md. Test: the T023 command.

---

## FR coverage

| FR | Test task (fails first) | Build task |
|----|-------------------------|------------|
| FR-001 | T001 (success, answer, wait, result, close, quoting) | T005 |
| FR-002 | T001 (refusals A1 to A21, D185 undo, rename failure); review rows ADP70 to ADP76 (A22 to A26, D209) | T005 |
| FR-003 | T001 (saved machine rows) | T005 |
| FR-004 | T002 (`RISKY`, monitor), T003 (W5, W15) | T006, T007, T008 |
| FR-005 | T004, T003 (AD1) | T007 |
| FR-006 | T010 (rows first) | T010 |
| FR-007 | T015 (`push: auto` rows), T001 (adopt writes no `push`; GJ1: plain `start` drops a copied `push`) | T019, T005 |
| FR-008 | T013 (tests 1 and 2, test 3 whole-command cases of D197), T011, T015 (rule 4 pin, D202) | T017, T012, T019 |
| FR-009 | T013 (test 3) | T017 |
| FR-010 | T013 (test 4) | T017 |
| FR-011 | T014 (with the lower-case cases of D201) | T018 |
| FR-012 | T014 (test 4), O1 and W5 "Never approve a push" kept | no change |
| FR-013 | T016 (PU1 to PU5, PUG, C4B) | T020, T021 |

## Dependencies & Execution Order

### Phase Dependencies

- Phases run in order: 3, 4, 5, 6, 7, 8, 9. Phases 1 and 2 have no task.
- In Phase 6, T012 runs after T011.
- Phase 8 needs Phase 6 (`autonomous_live`).
- T022 waits for the merge to main. T023 is last.

### User Story Dependencies

- Every pair of stories shares a file, so no stories run at the same time. Shared files: `README.md` and `tests/test_worker_rules.sh` (US1, US2, US3); `scripts/st-worker.sh`, `tests/test_st_worker.sh`, `hooks/st-approve.py`, `tests/test_approve_hook.py` and `docs/harness/README.md` (US1, US3).
- Order: US1 (P1), then US2 (P2), then US3 (P3). US1 and US2 do not wait for the `autonomous_live` refactor. Each story is still testable on its own with its quickstart section.

### Within Each Phase

- Every task in Phases 3, 4, 5, 7 and 8 is `[P]`: one task per file, no result of another task in the phase.
- In Phases 4 and 8 a row of a sibling task in `tests/test_worker_rules.sh` can be red while that task runs. The Test commands above check only the task's own rows.
- In Phase 8, the hook tests load the other hook at run time (`hooks/st-git-guard.py` loads `hooks/st-approve.py`), and `tests/test_st_worker.sh` runs `hooks/st-approve.py`. The task Test commands are narrow. The phase checkpoint runs the three whole files when all five tasks are done.

### Parallel Opportunities (waves)

| Wave | Phase | Tasks at the same time |
|------|-------|------------------------|
| 1 | 3 | T001, T002, T003, T004 |
| 2 | 4 | T005, T006, T007, T008, T009 |
| 3 | 5 | T010 |
| 4 | 6 | T011 (T012 after it) |
| 5 | 7 | T013, T014, T015, T016 |
| 6 | 8 | T017, T018, T019, T020, T021 |
| 7 | 9 | T023 (T022 after the merge) |

## Parallel Example: User Story 3

```bash
# Wave 5, tests:
Task: "WorkerPushTest in tests/test_git_guard.py"
Task: "guard file lock tests in tests/test_approve_hook.py"
Task: "PK rows in tests/test_st_worker.sh"
Task: "W15, PU and C4B pins in tests/test_worker_rules.sh"

# Wave 6, build:
Task: "own-branch push and remote rule in hooks/st-git-guard.py"
Task: "REASON and guard file lock in hooks/st-approve.py"
Task: "push: auto in guardjson in scripts/st-worker.sh"
Task: "push text in README.md"
Task: "git guard summary in docs/harness/model/hooks.c4 and the page"
```

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phases 3 and 4.
2. Check quickstart.md section 1. `adopt` works with no push change.

### Incremental Delivery

1. US1: adopt (MVP).
2. US2: the reply text.
3. US3: the `autonomous_live` refactor, then the no-key push. It is last, because it changes access rules.
4. T023, then the PR. T022 after the merge, before the first release.

## Notes

- 23 tasks. US1: 9 (T001 to T009). US2: 1 (T010). US3: 11 (T011 to T021). Polish: 2 (T022, T023). Fix round 2 (D197 to D201) added test cases and refusals inside the existing tasks, and no task or wave.
- No task changes `agents/st-monitor.md`, `specs/022-worker-monitors/contracts/monitor-agent.md`, `skills/st-status/SKILL.md`, `docs/harness/atlas/data.mjs` or `.claude-plugin/plugin.json`.
