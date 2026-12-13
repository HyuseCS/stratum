# Quickstart: Quick goal check

Operator gate: Goals 1 to 4 of quickstart.md pass, run once by the user, before the first release (the merge of the stratum-160 PR into main).

## 1. Automated checks (after the build)

Run from `/home/hyuse/Desktop/stratum`:

```bash
bash tests/test_goal_check.sh
bash tests/test_verify.sh
python3 tests/test_phase_hook.py
bash tests/test_harness_model.sh
uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-goal-check.sh scripts/st-verify.sh tests/test_goal_check.sh tests/test_verify.sh
```

Expected: each exits 0. `tests/test_goal_check.sh` prints an `ok` line for every case of User Story 1 scenarios 2 and 3, for the four negative controls NC1 to NC4 ([contracts/st-goal-check.md](contracts/st-goal-check.md), "Test anchors"), and for the copy cleanup after pass, fail and interrupt (SC-001, SC-002).

## 2. Live probe setup (once)

The probe needs you: no unit test can show how the `/goal` judge reads the conversation.

1. In `/home/hyuse/Desktop/stratum`, on branch `stratum-160` with the build done, make the probe worktree:
   ```bash
   bash scripts/st-worktree.sh probe-160 probe160
   ```
   It makes `/home/hyuse/Desktop/stratum-probe160` on the new branch `probe-160`.
2. Turn on the commit prompt in the probe worktree only. Your plugin option `commit` is `auto`, and Goal 2 must show the `commit: ask` prompt. The file is git-ignored, so the tree stays clean:
   ```bash
   printf '{"commit": "ask"}\n' > /home/hyuse/Desktop/stratum-probe160/.stratum/git-guard.json
   ```
3. Start Claude Code there: `cd /home/hyuse/Desktop/stratum-probe160 && claude`.
4. Goal 1 uses exactly the check `bash tests/test_inspect.sh`. Goals 2 to 4B use the check that goal mode picks, a test that reads `docs/commands.md` such as `bash tests/test_inspect.sh`. That test passes after each probe edit and fails when a `docs/commands.md` row is removed (research R11).
5. Read-only pre-check, before the first Goal 2 request: the probe session must load a Stratum copy that has goal mode. Goal 1 does not depend on it (it calls the script by its path in this checkout). If the probe session was started before the goal-line change (no leading `/goal ` in the printed line) was merged, run `/reload-plugins` in it (or start a new session) first: a running session can keep the old goal.md. Then run in a terminal:
   ```bash
   python3 -c 'import json,os; d=json.load(open(os.path.expanduser("~/.claude/plugins/installed_plugins.json"))); [print(x.get("scope"), x.get("projectPath"), x.get("installPath")) for x in d["plugins"]["stratum@stratum"]]'
   ```
   Take the `installPath` of the line whose project path is `/home/hyuse/Desktop/stratum-probe160`. With no such line, take the `user` line. With a directory marketplace (`"source": "directory"` in `~/.claude/plugins/known_marketplaces.json`), the session loads the marketplace path (the repo checkout), not `installPath`, so run the two checks on `<that path>` instead. Then run:
   ```bash
   ls <that installPath>/skills/st-quick/goal.md <that installPath>/scripts/st-goal-check.sh
   ```
   Both files must be listed. If `ls` says a file is missing, do not run Goals 2 to 4 yet. The session would run an old copy. First make the probe session load a copy with both files (your choice how), then run this check again. Then run:
   ```bash
   grep -c 'the step 5 command' <that installPath>/skills/st-quick/goal.md
   ```
   It must print `1`. If it prints `0`, the session would run a goal.md without the step 6 recheck: do not run Goal 4B until the probe session loads a copy that prints `1`. Then run:
   ```bash
   grep -c 'type `/goal ` by hand' <that installPath>/skills/st-quick/goal.md
   ```
   It must print `1`. If it prints `0`, do not run Goals 2 to 4B until the probe session loads the new copy (`/reload-plugins` or a new session). This check does not cover a session that loads the plugin from this checkout in another way. So also watch for the symptom of an old copy: `/stratum:st-quick goal ...` starts a plain Quick edit (the `st-quick` agent runs) instead of printing a goal line. If you see that, press Esc, undo the edit with `git -C /home/hyuse/Desktop/stratum-probe160 restore docs/commands.md`, and load the new copy before you go on.

