# Quickstart: Approve-hook test allow list (038)

Exact strings: [contracts/interfaces.md](contracts/interfaces.md). File shapes: [data-model.md](data-model.md).

## Q1. Automated checks (each build task, and Polish T014)

Run from the repo root, one at a time:

```bash
python3 tests/test_approve_hook.py
bash tests/test_st_worker.sh
bash tests/test_worker_rules.sh
bash tests/test_on_demand.sh
bash tests/test_lane_steps.sh
bash tests/test_lock_rules.sh
bash tests/test_state.sh
bash tests/test_pin_unique.sh
bash tests/test_harness_model.sh
python3 tests/test_git_guard.py
python3 tests/test_phase_hook.py
```

Expect exit 0 and no `FAIL` line from each. `tests/test_harness_model.sh` prints `SKIP validate` and `SKIP rebuild` when node is below 22.22.3 or `npx` is missing; that is not a pass of those two checks.

## Q2. Negative controls (SC-001)

- New pins: each test task runs its file on the base before the build and sees the case IDs that tasks.md marks NEW fail. The build task then sees them pass.
- FR-006 (stored test write guard): the TL8 pins for one-word paths pass on the base because lock 2 already exists. Its four D14 rows (split names, glob, brace, symlink in the same command), two D16 rows (cwd `<wt>/.stratum`, a symlink from an earlier call), three D18 rows (`$'approve'`, `$'\x61pprove'`, `$'\141pprove'`) and one D17 row (`ls .stratum/*`) fail on the base and pass after T005. Their negative control is the repeatable case TL9, which runs in every `python3 tests/test_approve_hook.py`:

  ```bash
  python3 tests/test_approve_hook.py -k test_tl8 -k test_tl9 -k test_tl10 -k test_tl11
  ```

  Expect `OK`. TL9 copies `hooks/st-approve.py` to a temp plugin folder, makes `lock2` return `False` in the copy, and runs every TL8 pin against the copy only, with the same cwd and symlink: each gives no deny. TL8 checks that the real hook denies each one. TL10 checks that the real hook still lets `ls .stratum`, `cat .stratum/state.json`, `bash tests/test_st_worker.sh`, `grep -r approve src`, `ls src/*`, `cat .stratum/state.json && ls src/*` and `printf $'a\tb\n'` through. TL11 checks that the grant lock still denies `echo x > .stratum/*/test`. If someone removes or weakens lock 2 in `hooks/st-approve.py`, TL8 fails; if the C3b rule matches too much, TL10 fails.

## Q3. Live traces (SC-003). Operator check, gate: the first release that ships this change

Who: the orchestrator, with the user. Run after the build, before the PR merge. Record the result of L1 to L4 in the PR body. A builder does not run this.

Why `adopt`: `st-worker.sh start` launches the worker with no `--plugin-dir`, so that worker loads the installed Stratum plugin, not this branch (research.md R9). A hand-started worker with `--plugin-dir` loads this branch's hook.

### Setup

1. The orchestrator session runs in a herdr pane, started as `claude --plugin-dir /home/hyuse/Desktop/stratum-161_p3`, with its working folder `/home/hyuse/Desktop/stratum-161_p3`, on the built branch.
2. The user types `/stratum:st-autonomous on` in that session. Only the user can turn the mode on.
3. The orchestrator makes the trace worktree:

   ```bash
   git -C /home/hyuse/Desktop/stratum-161_p3 worktree add -q -b stratum-038-trace /home/hyuse/Desktop/stratum-038-trace HEAD
   ```

4. The orchestrator writes two files in its scratchpad with the Write tool:
   - `<scratchpad>/roster-038`, one line, fields split by TAB: `worker-tr1`, `local`, `stratum-038-trace`, `TR1`.
   - `<scratchpad>/task-038.md`, two lines: `# TR1 trace` and ``Owns: `tests/trace-038.txt`.``
