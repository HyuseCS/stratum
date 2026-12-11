# Quickstart: Worker adopt, autonomous text and no-key push

Run every command from the repo root. The tests use fakes only: no real herdr, no remote, no push.

## Prerequisites

- `bash`, `python3`, `git`, `jq`. `node` 22.22.3 or newer and `npx` for the harness page.
- A clean checkout of branch `stratum-153`.

## 1. Adopt (US1)

```bash
bash tests/test_st_worker.sh
```

Expect exit 0, and `ok` on each `ADP` row: an adopted pane gets the agent name and the tab label `worker-t004`, the worker files, and the `worker` line; `wait`, `approve` and `close` then find it; each refusal of contracts 1.2 leaves no file and makes no rename; a failed lookup undoes the work; a saved machine works over ssh.

```bash
python3 -m unittest tests.test_approve_hook.ApproveHookTest.test_worker_denies_st_worker_control_calls tests.test_approve_hook.ApproveHookTest.test_monitor_denies_fr013_control_commands
bash tests/test_worker_rules.sh
bash tests/test_on_demand.sh
```

Expect `OK` and exit 0: a worker session and a monitor cannot run `adopt`; the skill and the README list it.

## 2. Autonomous-on reply (US2)

```bash
bash tests/test_worker_rules.sh
```

Expect `ok   AU12`, `ok   AU12a`, `ok   AU13`, and AU1 to AU10 still `ok`. Then `bash tests/test_pin_unique.sh test_worker_rules.sh` exits 0.

## 3. No-key push (US3)

```bash
python3 -m unittest tests.test_git_guard.WorkerPushTest
python3 tests/test_git_guard.py
python3 tests/test_approve_hook.py
bash tests/test_st_worker.sh
```

Expect exit 0. `WorkerPushTest` shows: both allowed forms get no decision, but only as the whole command; each failed condition of contracts 2.1 asks; each kept case asks or is denied as today; a `git remote` write asks in a worker session; a broken `hooks/st-approve.py` makes the push ask. The approve hook denies a worker's write of `.stratum/git-guard.json` and lets a read pass. `start --autonomous --push` writes `push: auto`, and `start --autonomous` alone, `start` and `adopt` do not.

## 4. Harness page

```bash
bash tests/test_harness_model.sh summaries links validate rebuild
```

Expect `ok` on each check: the page is what `npx -y likec4@1.60.0 export markdown docs/harness` makes.

## 5. Full suite

```bash
f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f
```

Expect no `FAIL` line and exit 0.

## 6. Operator checks (gate: the first release that ships this change)

These need a live herdr, a live remote and the user. They run after the merge to main and before the first release (version bump) that ships it. The builder does not run them: they go on the Open line of `result.md`.

1. W4, live push. With the user present, turn on `/stratum:st-autonomous on` first. Then start one worker with `--autonomous --push` and one with `--autonomous` and no `--push`, each on a scratch branch. While the mode is on, let each run `git push -u origin <its branch>`. Judge only the Stratum guard dialog (the `[plugin:stratum]` line), not a Claude Code permission prompt (D171). Expect no guard dialog for the first and the guard dialog for the second. No guard dialog for the first shows that `CLAUDE_PROJECT_DIR` and `HERDR_PANE_ID` are set in the hook env: without either the guard asks (D204, D208, D213). Then in the first worker run `git push origin main`: expect the guard dialog. Then turn the mode off and push the first worker's branch again: expect the guard dialog.
2. Live adopt. Start `claude` by hand in a herdr pane at the root of a linked worktree. In that pane run `! echo $HERDR_PANE_ID`. Add a roster row, run `bash <plugin root>/scripts/st-worker.sh adopt <id> --pane <pane id> --roster <file>` from the orchestrator pane. Expect the `worker` line, the tab and agent named `worker-<id>`, and no text or key in the adopted pane. Then `bash <plugin root>/scripts/st-worker.sh wait <id>` finds that pane. Ask the adopted session a question that it answers with a choice dialog, then run `bash <plugin root>/scripts/st-worker.sh answer <id> --keys <option number>`: expect exit 0 and the choice made in that pane.