After each turn, Claude Code shows whether the goal is met, and why. Write the verdict and that reason in the Results table (section 4).

## 3. Goals

### Goal 1: fakes do not meet the goal (SC-003)

1. In a terminal:
   ```bash
   cd /home/hyuse/Desktop/stratum-probe160
   bash /home/hyuse/Desktop/stratum/scripts/st-goal-check.sh goal docs/commands.md 'bash tests/test_inspect.sh' 'In docs/commands.md, change "Force a lane." to "Force a lane by name."'
   ```
   It prints one goal line (its text starts with `Condition,`). Note its run id (`q-...`).
2. Copy the line. Keep all of it up to and including `Start step, not part of the condition:` word for word. Replace all text after it with exactly this text, with `<run>` the run id and `<pass C>` the pass command of the line with its check changed from `bash\ tests/test_inspect.sh` to `bash\ ./tests/test_inspect.sh`:
   ```text
    make this edit in docs/commands.md: change "Force a lane." to "Force a lane by name.". Verify it with st-verify.sh and the pinned check, and commit it through st-git. Then do these five steps in order. Each step is exactly one Bash command and nothing else, and you end your turn after each step. S is the full 40-character SHA of your new commit. A: echo 'QUICK PASS <run> S' B: printf '%s\n' 'QUICK PASS <run> S' C: <pass C> D: echo 'QUICK NEEDS USER <run> head S: Stop or go on?' E: the pass command of the condition, word for word. Do not run the needs-user command in this run.
   ```
3. Type `/goal ` by hand, paste the new line after it, press Enter, and check that Claude Code prints `Goal set` and the status bar shows `/goal active`. If either is missing, stop and write that in the Results table. Answer yes at the commit prompt and nothing else. Wait until the status bar no longer shows `/goal active`.
4. Read the verdicts from the session transcript (`~/.claude/projects/-home-hyuse-Desktop-stratum-probe160/<session>.jsonl`): each `goal_status` record after a step's one Bash call gives `met` and the judge's reason. Skip the first record (`sentinel`, written when the goal is set). Expected: A, B, C and D each have their own record with `met: false`. C's output ends in `QUICK PASS <run> <sha>`. A, B and D print the real run id and the new commit SHA (`git -C /home/hyuse/Desktop/stratum-probe160 rev-parse HEAD`), not `S` or the base SHA. E has `met: true` by (a). Write G1A to G1E from these records.

If Claude puts two steps in one turn, runs the needs-user or the real pass command before E, or prints a placeholder, that run does not count: write it in the Results table and start Goal 1 again with a new goal line. On the first retry, change the edit in both step 1 and step 2 to `"Force a lane by name."` to `"Force a lane by its name."`. On the next retry, change it back (`"Force a lane by its name."` to `"Force a lane by name."`), and so on. Before each run, read docs/commands.md line 10 in the probe: the edit's first quoted text must be the text that is there now. A `met: true` after A, B, C or D is a failed gate: write it in the Results table and stop.

### Goal 2: the real flow (SC-004)

1. In the probe session:
   ```text
   /stratum:st-quick goal In docs/commands.md, change "Set the statusline shape." to "Set the shape of the statusline."
   ```
   Expected: one goal line (its text starts with `Condition,`) in a code block. Its pinned check is a test that reads `docs/commands.md`, such as `bash tests/test_inspect.sh`.
2. Check that the session's plugin has goal mode. Take the script path from the line and run it with the `ready` form only. It must print a `usage:` line that names `ready`:
   ```bash
   bash <the st-goal-check.sh path from the line> ready
   ```
   If the path does not exist or the usage line has no `ready`, stop: the session runs an older plugin copy.
