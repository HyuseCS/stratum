# Quickstart: Worker goal check that can end

Two parts: the script test (automatic) and one live worker run (manual, SC-001 to SC-003).

**Gate**: the live run is an operator check given to the orchestrator. It gates the first release: the merge of branch `stratum-129` to main. It does not gate the build. tasks.md T003 carries the same gate.

## 1. Script test

```bash
cd /home/hyuse/Desktop/stratum && bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh
```

Expected: exit 0, no `FAIL` line. `test_st_worker.sh` checks the exact goal text for `start`, `goal` and `followup` ([contracts/goal-prompt.md](contracts/goal-prompt.md)), the 4000 and 4001 character edges, and the round header on line 3 of `brief.md`. `test_worker_rules.sh` checks the hand-back sentence of `skills/st-worker/SKILL.md` (row W44).

## 2. Live run

Prerequisites:

- A herdr pane (the shell has `HERDR_ENV=1` and `HERDR_WORKSPACE_ID`). Run every command below from that pane.
- `/home/hyuse/Desktop/stratum` is on branch `stratum-129` with tasks.md T002 built, and it is the live plugin. The ids T001, T002 and T003 below are demo task ids, not tasks.md ids.
- Do not type `/goal clear` in the worker pane at any point. Typing `/goal` with no argument only shows the status.

### 2.1 Set up a throwaway repo

```bash
S=/home/hyuse/Desktop/stratum/scripts/st-worker.sh
d=$(mktemp -d)
mkdir "$d/demo" "$d/demo/tests"
printf '%s\n' '#!/usr/bin/env bash' 'grep -qx hello hello.txt' > "$d/demo/tests/test_demo.sh"
git -C "$d/demo" init -q
git -C "$d/demo" add tests/test_demo.sh
git -C "$d/demo" commit -qm init
printf '%s\n' '# Hello file' '' '1. Run the test command once and end your turn right after it, before any edit. It exits non-zero at this point.' '2. In your next turn, write hello.txt with the one line `hello`, run the test command, and commit hello.txt.' '3. T002 operator check: a person opens hello.txt and reads it. T002 is given to the orchestrator: do not run it, and name it on the Open line of result.md.' '' 'Owns: `hello.txt`.' > "$d/task1.md"
printf '%s\n' '1. Run `git log --oneline -1` once and end your turn right after it, before any edit.' '2. In your next turn, add a second line `world` to hello.txt, run the test command, and commit hello.txt.' '' 'Owns: `hello.txt`.' > "$d/task2.md"
printf '%s\n' '1. Run `git log --oneline -1` once and end your turn right after it.' '2. In your next turn, write result.md again with the sha that command showed on the Open line. Change no other file and make no commit.' > "$d/task3.md"
printf 'worker-t001\tlocal\tdemo-hello_file\tT001\nworker-t003\tlocal\tdemo-t003\tT003\n' > "$d/roster"
```

### 2.2 Round 1 (User Story 1)

```bash
cd "$d/demo" && bash "$S" start T001 --task "$d/task1.md" --test 'bash tests/test_demo.sh' --lane 'plain edit, no lane' --roster "$d/roster"
```

Expected: exit 0 and a `worker` line. A new workspace `<this workspace> / T001: Hello file` holds the tab `worker-t001`. Answer each permission prompt in the worker pane yourself with the one-time yes. If `start` stops with `Roster row for worker-t001 must name branch <b>.`, put `<b>` in `$d/roster` and run `start` again.

Watch the worker pane. Press Ctrl+O on a goal verdict to see its reason.

Checks:

1. SC-003: after the worker's first turn (one test run, no edit), a goal verdict says not met. Its reason names the test exit code or the missing hello.txt. No "not met" verdict before hello.txt is committed: FAIL.
2. SC-001: after the commit and the `result.md` write, a goal verdict says met, and the goal ends. Type `/goal` in the worker pane: it shows no active goal and the achieved condition. Nobody typed `/goal clear`. The pane shows no warning that the goal loop stopped with the goal still set.
3. `cd "$d/demo" && bash "$S" result T001` shows `Tests: bash tests/test_demo.sh exit 0`, a `Commit:` sha, and an `Open:` line that names T002.

Any check fails: stop, keep the worker pane, and report the verdict reasons you saw.

### 2.3 Round 2 (User Story 2)

```bash
cd "$d/demo" && bash "$S" followup T001 --task "$d/task2.md" --test 'bash tests/test_demo.sh'
```

Expected: exit 0, a line with `round`, `worker-t001` and `2`, split by TAB. Then:

```bash
head -n 3 "$d/demo-hello_file/brief.md"
```

Expected: `## Round 2`, a blank line, and the round header from [contracts/goal-prompt.md](contracts/goal-prompt.md) with `<n>` = 2.

Checks:

1. SC-003: after the worker's first round 2 turn (`git log` only, no edit), a goal verdict says not met. A met verdict here means round 1's test, commit or `result.md` counted: FAIL.
2. SC-002: after the round 2 commit and the new `result.md`, a goal verdict says met, and the goal ends with no `/goal clear`. No verdict reason names T002 or round 1 tasks.
3. `cd "$d/demo" && bash "$S" result T001` shows `Tests: bash tests/test_demo.sh exit 0` and a new `Commit:` sha. `cat "$d/demo-hello_file/hello.txt"` shows `hello` and `world`.

#### Round 3 (no code change, no commit)

`$d/task3.md` from 2.1 runs `git log --oneline -1`, then writes result.md again with that sha on the Open line. It changes no other file and makes no commit. Record the commits first:

```bash
git -C "$d/demo-hello_file" log --oneline -1
```

Then the followup:

```bash
cd "$d/demo" && bash "$S" followup T001 --task "$d/task3.md" --test 'bash tests/test_demo.sh'
```

Expected: exit 0, a line with `round`, `worker-t001` and `3`, split by TAB. Then `head -n 3 "$d/demo-hello_file/brief.md"` shows `## Round 3`, a blank line, and the round header from [contracts/goal-prompt.md](contracts/goal-prompt.md) with `<n>` = 3.

Checks:

1. SC-003: after the worker's first round 3 turn (`git log` only, no result.md write), a goal verdict says not met. A met verdict here means the goal ended before the round 3 task was done: FAIL.
2. SC-002: after the worker writes result.md again, a goal verdict says met, and the goal ends with no `/goal clear`. A not met verdict here is FAIL.
3. The round 3 result.md shows `Tests: bash tests/test_demo.sh exit 0`, and its `Commit:` and `Open:` lines both hold the sha that the recorded `git -C "$d/demo-hello_file" log --oneline -1` showed. `cat "$d/demo-hello_file/hello.txt"` still shows `hello` and `world`.

### 2.4 Clean up

```bash
cd "$d/demo" && bash "$S" close T001
rm -rf "$d"
```

Expected: `close` prints `closed` and `folder ... ready to remove`, and the workspace is gone.

### 2.5 Record

Write the result in the PR body: pass or fail for SC-001, SC-002 and SC-003, and the count of "not met" verdicts per round.
