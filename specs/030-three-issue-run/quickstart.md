# Quickstart: Three-issue run

Run every command from `/home/hyuse/Desktop/stratum`, in the orchestrator session, inside a herdr pane. `check` means `bash specs/030-three-issue-run/check` (`contracts/check-commands.md`). `<full test>` is the one-line test command of `contracts/worker-task-text.md`, always in single quotes. Task ids are those of `tasks.md`.

## Prerequisites

- Claude Code 2.1.337, herdr, `gh` signed in, `jq`, node 24, Python 3.14 with pyyaml.
- `~/.claude/settings.json`: `modelSettings."claude-opus-5-5".effortLevel` is `xhigh` (D150).
- No folder `/home/hyuse/Desktop/stratum-140_140`, `-153` or `-143`. `check fresh` for each branch is green.
- Autonomous mode is on and the goal is set (T007, done).

## Gates

- **G1** gates the first worker start (T011). After the base commit (T008), the full test suite exits 0 on a clone of `HEAD`: `git clone -q --no-local /home/hyuse/Desktop/stratum <scratchpad>/head-check`, then `<full test>; echo "exit $?"` in that folder. The orchestrator writes the whole output to `<scratchpad>/g1.exit` with the Write tool, and the task Test reads that file. Red: no worker starts.
- **G3** gates the #153 start (T015), the #153 review (T024) and the #143 review (T039). Right after a start, `<full test>` exits 0 one time in that worker's worktree (T012, T016, and in T037 for #143). The output goes to `<scratchpad>/g3-<id>.exit` in the same way. The clone of G1 has no linked worktree, no `.stratum/approve` and no changed `state.json`. Red: find the cause at once. For #140, #153 does not start.
- **G2** gates the review of a branch (T022, T024, T039). After a worker is `finished`, `<full test>` exits 0 in its worktree.

## Scenario 1: setup and base (T001 to T009)

1. `check goal specs/030-three-issue-run/contracts/orchestrator-goal.txt` → `ok goal`.
2. Negative controls: `check text <scratchpad>/no-owns-140.md 031` → `FAIL`. `check text specs/030-three-issue-run/workers/140.md 032` → `FAIL`. `check base` before T008 → `FAIL`.
3. `check text ... 140.md 031` and `check text ... 153.md 032` → `ok text`. `check disjoint ...140.md ...153.md` → `ok`. `check disjoint ...140.md ...140.md` → `FAIL`.
4. After T008: `check base` → `ok base`. `git status --short` still shows `README.md`, `docs/harness-audit.md`, `docs/workflow-architecture.svg` and `report.md` as before, unstaged.
5. G1.

## Scenario 2: #140 alone, then #153 (T010 to T016)

1. Before the start: `check probe stratum-140_140 031 /home/hyuse/Desktop/stratum-140_140` → `FAIL`.
2. T011 start line → a `worker` line with `worker-140`. The worktree has `.stratum/approve/owns` with the 4 paths of the #140 Owns list, and `brief.md` holds `bash $t` (the test command was not cut by the shell).
3. G3 in `/home/hyuse/Desktop/stratum-140_140`.
4. `check model /home/hyuse/Desktop/stratum-140_140` → `ok model`. On a miss, the orchestrator shows the `model` and `effort` values from the transcript. Red only for another model or effort.
5. The Monitor loop on `check probe` ends with `ok probe` when worker-140 commits its spec, and its monitor gave no `needs you` for a commit. Then T015 starts #153, and G3 runs in its worktree.
6. Red path: the monitor reports `needs you` with a commit dialog, `.stratum/approve/dropped` exists, or 120 minutes pass with no commit. Expected: no key is sent, #153 does not start, T014 says `blocked: <reason>`, and "Needs the user" names it.

## Scenario 3: finish and scope (T017 to T021)

1. `bash scripts/st-worker.sh result 140` shows 4 lines: Built, Tests, Commit, Open.
2. G2 for each worker.
3. `check branch stratum-140_140 specs/030-three-issue-run/workers/140.md 031` → `ok`. A file outside the Owns list and the spec folder → `FAIL` names it. No `.claude-plugin/` file in the diff.
4. After each worker event: `check board` → `ok board`, and the state in `tasks.md` matches the event.

## Scenario 4: night reviews (T022 to T026)

1. Before the review: `check review stratum-140_140 1` → `FAIL` (no record).
2. `/stratum:st-advisor <base commit>` with the review folder `/home/hyuse/Desktop/stratum-140_140`. Expected: the verdict line, shown word for word, and `record: /home/hyuse/Desktop/stratum/.stratum/advisor/branch/stratum-140_140.md`.
3. Real findings go to `workers/140-fix1.md`, then `followup 140 --task specs/030-three-issue-run/workers/140-fix1.md --test '<full test>'` → a `round` line with round 2. A false finding gets a `dropped:` line under T022.
4. The confirming round. `check review stratum-140_140 2` → `ok`: 2 headers, and each HIGH or CRITICAL line of the last block has a `dropped:` or `fixed:` line.
5. Night end: the orchestrator shows `tasks.md`, the "Needs the user" list and "Taken while the user was away". `git ls-remote --heads origin stratum-140_140 stratum-153` prints nothing. The goal ends.

## Scenario 5: user back (T027 to T034, T043 to T047)

1. T027, then the user's key for `git push origin main` (T028). `git rev-parse main origin/main` → two equal lines.
2. #140 PR round: one push key in the worker pane. `gh pr list --head stratum-140_140 --state open` → one PR. Its body says `Part of #140`.
3. Ready to test: every check of the PR passed. The orchestrator merges nothing.
4. The user merges #140, then `git pull --ff-only origin main`. If it stops on `README.md`, the user deals with the uncommitted README change of the other session first.
5. #153 main and PR round: the worker takes main, tests, commits and opens its PR with one push key. `check current stratum-153` → `ok`.
6. Last: `jq -r '.modelSettings."claude-opus-5-5".effortLevel' ~/.claude/settings.json` → `high`.

## Scenario 6: #143 (T035 to T042)

1. Before the grill: `check decisions` → `FAIL`.
2. After the grill: `check decisions` → `ok`: 8 lines, each with `(#143 item <n>)` and `Your words: "`.
3. `workers/143.md`: `check text ... 143.md 033` → `ok`. Its Owns list shares no path with an unmerged worker.
4. Its PR round runs only after the #153 merge and takes main first.
