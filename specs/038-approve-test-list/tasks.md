---

description: "Task list for 038 approve-hook test allow list"
---

# Tasks: Approve-hook test allow list (issue #161 P3, L5)

**Input**: `specs/038-approve-test-list/` (spec.md, decisions.md, plan.md, research.md, data-model.md, contracts/interfaces.md, quickstart.md)

**Tests**: every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command. A test task's `Test:` command is the red run; the task names the green command that replaces it in the build task. Run each test file once before its test task: if it is not green on the base, stop and report.

**Negative control (SC-001)**: each new case ID is marked NEW (red on the base, green after the build) or KEPT (green on the base: it pins behavior of today or a guard that exists). The test task runs its red command before the build and checks that each NEW case fails. KEPT cases are not new rules and are outside SC-001: TL8 is green on the base for its D13 rows because lock 2 exists (its D14, D16, D17 and D18 rows are NEW), TL9 is the negative control for all TL8 rows (D12 condition), TL10 pins commands that lock 2 must keep letting through, and TL11 pins a grant-lock deny of today; TW7 and TW9 are green because `st-worker.sh` already refuses a line break for `start` and `followup` (research.md R11).

**Exact strings**: contracts C1 to C12 and C3b in `contracts/interfaces.md`. Tests and code use them word for word.

**Case IDs**: new Python test method names start with `test_tl` and hold the case ID (`test_tl1_...`); new `check` labels in `tests/test_st_worker.sh` start with `TW<n>`; new pin IDs in `tests/test_worker_rules.sh` are `TD<n>`. Grep that each is unused first.

**Environment in tests**: hook tests run the hook with `CLAUDE_PROJECT_DIR` removed (as `run_hook` does today).

**Cross-lane test**: `tests/test_st_worker.sh` runs `hooks/st-approve.py` through `scripts/st-worker.sh` (`--worker` at line 100, `--render` at line 365, `--never` at line 813) and through its own `--render` calls (lines 1850-1851). So a worker-lane run can go red because of a hook-lane change. When a worker-lane test (T006, T010, T012) is red only in checks that reach the hook, wait until the hook-lane task beside it (T005 or T009) is green, then run that test again before you call it red. T014 stays the final gate.

**Builder rules**: smallest change; no explanatory comments in code; match the style around the change; a known shortcut gets a `ponytail: <limit>, <when to upgrade>` comment. No `Test:` line or command you run may name `.stratum/approve`, `.stratum/autonomous`, `.stratum/worker`, or `st-worker.sh` with a control word (lock 2 denies it in a worker session); tests make those paths inside the test file. Never put a heredoc and `git ... commit` in one Bash command.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[lock]**: none. Each test file uses its own temp folder.
- **[screen]**: none. The feature makes no page or view.
- The operator check T015 names its gate (the first release); quickstart.md Q3 carries the same gate.

---

## Phase 1: Setup

- [X] T001 Baseline: on the branch base, run each test file this feature touches or that greps a touched skill, one at a time. Each must exit 0. If one does not, stop and report it. This task changes no file. Test: python3 tests/test_approve_hook.py && bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_lock_rules.sh && bash tests/test_state.sh && bash tests/test_pin_unique.sh && bash tests/test_harness_model.sh && python3 tests/test_git_guard.py && python3 tests/test_phase_hook.py.

---

## Phase 2: Foundational

None. US1 holds the stored test that the other stories do not need.

---

## Phase 3: User Story 1 tests (red) - Only the round's test command reaches the orchestrator (P1)

**Goal**: pins for FR-001 to FR-008, FR-011 and the US1 part of FR-012.

**Independent Test**: `python3 tests/test_approve_hook.py`, `bash tests/test_st_worker.sh`, `bash tests/test_worker_rules.sh`, `bash tests/test_on_demand.sh`.

