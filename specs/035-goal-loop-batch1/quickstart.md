# Quickstart: 035 goal loop batch 1

Run from the worktree root (`/home/hyuse/Desktop/stratum-160`). Exact strings are in [contracts/interfaces.md](contracts/interfaces.md).

## 1. Per-part tests (worker)

| Part | Command | Expected |
|------|---------|----------|
| S-P2, S-P4 | `bash tests/test_st_worker.sh` | exit 0, no `FAIL` line; H1, M5, M6, B7 to B17, B7c, B9c, B9u, B10c, B10d, B11b to B11d, B12b, B14b, B14c, B15q, FU8, FU11, FU12, ADP27, ADP99, ADP100, ADP100c print `ok` |
| S-P2, S-P4 skill pins | `bash tests/test_worker_rules.sh` | exit 0; W50 to W53 print `ok` |
| S-P2, S-P4 other skill readers | `bash tests/test_lane_steps.sh && bash tests/test_state.sh && bash tests/test_on_demand.sh` | exit 0 |
| S-P5 | `python3 tests/test_model_hook.py` | exit 0, `OK` |
| S-P5 hook callers | `bash tests/test_model_files.sh` | exit 0; the st-model step 6 and st-status step 7 rows print `ok` |
| S-P6 | `bash tests/test_shortcuts.sh` | exit 0; the step 6 rows print `ok` |
| All new skill pins | `bash tests/test_pin_unique.sh` | exit 0; each new pin is 5 words or fewer and on one line (contract C8) |

## 2. Full suite (worker, last task)

One Bash call, timeout 600000 ms (about 7 minutes):

```bash
f=0; for t in tests/*.sh; do bash "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; for t in tests/*.py; do python3 "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; for t in tests/*.mjs; do node "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; [ $f = 0 ] && echo PASS
```

Expected: the last line is `PASS` (SC-001).

## 3. Red before build (SC-002)

Each test task leaves its new rows red before its build task. The red commands are in `tasks.md` (T001, T003, T005, T007, T009).

## 4. Live checks (orchestrator only)

Gate: these three checks gate the first release (the version bump after merge), not the build. The worker does not run them and names them on the Open line of `result.md`.

### 4.1 Headless goal probes (S-P2), task T012

Where the transcript is: `st-worker.sh headless` runs `claude -p` with `--output-format json` and without `--no-session-persistence`, so Claude Code saves the session as `~/.claude/projects/<checkout path with each / as ->/<session id>.jsonl` (for this checkout, `~/.claude/projects/-home-hyuse-Desktop-stratum-160/`). The script prints no session id, so take the newest `*.jsonl` in that folder that was written after the probe started (`ls -t`), and read its Bash tool call and tool result. Do not add `--output-format stream-json`: that changes the argv that H1 pins (contract C1).

Probe A, a script that prints `PASS`:

1. On a clean checkout of the merged branch, write a task file `/tmp/probe-task.md` with the body `Add the line "probe" to the end of tests/fixtures-probe.txt.` (any one-file edit) and the line ``Owns: `tests/fixtures-probe.txt`.``
2. Write `/tmp/probe-test.sh`, a test script that prints its own last line `PASS` on success: it runs `bash tests/test_shortcuts.sh >/dev/null`, then `grep -qx probe tests/fixtures-probe.txt`, then `echo PASS`, and stops on the first failure (`set -e`). The test command passed to `headless` is the plain script call, with no `&& echo PASS` in it (G1).
3. Run `bash scripts/st-worker.sh headless P1 --task /tmp/probe-task.md --test 'bash /tmp/probe-test.sh'`.
4. Expected: exit 0, a line `headless	worker-p1	success	<turns>	<cost>`, and the session file shows the Bash call `bash /tmp/probe-test.sh` with `PASS` as the last line of its tool result. Then discard the probe edit.

Probe B, the `<cmd> && echo PASS` form (contract C6: not proven to pass the exact `Bash(<test>)` allow rule):

5. On the same clean checkout, run `bash scripts/st-worker.sh headless P2 --task /tmp/probe-task.md --test 'bash tests/test_shortcuts.sh >/dev/null && echo PASS'`.
6. Expected: one of two outcomes, and the orchestrator writes down which. Pass: exit 0, a `success` line, and the session file shows that exact Bash call with `PASS` as the last line of its tool result. Or refused: the session file shows the Bash call denied in `dontAsk` mode, and the run ends with no `PASS` line. Then discard the probe edit. If probe B passes, the C6 sentence about this form can be dropped in a later change.

### 4.2 Models hook warning is shown (S-P5), task T013

1. In a scratch git repo (not this checkout, and never the user's own `.stratum/models.json`), write `.stratum/models.json` as `{"st-nobody": {"model": "x"}}`.
2. Start `claude` there with the Stratum plugin on and ask it to run the `stratum:st-git` agent with any short read-only task.
3. Expected: the agent starts, and the session shows a warning that names `st-nobody` and ends with `The call goes on. Fix the file.`
4. Change the file to `{"st-git": {"model": "x"}}` and ask again. Expected: the start is denied with `Fix the file, then run the step again.`

### 4.3 Close routine row (S-P6), task T014

1. On a scratch feature branch, commit two files: `a.py` with `# ponytail: global lock, use a row lock if writes contend` and `b.py` with `# ponytail: global lock`.
2. Run the Close step (`/stratum:st-close`).
3. Expected: the `a.py` row is one report line with no question. The `b.py` row asks fix now or keep.