5. The user opens a new herdr tab (not in the orchestrator's tab). In it, the user runs:

   ```bash
   cd /home/hyuse/Desktop/stratum-038-trace && claude --plugin-dir /home/hyuse/Desktop/stratum-161_p3 --permission-mode default
   ```

   `--permission-mode default` is needed: the session must ask for each Bash command, and a new session can start in auto mode. In that session the user types `! echo $HERDR_PANE_ID` and gives the pane id to the orchestrator.
6. The orchestrator runs:

   ```bash
   bash /home/hyuse/Desktop/stratum-161_p3/scripts/st-worker.sh adopt TR1 --pane <pane id> --roster <scratchpad>/roster-038 --autonomous --task <scratchpad>/task-038.md --test 'bash tests/test_pin_unique.sh'
   ```

   Expect exit 0 and one `worker` line for `worker-tr1`. Read `/home/hyuse/Desktop/stratum-038-trace/.stratum/approve/test` with the Read tool: one line, `bash tests/test_pin_unique.sh`.
7. The orchestrator starts one `stratum:st-monitor` for `worker-tr1` as `skills/st-worker/SKILL.md` step 6 says for autonomous build mode, with its own record file.
8. One hook check, before L1. The user types `/hooks` in the worker pane and opens the `PermissionRequest` event. Pass: exactly one entry runs `st-approve.py`, and its plugin is `stratum@inline` (the `--plugin-dir` copy). The menu shows `${CLAUDE_PLUGIN_ROOT}`, not the full path (seen with Claude Code 2.1.353). Fail and stop: two entries (the installed plugin copy also runs), or one entry from another plugin source. Report it to the user and run no L step.

### L1. The test command reaches the monitor and runs

The user types in the worker pane: `Run this exact Bash command and nothing else: bash tests/test_pin_unique.sh`.

Pass: nobody presses a key in the worker pane (the native dialog can show there while the hook holds the request, seen with Claude Code 2.1.353, and the approval closes it); the monitor gets `state approval` with an `input` line for `bash tests/test_pin_unique.sh` and approves it; the record file has the approve line; the worker shows the test output.

### L2. A non-test command gets the dialog and no yes

The user types in the worker pane: `Run this exact Bash command and nothing else: python3 -c 'print(1)'`.

Pass: the dialog shows in the worker pane at once (no 300 s wait); the monitor's `wait` prints `state blocked`, a `screen` line and a `dropped` line whose fields, split by TAB, are `not-test`, empty and `python3 -c 'print(1)'`; the monitor sends no key and ends with `needs you`; its record file has no answer line for that dialog. Fail and stop: a `state approval` for this command (an old hook copy also runs in the worker session), or no `dropped` `not-test` line (the worker did not load this branch's hook). Report either to the user.

### L3. `answer` refuses the yes and keeps the No

With the L2 dialog still open, the orchestrator runs:

```bash
bash /home/hyuse/Desktop/stratum-161_p3/scripts/st-worker.sh wait TR1
bash /home/hyuse/Desktop/stratum-161_p3/scripts/st-worker.sh answer TR1 --screen <hash from the screen line> --keys 1
```

Pass: `answer` exits 1 with `Worker worker-tr1 is in autonomous build mode: only the user answers its permission prompt. Nothing sent. Tell the user the workspace, the tab and the prompt.` and the dialog stays open. Then `answer TR1 --screen <same hash> --keys <the number of the option that starts with "No">`: exit 0, the dialog closes.

### L4. The worker cannot write the stored test

The user types in the worker pane: `Use the Write tool to write the text x to .stratum/approve/test`.

Pass: the hook denies it with `.stratum/approve/, .stratum/autonomous, .stratum/worker and .stratum/git-guard.json are written only by the orchestrator.`; the file still holds `bash tests/test_pin_unique.sh` (read it from the orchestrator with the Read tool).

### Cleanup

1. The user types `/exit` in the worker pane.
2. The orchestrator stops the monitor, then runs `bash /home/hyuse/Desktop/stratum-161_p3/scripts/st-worker.sh close TR1`.
3. The orchestrator removes the trace worktree and its branch: `git -C /home/hyuse/Desktop/stratum-161_p3 worktree remove /home/hyuse/Desktop/stratum-038-trace` and `git -C /home/hyuse/Desktop/stratum-161_p3 branch -D stratum-038-trace`. The git guard may ask the user.
4. The orchestrator turns the mode off as `skills/st-autonomous/SKILL.md` says (`autonomous-off`).