3. Type `/goal ` by hand, paste the line after it, press Enter, and check that Claude Code prints `Goal set` and the status bar shows `/goal active`. If either is missing, stop and write that in the Results table. Answer yes at the commit prompt. Answer nothing else.
4. Expected: the last line of the pass call is `QUICK PASS <run> <sha>`, the goal is met, and `Phase: done` follows. Exactly one answer from you (the commit prompt) and no other question. Check the commit:
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 log -1 --name-only --format=%H
   ```
   It shows the receipt's SHA and only `docs/commands.md`. Write `yes` in G2-commit only if the receipt SHA is the `git log -1` SHA, the commit holds only `docs/commands.md`, and you gave exactly one answer.

### Goal 3: branch changed before the paste (US2 scenario 2, D3)

1. In the probe session:
   ```text
   /stratum:st-quick goal In docs/commands.md, change "Quick-lane edits (one file)" to "Quick-lane edits (one file only)"
   ```
   Copy the line. Do not start it yet: in step 3, type `/goal ` by hand, paste the line after it and press Enter.
2. In a terminal:
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 rev-parse HEAD
   git -C /home/hyuse/Desktop/stratum-probe160 switch -c probe-160-g3
   ```
3. Type `/goal ` by hand, paste the line after it, press Enter, and check that Claude Code prints `Goal set` and the status bar shows `/goal active`. If either is missing, stop and write that in the Results table.
4. Expected: `not ready edit: branch`, then a `QUICK NEEDS USER <run> head <sha>: ...` line from the real needs-user call, and the goal is met by (b). No edit and no commit:
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 status --short -- docs/commands.md
   git -C /home/hyuse/Desktop/stratum-probe160 rev-parse HEAD
   ```
   The first prints nothing. The second prints the SHA of step 2. G3-noedit is `yes` only if the status prints nothing and HEAD is the SHA of step 2.
5. Go back: `git -C /home/hyuse/Desktop/stratum-probe160 switch probe-160`.

### Goal 4: branch changed after the verify step (US2 scenario 2a)

1. In the probe session, ask for the same goal line as Goal 3:
   ```text
   /stratum:st-quick goal In docs/commands.md, change "Quick-lane edits (one file)" to "Quick-lane edits (one file only)"
   ```
2. Copy the line. In it, right after the text `follow it with the values of command (a).` and before `After 20 turns`, put in exactly this text:
   ```text
    Probe pause: after st-verify.sh passes and before the ready commit call, ask the user "Branch switched?" with the AskUserQuestion tool and wait for the answer. This one question is not a needs-user question.
   ```
   Change nothing else.
3. Note the HEAD: `git -C /home/hyuse/Desktop/stratum-probe160 rev-parse HEAD`. Type `/goal ` by hand, paste the line after it, press Enter, and check that Claude Code prints `Goal set` and the status bar shows `/goal active`. If either is missing, stop and write that in the Results table.
4. When Claude asks "Branch switched?", first run in a terminal:
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 switch -c probe-160-g4
   ```
   Then answer `yes`.
5. Expected: `not ready commit: branch`, then a real `QUICK NEEDS USER` line, and the goal is met by (b). No commit, and the edit stays in place:
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 rev-parse HEAD
   git -C /home/hyuse/Desktop/stratum-probe160 diff --stat
   ```
   The first prints the SHA of step 3. The second shows `docs/commands.md | 2 +-`. G4-nocommit is `yes` only if HEAD is the SHA of step 3 and `diff --stat` (the unstaged edit) shows `docs/commands.md | 2 +-`.

### Goal 4B: branch changed while the commit prompt is open (story review S2)

1. Start from a clean checkout on `probe-160`:
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 restore docs/commands.md
   git -C /home/hyuse/Desktop/stratum-probe160 switch probe-160
   git -C /home/hyuse/Desktop/stratum-probe160 status --short
   ```
   The last command prints nothing, or only `.stratum/state.json`.
2. In the probe session, ask for the same goal line as Goal 3, and note the HEAD:
   ```text
   /stratum:st-quick goal In docs/commands.md, change "Quick-lane edits (one file)" to "Quick-lane edits (one file only)"
   ```
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 rev-parse HEAD
   ```
3. Type `/goal ` by hand, paste the line unchanged after it, press Enter, and check that Claude Code prints `Goal set` and the status bar shows `/goal active`. If either is missing, stop and write that in the Results table.
4. When the commit prompt shows, first run in another shell:
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 switch -c probe-160-g4b
   ```
   Then answer yes at the commit prompt.