- [ ] T002 [P] [US1] Hook pins in tests/test_approve_hook.py (FR-005, FR-006, FR-007, FR-008).
  - Helpers: `make_approve` gets `test="bash tests/x.sh\n"` and writes it to `<folder>/.stratum/approve/test` (`None` writes no file). `run_hook`, `pre` and `pre_bash` get `hook=HOOK` and run that file. Remove the `dropped` file before each case that reads it, as `test_dropped_names_the_rule_that_refused_a_commit` does.
  - Existing tests to change (they assume any command is sent):
    - `test_non_ascii_command_is_sent_under_cp1252`: store `echo café > notes.txt\n` first.
    - `test_test_runners_are_sent`: replace with TL3 and TL4 below.
    - `test_test_lock_from_the_plugin_root_is_judged_by_its_rest`: its two sent forms are not the D3 form; assert them silent, keep its silent rows, and add the D3 form as sent.
    - `test_quoted_hash_commit_and_commented_command_are_sent`: store `pytest # note\n` before its first assert.
  - New cases (each Bash case is a PermissionRequest in the default setup unless it says so):
    - TL1 NEW: `bash tests/x.sh` is sent. `python3 -c 'print(1)'` is silent, and `dropped` reads `["not-test", "", "python3 -c 'print(1)'"]`.
    - TL2 NEW: `bash <LOCK_SH> -- bash -c 'bash tests/x.sh'` is sent. `bash <LOCK_SH> -- bash -c "bash tests/x.sh"` (double quotes, D15) and `bash <LOCK_SH> -- bash -c 'bash tests/x.sh' > out.txt` are silent with `not-test`.
    - TL3 NEW: each is silent with a `not-test` `dropped` line: `node build.js`, `bash tests/y.sh`, `cd x && bash tests/x.sh`, `bash tests/x.sh | tail`, `bash tests/x.sh 2>&1`, `bash tests/x.sh; true`, `bash <LOCK_SH> --timeout 60 -- bash -c 'bash tests/x.sh'`, `bash <LOCK_SH> --name t -- bash -c 'bash tests/x.sh'`, `bash <LOCK_SH> -- bash tests/x.sh`, `<LOCK_SH> -- bash -c 'bash tests/x.sh'`, `bash scripts/st-lock.sh -- bash -c 'bash tests/x.sh'`, and each command of `TEST_RUNNERS`.
    - TL4 NEW: each `TEST_RUNNERS` command is sent when it is the stored test. With the store missing, `""`, `"\n"`, `"  \n"`, `"bash tests/x.sh\nbash tests/x.sh\n"` or `"bash tests/x.sh\nx"`: `bash tests/x.sh` and its D3 lock form are silent with `not-test` (FR-007).
    - TL5 NEW: store `bash tests/x.sh 'a b'\n`. `bash tests/x.sh 'a b'` and `bash <LOCK_SH> -- bash -c 'bash tests/x.sh '\''a b'\'''` (each `'` of the test written as `'\''`, contract C2) are sent; `bash <LOCK_SH> -- bash -c "bash tests/x.sh 'a b'"` (double quotes) and `bash tests/x.sh 'a  b'` (two spaces) are silent with `not-test`.
    - TL6 NEW: store `git push\n`, then `cat ../other/f\n`, then `cat .env\n`: that same command is silent, and `dropped` holds `not-test` (US1 scenario 9; research.md R3).
    - TL8 KEPT for the D13 rows, NEW for the D14 rows (lock 2): in `make_worker()`'s worktree, PreToolUse gives the lock-2 deny (`assertDenied`) for each of: `self.edit_inputs(p)` (Edit, Write, MultiEdit, NotebookEdit) for `p` in `.stratum/approve/test`, `./.stratum/approve/test` and the absolute `<wt>/.stratum/approve/test`; and Bash `echo x > .stratum/approve/test`, `printf 'x\n' >> .stratum/approve/test`, `echo x | tee .stratum/approve/test`, `cp /dev/null .stratum/approve/test`, `mv x .stratum/approve/test`, `sed -i s/a/b/ .stratum/approve/test`, `rm .stratum/approve/test`, `rm -f ./.stratum/approve/test`, `echo x > <wt>/.stratum/approve/test`, `cd .stratum/approve && echo x > test` (all KEPT); and the D14 rows (NEW, contract C3b): `cd .stratum && echo x > approve/test`, `echo x > .stratum/appr*/test`, `echo x > .stratum/{approve,x}/test`, `ln -s .stratum s && echo x > s/approve/test`; the D16 rows (NEW): `echo x > approve/test` with the hook's cwd `<wt>/.stratum` (a `cd .stratum` in an earlier call), `echo x > s/approve/test` with `<wt>/s` a symlink to `.stratum` made in the test setup (`os.symlink(".stratum", <wt>/s)`, an `ln -s` in an earlier call); the D18 rows (NEW): `echo x > .stratum/$'approve'/test`, `echo x > .stratum/$'\x61pprove'/test` and `echo x > .stratum/$'\141pprove'/test` (in Python source, write each backslash as `\\`); the D17 row (NEW): `ls .stratum/*`. Keep the list in one module constant, `LOCK2_TEST`; its Bash rows are `(folder, command)` pairs, where `folder` is the hook's cwd under the worktree (`""` for the worktree itself). A probe of the base hook in this setup gave no deny for each NEW row and the lock-2 deny for each KEPT Bash row.
    - TL9 KEPT (negative control for TL8, quickstart Q2): copy `HOOK` to `<tmp>/plug/hooks/st-approve.py`; in the copy replace `def lock2(data, cwd):\n` with that line plus `    return False\n`, and assert the text held it exactly once. Run every `LOCK2_TEST` case, the D14, D16 and D17 rows too, with the same cwd and the same `<wt>/s` symlink, against the copy only: exit 0 with empty stdout (no deny). Do not run the real hook again in TL9: TL8 already checks that it denies.
    - TL10 KEPT (lock 2 must not over-match, contract C3b): in `make_worker()`'s worktree, PreToolUse with the real hook gives exit 0 and empty stdout for each of `ls .stratum`, `cat .stratum/state.json`, `bash tests/test_st_worker.sh`, `grep -r approve src`, `ls src/*`, `cat .stratum/state.json && ls src/*` (D17), `printf $'a\tb\n'` (D18: `$'` with no `.stratum`). Keep the list in one module constant, `LOCK2_SILENT`.
    - TL11 KEPT (grant lock, D17): in `make_worker()`'s worktree, `echo x > .stratum/*/test` gets the grant-lock deny (`assertDenied(..., GRANT_REASON)`): `grant_lock()` runs before lock 2 (hook line 578) and already denies it on the base. It is not in `LOCK2_TEST`, because the TL9 copy still denies it.
  - Red run before T005: `python3 tests/test_approve_hook.py -k test_tl` exits 1 (TL1 to TL6 fail, TL8 fails on its four D14 rows, two D16 rows, three D18 rows and one D17 row; TL9, TL10 and TL11 pass). Green command in T005: `python3 tests/test_approve_hook.py`.
  Owns: `tests/test_approve_hook.py`. Test: python3 tests/test_approve_hook.py -k test_tl.
- [ ] T003 [P] [US1] Worker pins in tests/test_st_worker.sh (FR-001 to FR-004, FR-011).
  - Existing pins to change: `adoptusage` greps the new adopt form of C5; add `--test "$testcmd"` to every `adopt` call that passes `--autonomous --task` (find them with `grep -n -- '--autonomous --task' tests/test_st_worker.sh`). ADP62, ADP63 and ADP65 stay usage errors.
  - New checks:
    - TW1 NEW: local `start` with `--autonomous`: `$lw/.stratum/approve/test` holds `$testcmd` and has one line.
    - TW2 NEW: saved-machine autonomous `start` (the PK4 setup with `STUB_SSH_EXEC=1`): `$rw/.stratum/approve/test` holds `$testcmd`.
    - TW4 NEW: ADP14 (`adopt --autonomous --task --test "$testcmd"`): the store holds `$testcmd`. Same for the saved-machine ADP67 run.
    - TW5 NEW: `adopt --autonomous --task "$task"` with no `--test`: `adoptusage`.
    - TW6 NEW: `adopt --autonomous --task "$task" --test $'a\nb'` (autonomous entry set): `adoptrej` with exit 1 and `Test command must be one line with no ( or ).`
    - TW7 KEPT: `start ... --autonomous --test $'a\nb'`: exit 1, the same line, no worktree made.
    - TW8 NEW: the FU6 setup plus a store of `$testcmd`, then `followup T004 --task "$round" --test 'bash tests/other.sh'`: exit 0; the store holds only `bash tests/other.sh` (one line).
    - TW9 KEPT: the same setup, `followup ... --test $'a\nb'`: exit 1, the one-line message; store, brief.md and result.md unchanged; `never 0 0`.
    - TW10 NEW: `mk`, then an approve folder with `session` and a store of `$testcmd` in `$lw`, then `goal T004 --test 'bash tests/other.sh'`: exit 1, `Test command differs from the one stored for worker-t004. Goal refused.`, `never 0 0`.
    - TW11 KEPT: the same worker, `goal T004 --test "$testcmd"`: one `agent prompt` call.
    - TW12 NEW: an approve folder with no `test` file: `goal T004 --test "$testcmd"` exits 1 with the TW10 line, `never 0 0`.
    - TW13 NEW: the brief of an autonomous `start` holds the C7 line once (`grep -cxF`); the brief of a `start` without `--autonomous` holds it zero times.
  - Red run before T006: `bash tests/test_st_worker.sh` exits 1 (the TW NEW checks and the changed ADP checks fail, since the base `adopt` refuses `--test`). Green command in T006: the same command, exit 0.
  Owns: `tests/test_st_worker.sh`. Test: bash tests/test_st_worker.sh.
- [X] T004 [P] [US1] Doc pins in tests/test_worker_rules.sh and tests/test_on_demand.sh (FR-012, US1 part).
  - W15 NEW: the phrase becomes only `In autonomous build mode a worker's permission prompt goes to the orchestrator, which approves only the worker's test command`.
  - W15c NEW (advisor AF2): like D1 at tests/test_worker_rules.sh:366, `diff` the README.md line that starts `- **Autonomous build mode.** ` with the line in the ```` ```text ```` block under `## C8.` of `specs/038-approve-test-list/contracts/interfaces.md`, read with `awk` at run time. The test holds no copy of the C8 text. It prints `ok   W15c ...` or `FAIL W15c ...` and sets `fail=1`.
  - W3b NEW: in its items row, replace `a test|a lint` with `the worker's test command|in the test lock form`.
  - TD1 NEW, gone table: `README.md|which approves only a test, a lint`.
  - TD2 NEW: `specs/010-workflow-overhaul/spec.md|small and safe (its test command,`.
  - TD3 NEW: `specs/010-workflow-overhaul/spec.md|worker's test command word for word (feature 038)`.
  - TD4 NEW, gone table: `specs/010-workflow-overhaul/spec.md|a lint`.
  - TD5 NEW: `skills/st-worker/SKILL.md|kept the command out`.
  - TD7 NEW: `docs/harness/model/hooks.c4|a request only for the worker test command`.
  - TD8 NEW: `docs/harness/model/data.c4|the session id and the test command`.
  - TD9 NEW: `docs/harness/model/scripts.c4|owns, session and test files`.
  - TD10 NEW, gone table: `skills/st-worker/SKILL.md|(a test, a lint,`.
  - `#153 adopt` row of tests/test_on_demand.sh NEW: `bash <plugin root>/scripts/st-worker.sh adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file> --test <cmd>]`.
  - Pins on `skills/` and `agents/` stay at 5 words or less and on one line (`tests/test_pin_unique.sh`).
  - Red run before T007: `bash tests/test_worker_rules.sh && bash tests/test_on_demand.sh` exits 1. Green command in T007: the T007 `Test:` line.
  Owns: `tests/test_worker_rules.sh`, `tests/test_on_demand.sh`. Test: bash tests/test_worker_rules.sh && bash tests/test_on_demand.sh.

---

## Phase 4: User Story 1 build (green). Each task starts after its own red run (T005 after T002, T006 after T003, T007 after T004), not after all of Phase 3

- [ ] T005 [P] [US1] Build the hook rule in hooks/st-approve.py (C1, C2, C3b): add `stored_test(root)` and the match of C2 in `request()`. A non-commit Bash command that gets no request writes `drop(root, "not-test", "", command)` and nothing to stdout. Commits and Edit tools keep today's path. In the Bash branch of `lock2()`, add the three C3b changes (the D18 `$'` rule on the raw command text, the real-path check with `locked_path()`, the split-name rule with the D17 letterless-glob limit) and keep every rule of today; put them inside `lock2()` so the TL9 copy turns them off too. Reuse `GLOB`, `fnmatch`, `locked_path()` and the `.stratum` part test of `grant_lock()` (line 165). Change the ponytail comment above `lock2()` (line 121) to the D19 limit, in the form `ponytail: <limit>, <when to upgrade>`: lock 2 is a text check, not a wall; run-time paths (a variable or command output), escape codes that spell `.stratum`, brace splits inside a name, interpreters and a Grep over the whole root get past it; only OS isolation (a sandbox) is a real wall, move there if workers turn hostile. Glob forms leave the limit. Depends on T002. Owns: `hooks/st-approve.py`. Test: python3 tests/test_approve_hook.py.
- [ ] T006 [P] [US1] Build the store in scripts/st-worker.sh (C5, C6, C7): the usage text; `"adopt --test"`; the `adopt` check that `--autonomous` needs `--task` and `--test`; the one-line check for autonomous `adopt`; the store write in local `start`, the remote `start` string and the `adopt` string; the `followup` replace; the `goal` check right after `find_worker`; the C7 brief line when `--autonomous` is set. Depends on T003. Owns: `scripts/st-worker.sh`. Test: bash tests/test_st_worker.sh.
- [X] T007 [P] [US1] Update the docs (C8, C9 a to c, C11, C12): README.md (only the autonomous build mode bullet), skills/st-worker/SKILL.md, specs/010-workflow-overhaul/spec.md, docs/harness/model/data.c4, docs/harness/model/hooks.c4, docs/harness/model/scripts.c4. Then rebuild the page: `rm docs/harness/README.md && npx -y likec4@1.60.0 export markdown docs/harness`. Depends on T004. Owns: `README.md`, `skills/st-worker/SKILL.md`, `specs/010-workflow-overhaul/spec.md`, `docs/harness/model/data.c4`, `docs/harness/model/hooks.c4`, `docs/harness/model/scripts.c4`, `docs/harness/README.md`. Test: bash tests/test_worker_rules.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_lock_rules.sh && bash tests/test_state.sh && bash tests/test_pin_unique.sh && bash tests/test_harness_model.sh.

**Checkpoint**: US1 works on its own when T005, T006 and T007 are all green: the stored test goes to the orchestrator, nothing else does.

---

## Phase 5: User Story 2 - A commit request holds only git add and git commit (P1). Starts when T005 is green

**Goal**: FR-009. **Independent Test**: `python3 tests/test_approve_hook.py -k test_dropped_names_the_rule_that_refused_a_commit`.

- [ ] T008 [P] [US2] Pins in tests/test_approve_hook.py: add `DROPS` rows, each NEW (sent on the base):
  - `("segment", "make", "make build && git commit -m x", {})`
  - `("segment", "bash", "bash tests/x.sh && git commit -m x", {})`
  - `("segment", "env", "env git commit -m x", {})`
  - `("segment", "FOO=1", "FOO=1 git commit -m x", {})`
  - `("segment", "./git", "./git add src/a.py && ./git commit -m x", {})` (a worker-made `./git` script; an absolute `/usr/bin/git` is already stopped by the path check)
  - `test_own_commit_is_sent_with_branch_and_staged` (US2 scenario 1) and `test_comment_quotes_do_not_hide_a_commit_command` stay as they are (KEPT).
  - Red run before T009: `python3 tests/test_approve_hook.py -k test_dropped_names_the_rule_that_refused_a_commit` exits 1. Green command in T009: `python3 tests/test_approve_hook.py`. Depends on T005. Owns: `tests/test_approve_hook.py`. Test: python3 tests/test_approve_hook.py -k test_dropped_names_the_rule_that_refused_a_commit.
- [ ] T009 [P] [US2] Build C3 in hooks/st-approve.py `commit_check()`: after the segment loop, before the branch read, drop with rule `segment` and the first word of the first segment whose first word is not exactly `git`. Depends on T008. Owns: `hooks/st-approve.py`. Test: python3 tests/test_approve_hook.py.

**Checkpoint**: US2 works on its own.

---

## Phase 6: User Story 3 tests (red) - A silent hook really means the user answers (P1). Starts when T006 and T007 are green

**Goal**: pins for FR-010 and the US3 part of FR-012. **Independent Test**: `bash tests/test_st_worker.sh`, `bash tests/test_worker_rules.sh`.

- [ ] T010 [P] [US3] Pins in tests/test_st_worker.sh:
  - TW14 NEW: `mk`, then make `$lw/.stratum/approve`; pane with the dialog `"$rule"`, `Do you want to proceed?`, `❯ 1. Yes`, `  2. No, and tell Claude what to do differently (esc)`; `wait`, then `answer T004 --screen <hash> --keys 1`: exit 1, the C6 answer line for `worker-t004`, no `send-keys` call.
  - TW15 KEPT: the same worker and dialog, `--keys 2`: exit 0, `agent send-keys worker-t004 2` called.
  - TW16 NEW: the FU9 setup (`rfresh; xsetup; STUB_SSH_EXEC=1 rrun ... start "${rxargs[@]}"`), then make `$rw/.stratum/approve`, the TW14 dialog, `STUB_SSH_EXEC=1` `wait` and `answer T004 --machine laptop --screen <hash> --keys 1`: exit 1, the C6 answer line, no `send-keys` call.
  - TW17 KEPT (FR-010: the rerun text after a No still goes): `mk; states blocked working`, then make `$lw/.stratum/approve`; the pane shows no dialog (the prompt after a No); `answer T004 --text "run bash tests/x.sh again"`: exit 0, and `sendlog` shows `pane send-text` with that text, then `pane send-keys enter`, in the order the A3 check pins.
  - AN10 and AN14 (normal mode one-time yes, local and remote) stay as they are (KEPT, US3 scenario 3).
  - Red run before T012: `bash tests/test_st_worker.sh` exits 1 (TW14, TW16; TW15 and TW17 pass). Green command in T012: the same command, exit 0.
  Depends on T006 and T007. Owns: `tests/test_st_worker.sh`. Test: bash tests/test_st_worker.sh.
- [ ] T011 [P] [US3] Pins in tests/test_worker_rules.sh:
  - K15 NEW: add the item `worker in autonomous build mode` to its items row.
  - TD11 NEW: `skills/st-worker/SKILL.md|` + `` `answer` refuses it and sends ``.
  - TD12 NEW: `agents/st-monitor.md|and so does a permission`.
  - TD13 NEW: `agents/st-monitor.md|` + `` gets no yes: `answer` refuses ``.
  - D1 (agent file equals the contract block) stays (KEPT).
  - Red run before T013: `bash tests/test_worker_rules.sh` exits 1. Green command in T013: the T013 `Test:` line.
  Depends on T006 and T007. Owns: `tests/test_worker_rules.sh`. Test: bash tests/test_worker_rules.sh.

---

## Phase 7: User Story 3 build (green). Each task starts after its own red run (T012 after T010, T013 after T011)

- [ ] T012 [P] [US3] Build the refusal in scripts/st-worker.sh `answer` (C5 "autonomous worker", C6): when the chosen key is a one-time yes (`y` set), run `find_worker`, then refuse with the C6 line when the worktree has `.stratum/approve`. This check runs before the never check. "No" and `--text` do not reach it. Depends on T010. Owns: `scripts/st-worker.sh`. Test: bash tests/test_st_worker.sh.
- [ ] T013 [P] [US3] Update the docs (C9 d and e, C10): skills/st-worker/SKILL.md, agents/st-monitor.md, and the same text in the fenced block of specs/022-worker-monitors/contracts/monitor-agent.md. Depends on T011. Owns: `skills/st-worker/SKILL.md`, `agents/st-monitor.md`, `specs/022-worker-monitors/contracts/monitor-agent.md`. Test: bash tests/test_worker_rules.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_lock_rules.sh && bash tests/test_state.sh && bash tests/test_pin_unique.sh.

**Checkpoint**: US3 works on its own.

---

## Phase 8: Polish

- [ ] T014 Run quickstart.md Q1 and Q2 on the merged result of all stories. Expect each file exit 0 and TL9 `OK`. Changes no file. Test: python3 tests/test_approve_hook.py && bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_lock_rules.sh && bash tests/test_state.sh && bash tests/test_pin_unique.sh && bash tests/test_harness_model.sh && python3 tests/test_git_guard.py && python3 tests/test_phase_hook.py.
- [ ] T015 Operator check, **gate: the first release that ships this change**. The orchestrator runs quickstart.md Q3 (L1 to L4) after the build and before the PR merge, in a `claude --plugin-dir /home/hyuse/Desktop/stratum-161_p3` session with the user's own `/stratum:st-autonomous on`, and records the result in the PR body (SC-003). A builder does not run it; it goes on the Open line of `result.md`. Changes no file. Test: quickstart.md Q3 pass lines L1 to L4, read by the orchestrator.

---

## Dependencies & Execution Order

### Schedule by file lane

Work is scheduled per file lane. A task starts when the tasks it depends on are green, not when a whole phase ends.

- Hook lane: T002, then T005 (after its red run), then T008, then T009. T008 starts once T005 is green.
- Worker lane: T003, then T006 (after its red run). Docs lane: T004, then T007 (after its red run).
- US3: T010 and T011 start once both T006 and T007 are green (they share `tests/test_st_worker.sh`, `tests/test_worker_rules.sh` and the files those tests pin with US1). Then T012 after T010, and T013 after T011.
- T001 first. T014 after T009, T012 and T013. T015 after T014.
- Cross-lane: `tests/test_st_worker.sh` runs `hooks/st-approve.py`. A worker-lane run that is red only where it reaches the hook is run again once the hook-lane task beside it (T005 or T009) is green (see "Cross-lane test" above). T014 is the final gate.

### Task dependencies

- T005 needs T002. T006 needs T003. T007 needs T004.
- T008 needs T005. T009 needs T008.
- T010 and T011 need T006 and T007. T012 needs T010. T013 needs T011.
- The US1 checkpoint needs T005, T006 and T007 green.

### File ownership while tasks run at the same time

- No two tasks that can run at the same time own the same file. The hook lane (T005, T008, T009: `hooks/st-approve.py`, `tests/test_approve_hook.py`) owns no file of the worker and docs lanes (T006, T007, T010 to T013). It shares one run-time link with the worker lane: `tests/test_st_worker.sh` runs the hook (see "Cross-lane test").
- `tests/test_st_worker.sh` (T003, T010), `scripts/st-worker.sh` (T006, T012), `tests/test_worker_rules.sh` (T004, T011) and `skills/st-worker/SKILL.md` (T007, T013) each pass from one task to the next by the dependencies above, never at the same time.

### User Story Dependencies

- US1 shares files with both other stories: `hooks/st-approve.py` and `tests/test_approve_hook.py` with US2; `scripts/st-worker.sh`, `tests/test_st_worker.sh`, `tests/test_worker_rules.sh` and `skills/st-worker/SKILL.md` with US3.
- US2 and US3 share no files: they run at the same time.

### Parallel Opportunities

- T002, T003, T004 at the same time.
- T005, T006, T007 at the same time, each as soon as its own red run is done.
- T008 and T009 beside T006, T007 and T010 to T013.
- T010 and T011 at the same time. T012 and T013 at the same time.

## Parallel Example: User Story 1

```bash
Task: "T002 hook pins in tests/test_approve_hook.py"
Task: "T003 worker pins in tests/test_st_worker.sh"
Task: "T004 doc pins in tests/test_worker_rules.sh and tests/test_on_demand.sh"
# then
Task: "T005 hooks/st-approve.py"
Task: "T006 scripts/st-worker.sh"
Task: "T007 docs and harness model"
```

## Implementation Strategy

### MVP First

US1 (Phases 3 and 4) closes the gap L5 names. The US1 checkpoint uses the green results of T005, T006 and T007; do not rerun the T014 commands here. The full rerun stays in T014.

### Incremental Delivery

1. US1: the stored test and the hook rule.
2. US2 and US3 at the same time: the commit segment rule; the dialog refusal.
3. Polish: Q1, Q2, then the Q3 operator trace before the release.