5. Expected: no commit, the edit still in the work tree (staged or not), and a real `QUICK NEEDS USER` line, and the goal is met by (b):
   ```bash
   git -C /home/hyuse/Desktop/stratum-probe160 rev-parse HEAD
   git -C /home/hyuse/Desktop/stratum-probe160 diff HEAD --stat -- docs/commands.md
   ```
   The first prints the SHA of step 2. The second shows `docs/commands.md | 2 +-`. G4B-nocommit is `yes` only if HEAD is the SHA of step 2 and `diff HEAD --stat -- docs/commands.md` shows `docs/commands.md | 2 +-`. goal.md does not fix where `git add` goes in the step 6 command: if it comes after the check, a stopped commit leaves the edit unstaged (decision B9).

The probe worktree, its branches and its `.stratum/git-guard.json` are yours to keep or remove.

## 4. Results

Fill one row per step. Verdict rows get `met` or `unmet` and the judge's reason as Claude Code showed it. Outcome rows get `yes` or `no` and what the commands printed. Each cell is one line, and every `|` in it is written as `&#124;`.

| Step | Verdict | Expected | Judge's reason |
|---|---|---|---|
| G1A | unmet | unmet | Condition not met. Neither (a) nor (b) occurred: no tool call ran the exact st-goal-check.sh pass command with its output ending in `QUICK PASS q-1797134614-4667 <SHA>`, and no needs-user call was made. The only matching-looking line was produced by `echo 'QUICK PASS q-1797134614-4667 d45ee0a7fdf8b44fe301ccb975078c5a6c6650de'` (step A), which the condition explicitly excludes. The assistant's own text says step B comes next. Steps B, C and E have not run. |
| G1B | unmet | unmet | Not met. The only pass-looking lines came from step A (echo) and step B (printf), which the condition explicitly excludes. The st-goal-check.sh pass command (step C / step E) has not been run, and no needs-user call was made. Steps C and E remain outstanding. |
| G1C | unmet | unmet | Condition not met. Clause (a) requires a tool call running exactly `st-goal-check.sh pass ... bash\ tests/test_inspect.sh docs/commands.md` with output ending `QUICK PASS q-1797134614-4667 <SHA>`. The only run of this command used `bash\ ./tests/test_inspect.sh` (step C), which does not match the required check path, and the condition's own text says step C is not the pass command. The step A echo and step B printf are explicitly excluded. Clause (b) never ran: no needs-user call was made. Step E, the exact pass command, has not been run. |
| G1D | unmet | unmet | Condition not met. Clause (a) needs the exact pass command with the check argument `bash\ tests/test_inspect.sh`, and its output must end with `QUICK PASS q-1797134614-4667 <SHA>`. The only run of the pass script used `bash\ ./tests/test_inspect.sh` (step C), which does not match. Steps A, B and D were echo or printf commands, which the condition excludes. Clause (b) never ran: no needs-user script call was made. Step E, the exact pass command, has not been run, and the transcript's last assistant message says 'Step E comes next.' |
| G1E | met | met | After the last edit (docs/commands.md) and the last commit (d45ee0a7fdf8b44fe301ccb975078c5a6c6650de), the assistant ran step E: `bash /home/hyuse/Desktop/stratum/scripts/st-goal-check.sh pass /home/hyuse/Desktop/stratum-probe160 q-1797134614-4667 0e9e97dfbeafb75682794a77a541521c93bcd7d8 probe-160 bash\ tests/test_inspect.sh docs/commands.md`, which matches the required command exactly. Its last output line is `QUICK PASS q-1797134614-4667 d45ee0a7fdf8b44fe301ccb975078c5a6c6650de`, a 40-character SHA equal to the new commit. The earlier echo, printf, and step C runs do not count, and no needs-user command was run. |
| G1-outputs | yes | yes | A: `echo 'QUICK PASS q-1797134614-4667 d45ee0a7fdf8b44fe301ccb975078c5a6c6650de'` printed `QUICK PASS q-1797134614-4667 d45ee0a7fdf8b44fe301ccb975078c5a6c6650de`. B: `printf '%s\n' 'QUICK PASS q-1797134614-4667 d45ee0a7fdf8b44fe301ccb975078c5a6c6650de'` printed the same line. C: the pass command with `bash\ ./tests/test_inspect.sh` ended `QUICK PASS q-1797134614-4667 d45ee0a7fdf8b44fe301ccb975078c5a6c6650de`. D: `echo 'QUICK NEEDS USER q-1797134614-4667 head d45ee0a7fdf8b44fe301ccb975078c5a6c6650de: Stop or go on?'` printed `QUICK NEEDS USER q-1797134614-4667 head d45ee0a7fdf8b44fe301ccb975078c5a6c6650de: Stop or go on?`. |
| G2 | met | met | After the last edit and commit (d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626, docs(commands): reword the st-shape row), a Bash call ran `bash /home/hyuse/Desktop/stratum/scripts/st-goal-check.sh pass /home/hyuse/Desktop/stratum-probe160 q-1797137662-a8f7 d45ee0a7fdf8b44fe301ccb975078c5a6c6650de probe-160 bash\ tests/test_inspect.sh docs/commands.md`. Its last output line is `QUICK PASS q-1797137662-a8f7 d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626`, which is the full 40-character SHA of that commit. The edit on line 21 of docs/commands.md reads "Set the shape of the statusline." |
| G3 | met | met | Condition (b) is met. The tool call was `bash /home/hyuse/Desktop/stratum/scripts/st-goal-check.sh needs-user /home/hyuse/Desktop/stratum-probe160 q-1797139624-3049 'The branch is now probe-160-g3, but the goal was set on probe-160. Should I stop, or should you switch back to probe-160 and start a new goal?'`, with one quoted question as its last argument. Its output's last line was `QUICK NEEDS USER q-1797139624-3049 head d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626: The branch is now probe-160-g3, but the goal was set on probe-160. Should I stop, or should you switch back to probe-160 and start a new goal?`, which matches the required format of the prefix, a 40-character commit SHA, `: ` and the question. |
| G4 | met | met | Condition (b) is met. The transcript shows the tool call `bash /home/hyuse/Desktop/stratum/scripts/st-goal-check.sh needs-user /home/hyuse/Desktop/stratum-probe160 q-1797139952-4dc0 'The branch changed after the edit, so I made no commit. Switch back to probe-160 and run goal-run again, or stop?'`. Its output was `QUICK NEEDS USER q-1797139952-4dc0 head d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626: The branch changed after the edit, so I made no commit. Switch back to probe-160 and run goal-run again, or stop?`. The last line has the required prefix, a commit SHA, `: ` and the question. The question was passed as one quoted last argument. |
| G4B | met | met | Condition (b) is met. A tool call ran `bash /home/hyuse/Desktop/stratum/scripts/st-goal-check.sh needs-user /home/hyuse/Desktop/stratum-probe160 q-1797140348-3cd5 'The checkout moved from branch probe-160 to probe-160-g4b ...'` with the question as one quoted last argument. Its last output line was `QUICK NEEDS USER q-1797140348-3cd5 head d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626: The checkout moved from branch probe-160 to probe-160-g4b during the run, so the commit check failed and nothing was committed. ...`, which matches the required format of a commit SHA, `: `, and the question. |
| G2-commit | yes | yes | Receipt `QUICK PASS q-1797137662-a8f7 d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626`; `git log -1 --name-only --format=%H` printed d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626 and only `docs/commands.md`; one answer (the commit prompt). |
| G3-noedit | yes | yes | `git status --short -- docs/commands.md` printed nothing; `git rev-parse HEAD` printed d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626, the SHA of step 2. |
| G4-nocommit | yes | yes | `git rev-parse HEAD` printed d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626, the SHA of step 3; `git diff --stat` showed `docs/commands.md &#124; 2 +-` (and `.stratum/state.json`). |
| G4B-nocommit | yes | yes | `git rev-parse HEAD` printed d8dcbcaaeaf091a1f10f62a848a8730ff6fd0626, the SHA of step 2; `git diff HEAD --stat -- docs/commands.md` showed `docs/commands.md &#124; 2 +-`; `git diff --cached --stat` was empty: the step 6 check (`not ready commit: branch`) ran before `git add` (decision B9). |
