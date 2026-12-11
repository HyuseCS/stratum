---

description: "Task list and live run board of the three-issue run"
---

# Tasks: Three-issue run

**Input**: `specs/030-three-issue-run/` (spec.md, plan.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: Every FR has a check that fails first (a red run or a negative control) before the task that makes it pass. Checks are in `specs/030-three-issue-run/check` (`contracts/check-commands.md`). Every task ends with `Test:` and its exact command. Run each command from `/home/hyuse/Desktop/stratum`.

**Live list (D137, D148)**: this file is the one task list of the run. In the same turn as each worker event (`data-model.md`, "Worker event"), the orchestrator changes the `State:` of the task line, and ticks the box when the state is `done <date>`. A later session reads this file, then runs `bash scripts/st-worker.sh list`.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Owner: <who>. State: <state>. Test: <cmd>.`

- **[P]**: no shared file in the phase and no other task's result; the task ends with `Owns:`. The orchestrator writes the `State:` of a [P] task in its own turn: that edit of this file is not part of the [P] task.
- **Owner**: `orchestrator`, `user`, `worker-140`, `worker-153`, `worker-143`.
- **State**: `todo`, `running[, <phase>]`, `waits for <what>`, `waits for the user`, `blocked: <reason>`, `done <YYYY-MM-DD>`, `dropped: <reason>`.
- A task with an operator check as a gate names the action it gates. quickstart.md carries the same gate.
- Under a review task, the orchestrator writes one line per finding it dropped, `  - dropped: <location>: <reason>`, and one line per HIGH or CRITICAL finding fixed after the last review, `  - fixed: <location> in <sha>`. `check review` reads these lines.

## Roster

Base commit of a worker (`<base commit>` below): `git merge-base main <branch>`. Main checkout: `/home/hyuse/Desktop/stratum`. Roster file: `specs/030-three-issue-run/roster.tsv`. Review records: `/home/hyuse/Desktop/stratum/.stratum/advisor/branch/<branch>.md`.

| Worker | Issue | Branch | Worktree | Spec folder | Task text | PR |
|---|---|---|---|---|---|---|
| worker-140 | #140 C1, Q-N1 | `stratum-140_140` | `/home/hyuse/Desktop/stratum-140_140` | `specs/031-*` | `workers/140.md` | none |
| worker-153 | #153 P1, P3, push | `stratum-153` | `/home/hyuse/Desktop/stratum-153` | `specs/032-*` | `workers/153.md` | none |
| worker-143 | #143 decided items | `stratum-143` | `/home/hyuse/Desktop/stratum-143` | `specs/033-*` | `workers/143.md` | none |

Full test command (`<full test>` below): the one line in `contracts/worker-task-text.md`. Always put it in single quotes.

---

## Phase 1: Setup (before the user sleeps)

- [x] T001 Write `specs/030-three-issue-run/check` with each check of `contracts/check-commands.md`, with the Write tool. Owner: orchestrator. State: done 2026-12-11. Test: `bash -n specs/030-three-issue-run/check && bash specs/030-three-issue-run/check goal specs/030-three-issue-run/contracts/orchestrator-goal.txt`.
- [x] T002 Negative controls for FR-001 and FR-003: each check below must fail. With the Write tool, write a copy of each brief with its `Owns:` line removed to `<scratchpad>/no-owns-140.md` and `<scratchpad>/no-owns-153.md` (a file, not a `<(...)` pipe: the check reads the file more than one time). The text check fails on each copy and on the #140 brief with the wrong folder number, and the base check fails before the base commit. FR-015 has no red run: the user did T007 before this task. Owner: orchestrator. State: done 2026-12-11. Test: `! bash specs/030-three-issue-run/check text <scratchpad>/no-owns-140.md 031 && ! bash specs/030-three-issue-run/check text <scratchpad>/no-owns-153.md 032 && ! bash specs/030-three-issue-run/check text specs/030-three-issue-run/workers/140.md 032 && ! bash specs/030-three-issue-run/check base`.
- [x] T003 Check the #140 brief `specs/030-three-issue-run/workers/140.md`, written by the plan (FR-001, FR-004): its parts, its Owns list, and the line that a PR never closes #140. Owner: orchestrator. State: done 2026-12-11. Test: `bash specs/030-three-issue-run/check text specs/030-three-issue-run/workers/140.md 031 && grep -qF 'never says it closes #140' specs/030-three-issue-run/workers/140.md`.
- [x] T004 Check the #153 brief `specs/030-three-issue-run/workers/153.md`, written by the plan (FR-001, FR-005, D154, D156): its parts, its Owns list, the decided push design with its three conditions and two forms, the fakes-only rule, the W4 Open line, and P2 out of scope. Owner: orchestrator. State: done 2026-12-11. Test: `bash specs/030-three-issue-run/check text specs/030-three-issue-run/workers/153.md 032 && grep -qF 'This design is decided' specs/030-three-issue-run/workers/153.md && grep -qF 'make no real push' specs/030-three-issue-run/workers/153.md && grep -qF 'not built in this run' specs/030-three-issue-run/workers/153.md && grep -qF 'git push -u origin <own branch>' specs/030-three-issue-run/workers/153.md && grep -qF '(W4)' specs/030-three-issue-run/workers/153.md && grep -qF 'is not the default branch' specs/030-three-issue-run/workers/153.md`.
- [x] T005 Write `specs/030-three-issue-run/roster.tsv` with the three lines of `data-model.md` "Roster", split by TAB. Owner: orchestrator. State: done 2026-12-11. Test: `test "$(awk -F'\t' 'NF==4 && $1 ~ /^worker-/' specs/030-three-issue-run/roster.tsv | wc -l)" = 3`.
- [x] T006 Check FR-002 and the branch rule: the two Owns lists share no path, the check goes red on a shared path, and no branch, remote branch or PR uses the two branch names. Owner: orchestrator. State: done 2026-12-11. Test: `bash specs/030-three-issue-run/check disjoint specs/030-three-issue-run/workers/140.md specs/030-three-issue-run/workers/153.md && ! bash specs/030-three-issue-run/check disjoint specs/030-three-issue-run/workers/140.md specs/030-three-issue-run/workers/140.md && bash specs/030-three-issue-run/check fresh stratum-140_140 && bash specs/030-three-issue-run/check fresh stratum-153`.
- [x] T007 The user types `/stratum:st-autonomous on`, then the text of `specs/030-three-issue-run/contracts/orchestrator-goal.txt` (FR-015, FR-016). The orchestrator never turns the mode on. Owner: user. State: done 2026-12-11. Test: `test -f /home/hyuse/Desktop/stratum/.stratum/autonomous/$CLAUDE_CODE_SESSION_ID`.

---

## Phase 2: Foundational (blocks every worker start)

- [x] T008 Commit the 030 docs on main through the `stratum:st-git` agent, with exact paths: `specs/030-three-issue-run/spec.md`, `decisions.md`, `checklists/requirements.md`, `checklists/coordination.md`, `research/worker-run-facts.md`, `plan.md`, `research.md`, `data-model.md`, `quickstart.md`, `tasks.md`, `contracts/orchestrator-goal.txt`, `contracts/worker-task-text.md`, `contracts/check-commands.md`, `check`, `roster.tsv`, `workers/140.md`, `workers/153.md` (D149, FR-003). Never stage `README.md`, `docs/harness-audit.md`, `docs/workflow-architecture.svg` or `report.md`. Set this line to `done` before the commit, so the folder is clean after it. No push. Owner: orchestrator. State: done 2026-12-11. Test: `bash specs/030-three-issue-run/check base`.
- [x] T009 Gate G1, an operator check that gates the first worker start (T011): clone `HEAD` with `git clone -q --no-local /home/hyuse/Desktop/stratum <scratchpad>/head-check`, run `bash -c '<full test>' > <scratchpad>/g1.exit 2>&1; echo "exit $?" >> <scratchpad>/g1.exit` in `<scratchpad>/head-check` (D149). The run writes its own log: each `FAIL` line and the `exit <code>` line. Red: start no worker, and put the failing test files on the "Needs the user" list. Owner: orchestrator. State: done 2026-12-11. Test: `test "$(git -C <scratchpad>/head-check rev-parse HEAD)" = "$(git -C /home/hyuse/Desktop/stratum rev-parse main)" && grep -qx 'exit 0' <scratchpad>/g1.exit && ! grep -q '^FAIL' <scratchpad>/g1.exit`.

**Checkpoint**: main holds the 030 docs, the suite is green on them, and nothing is pushed.

---

## Phase 3: User Story 1 - Two workers build #140 and #153 with no stop (Priority: P1)

**Goal**: both workers finish round 1 with green tests and a commit, with no key from the user.

**Independent Test**: T019 and T020 green, and no task of this phase has the state `waits for the user`.

- [x] T010 [US1] Red run for FR-018 and D150: the probe and the model checks fail before the start. Owner: orchestrator. State: done 2026-12-11. Test: `! bash specs/030-three-issue-run/check probe stratum-140_140 031 /home/hyuse/Desktop/stratum-140_140 && ! bash specs/030-three-issue-run/check model /home/hyuse/Desktop/stratum-140_140`.
- [x] T011 [US1] After G1 (T009), start #140 alone (FR-018): `bash /home/hyuse/Desktop/stratum/scripts/st-worker.sh start 140 --task specs/030-three-issue-run/workers/140.md --test '<full test>' --lane "/stratum:st-full" --roster specs/030-three-issue-run/roster.tsv --model opus --autonomous --issue 140 --issue-task`. Show the `worker` line. Then start its `stratum:st-monitor` as `skills/st-worker/SKILL.md` step 6 says. A failed start: show the line, run `list`, start nothing again, and put it on the "Needs the user" list. Owner: orchestrator. State: done 2026-12-11. Test: `git rev-parse --verify -q refs/heads/stratum-140_140 && test -s /home/hyuse/Desktop/stratum-140_140/.stratum/approve/owns && grep -qF 'bash $t' /home/hyuse/Desktop/stratum-140_140/brief.md`.
- [x] T012 [US1] Gate G3, an operator check that gates the #153 start (T015): right after T011, while worker-140 is still in Define, run `bash -c '<full test>' > <scratchpad>/g3-140.exit 2>&1; echo "exit $?" >> <scratchpad>/g3-140.exit` one time in `/home/hyuse/Desktop/stratum-140_140`. The clone of G1 is not this place: it has no linked worktree, no `.stratum/approve` and no changed `state.json`. Red: find the cause at once, and #153 does not start. Owner: orchestrator. State: done 2026-12-11. Test: `grep -qx 'exit 0' <scratchpad>/g3-140.exit && ! grep -q '^FAIL' <scratchpad>/g3-140.exit`.
- [x] T013 [US1] Check D150 on worker-140 in its transcript, not its pane. A miss of the `check model` pattern is not red by itself: first read the `model` and `output_config.effort` values in the transcript and show them. Red only when the transcript shows a model other than `claude-opus-5-5`: then start no other worker, and put it on the "Needs the user" list. An effort other than `xhigh` alone does not stop the run: go on, and list it under "Taken while the user was away". Owner: orchestrator. State: done 2026-12-11. Test: `bash specs/030-three-issue-run/check model /home/hyuse/Desktop/stratum-140_140`.
- [x] T014 [US1] FR-018 probe: wait for the first doc commit of worker-140 (its Define gate commit) with the Monitor tool: `until bash specs/030-three-issue-run/check probe stratum-140_140 031 /home/hyuse/Desktop/stratum-140_140; do sleep 60; done`, deadline 120 minutes. A monitor report or the deadline wakes the orchestrator. A slow Define is not red: at the deadline, read the monitor report, and when the worker is still in Define with no dialog, no `dropped` file and no denied commit, arm the wait again. Red is a dialog for the commit, a `dropped` file, or a denied commit. Passed: the check is green, the monitor gave no `needs you` for a commit before it, and `/home/hyuse/Desktop/stratum-140_140/.stratum/state.json` names a folder that starts with `specs/031-`. A dialog for that commit: the pane stays at the dialog, no key is sent, #153 does not start, and both go on the "Needs the user" list. Owner: orchestrator. State: done 2026-12-11. Test: `bash specs/030-three-issue-run/check probe stratum-140_140 031 /home/hyuse/Desktop/stratum-140_140`.
- [x] T015 [US1] Only after T012, T013 and T014 are green, start #153: `bash /home/hyuse/Desktop/stratum/scripts/st-worker.sh start 153 --task specs/030-three-issue-run/workers/153.md --test '<full test>' --lane "/stratum:st-full" --roster specs/030-three-issue-run/roster.tsv --model opus --autonomous --issue 153`, then its monitor. Owner: orchestrator. State: done 2026-12-11. Test: `git rev-parse --verify -q refs/heads/stratum-153 && test -s /home/hyuse/Desktop/stratum-153/.stratum/approve/owns && grep -qF 'bash $t' /home/hyuse/Desktop/stratum-153/brief.md`.
- [x] T016 [US1] Gate G3 for #153, which gates its review (T024): right after T015, run `bash -c '<full test>' > <scratchpad>/g3-153.exit 2>&1; echo "exit $?" >> <scratchpad>/g3-153.exit` one time in `/home/hyuse/Desktop/stratum-153`. Red: find the cause at once, and put it on the "Needs the user" list. Owner: orchestrator. State: done 2026-12-11. Test: `grep -qx 'exit 0' <scratchpad>/g3-153.exit && ! grep -q '^FAIL' <scratchpad>/g3-153.exit`.
- [x] T017 [US1] worker-140 runs round 1 of `/stratum:st-full` in `/home/hyuse/Desktop/stratum-140_140`: spec folder `specs/031-*`, C1 and Q-N1, no push. Owner: worker-140. State: done 2026-12-11 (9 commits, last 7aa7ac3, folder specs/031-atlas-count-check, result.md written). Test: `test -s /home/hyuse/Desktop/stratum-140_140/result.md`.
- [x] T018 [US1] worker-153 runs round 1 of `/stratum:st-full` in `/home/hyuse/Desktop/stratum-153`: spec folder `specs/032-*`, P1 `adopt`, P3 and the D156 push, no P2, no push. Owner: worker-153. State: done 2026-12-11: monitor end `finished`, 19 commits, head 6528818, result file written, no key sent by any agent after N1 (folder specs/032-worker-adopt-push). Test: `test -s /home/hyuse/Desktop/stratum-153/result.md`.
- [x] T019 [US1] When worker-140 is `finished`: run `bash scripts/st-worker.sh result 140` and show it. Then operator check G2, which gates the review T022: run `<full test>` in `/home/hyuse/Desktop/stratum-140_140` and see exit 0 (goal part 1). Then check the branch scope (FR-008, FR-009). Owner: orchestrator. State: done 2026-12-11 (result shown, G2 exit 0 at 7aa7ac3, branch check green). Test: `bash specs/030-three-issue-run/check branch stratum-140_140 specs/030-three-issue-run/workers/140.md 031`.
- [x] T020 [US1] The same for worker-153: `result 153`, G2 in `/home/hyuse/Desktop/stratum-153` (gates T024), branch scope. Owner: orchestrator. State: done 2026-12-11: result shown, `ok branch` and G2 `exit 0` at 6528818, both run by the orchestrator. Test: `bash specs/030-three-issue-run/check branch stratum-153 specs/030-three-issue-run/workers/153.md 032`.

**Checkpoint**: two committed branches with green tests.

---

## Phase 4: User Story 2 - Nothing collides and nothing is lost (Priority: P1)

**Goal**: one true task list, no shared file, no lost question.

**Independent Test**: T006 green, T019 and T020 green, and T021 green after each event.

- [ ] T021 [US2] At each worker event, in the same turn, change the `State:` of its task line here (FR-010). A file that a worker names on the Open line of result.md under rule R1 (FR-008): give it to that worker in a follow-up round only when no running worker owns the file, and write the file in the worker's line; else add a line under "Waiting items". In the same turn, add one line under "Taken while the user was away" for each decision the orchestrator took, each answer it sent through a monitor, each finding it dropped with the reason, and each `needs you` report that waits for the user. Owner: orchestrator. State: running, at each worker event. Test: `bash specs/030-three-issue-run/check board`.

---

## Phase 5: User Story 4 - Each branch is reviewed (Priority: P2, at night)

**Goal**: each branch has its review rounds and no open HIGH or CRITICAL finding.

**Independent Test**: `check review` is green for both branches.

- [x] T022 [US4] Review round 1 of `stratum-140_140`, after G2 (T019). First, the precondition: the Test fails now (no record and no fix file). Then run `/stratum:st-advisor <base commit>` with the review folder `/home/hyuse/Desktop/stratum-140_140`, and show the verdict line word for word. Check each finding against the source, and write a `dropped:` line for a false one. Write the real ones to `specs/030-three-issue-run/workers/140-fix1.md` (fix round form), run `bash scripts/st-worker.sh followup 140 --task specs/030-three-issue-run/workers/140-fix1.md --test '<full test>'`, and continue the monitor. No real finding: no fix round, and T023 is `dropped: no finding`. Owner: orchestrator. State: done 2026-12-11 (fix round 1 finished: commits 384c36a and 225c392, G2 exit 0 at 225c392, branch check green). Verdict line: `REVISE sha256 9a1d00d9fea7dd41e95c8e5a2fca9bf60fe63696a32bda70be21c1916e1e6bc6`. rounds: 1, open HIGH or CRITICAL: 0. Findings: 2 MEDIUM, 3 LOW; 3 go to the fix round, 2 are listed for the user. Test: `bash specs/030-three-issue-run/check review stratum-140_140 1 || test -s specs/030-three-issue-run/workers/140-fix1.md`.
- [x] T023 [US4] Confirming round of `stratum-140_140`, after the fix round is `finished` and its G2 is green: `/stratum:st-advisor <base commit>` again, verdict line word for word. A real HIGH or CRITICAL finding in the same area: one follow-up round that makes the change simpler (`workers/140-fix2.md`), then G2, T019's check, and a `fixed:` line. Still open: "Needs the user". Owner: orchestrator. State: done 2026-12-11. Verdict line: `REVISE sha256 82e53a74af79bd240919ea8a9ea0120e10531085bf344e63ec7b60a3978c8208`. rounds: 2, open HIGH or CRITICAL: 0. Findings: 2 MEDIUM, 2 LOW, all listed for the user; no third round. The branch `stratum-140_140` was ready to push at 225c392. After the user's N4 answer (D158): fix round 2 sent with `followup 140` and `workers/140-fix2.md`, worker round 3 finished at 50627bc; G2 `exit 0` and `ok branch` run by the orchestrator. Confirming review 3: `REVISE sha256 32dc724d19e584bac78f2901ecd033f0ca9b5e391d9928d5ff51dc7ea307e7f1`, 2 MEDIUM, 2 LOW, open HIGH or CRITICAL: 0. The two LOW (old text in `contracts/mutation.md` and `data-model.md` of 031) go in the PR round brief. The two MEDIUM (a typed `111 000` or a Unicode minus passes; new prose such as "the agent files" fails the check) wait for the user (N4a). Test: `bash specs/030-three-issue-run/check review stratum-140_140 2`.
- [x] T024 [US4] Review round 1 of `stratum-153`, as T022, after G3 (T016) and G2 (T020), with `/home/hyuse/Desktop/stratum-153`, `workers/153-fix1.md` and `followup 153`. Owner: orchestrator. State: done 2026-12-11. Verdict line: `REVISE sha256 3d8fa09dca0d5332a12ade1358b5865d132b517479a7e774643fab98d8e866f6`, 8 HIGH, 4 MEDIUM, 1 LOW. Two agents checked each finding against the source with test input: all 8 HIGH hold (3 in part), and one of them is decided behaviour of the worker (D196 of 032) with a wrong report line. Fix round 1 sent with `followup 153` (worker round 2): 8 HIGH and 3 MEDIUM. Listed as open, not in the round: MEDIUM `scripts/st-worker.sh:511` (Owns folders checked against the local commit on a saved machine) and LOW `tests/test_st_worker.sh:3246` (rollback test under a root runner). Test: `bash specs/030-three-issue-run/check review stratum-153 1 || test -s specs/030-three-issue-run/workers/153-fix1.md`.
- [x] T025 [US4] Confirming round of `stratum-153`, as T023, with `workers/153-fix2.md`. Owner: orchestrator. State: done 2026-12-11. Worker round 2 finished at 355c4ae with all 11 fixes; G2 `exit 0` and `ok branch` at 355c4ae, run by the orchestrator. Confirming review: `REVISE sha256 4960a7c209636e6ea2776dfee10068f4dbc8d608fec163316f173a7b7d22b268`, 9 HIGH, 5 MEDIUM, 2 LOW, all new texts. Two agents checked each finding against the source. `/advisor` and Codex agree on each of 17 items (D170, talk recorded in `advisor.md`): 8 fixes in one last narrow round (`workers/153-fix2.md`, sent with `followup 153`), the rest are recorded limits, and no third open review. Worker round 3 finished at bbf3ac5 with all 8 fixes and `ok branch`; the monitor sent no key. The orchestrator read the hook diffs. The repro checks of both check agents pass at bbf3ac5: each hole of both reviews asks or is refused, both allowed push forms pass, adopt and `start --autonomous` pass under zsh, 114 adopt test rows pass, no path that worked at 355c4ae fails. One regression found: 2 of 75 git commands of the plugin's own texts now get "could not parse" (`skills/st-research/SKILL.md:16`, `skills/st-build/advisor.md:20`). Small round `workers/153-fix3.md` (worker round 4) fixed both texts at 76c6d06 and recorded two more known limits; `ok branch` against the Owns lists of all four rounds. The review is closed with no third round (D170). G2 runs at the PR head. Test: `bash specs/030-three-issue-run/check review stratum-153 2`.
- [x] T026 [US4] Night end: do not say "Build done.", keep autonomous mode on, keep each pane, and run no `close`, no `autonomous-off` and no handoff, because the follow-up rounds need the entry of this session (plan R9). Write the "Needs the user" list below in short, simple words (FR-017), show it and this file in the conversation, and say that each step that is left needs the user (goal). Each branch with no open HIGH or CRITICAL finding is "ready to push" (FR-013). Under "Taken while the user was away" (D152), check the lines that T021 wrote as the events came, and add each gate answer that each worker gave itself (from the worker's `decisions.md`). For SC-002, write the line `Night needs-you reports: <n>`: the number of monitor `needs you` reports at night that waited for the user, each named, checked against the `pass` lines of each monitor record file (`<folder>/record.tsv`). A `needs you` for a dialog has no record line, so the reports are the count and the `pass` lines are the cross-check. Owner: orchestrator. State: done 2026-12-11 (#140 is ready to push; #153 waits for the user at N1). Test: `bash specs/030-three-issue-run/check board && awk '/^## Needs the user/{f=1;next} /^## /{f=0} f && NF > 40 {bad=1} END{exit bad}' specs/030-three-issue-run/tasks.md && grep -q '^## Taken while the user was away' specs/030-three-issue-run/tasks.md && grep -qE '^Night needs-you reports: [0-9]+' specs/030-three-issue-run/tasks.md && test -z "$(git ls-remote --heads origin stratum-140_140 stratum-153)"`.

**Checkpoint**: the goal ends here.

---

## Phase 6: User Story 4 - PRs and merges (Priority: P2, waits for the user)

- [ ] T027 [US4] Commit the run changes of `specs/030-three-issue-run/` on main through `stratum:st-git`, with exact paths (this file, `decisions.md`, `workers/*-fix*.md`). Owner: orchestrator. State: running, first commit of the run changes made at the night end; again when the user is back. Test: `test -z "$(git status --porcelain -- specs/030-three-issue-run)"`.
- [x] T028 [US4] Push main one time with the user's key, before the first PR (D149, D151). Owner: user. State: done 2026-12-11 on the user's "push": `6919c48..ff85cf2`. Test: `git fetch -q origin main && test "$(git rev-parse main)" = "$(git rev-parse origin/main)"`.
- [x] T029 [US4] PR round of worker-140: write `specs/030-three-issue-run/workers/140-pr.md` (PR round form, `Part of #140`), run `followup 140`. The push takes one key from the user in the worker pane. Owner: worker-140. State: done 2026-12-11: worker round 4 after D163, doc fix 5c1a20c, the user gave the push key in the pane, draft PR https://github.com/HyuseCS/stratum/pull/156 is open at 5c1a20c. Test: `test "$(gh pr list --head stratum-140_140 --state open --json number -q length)" = 1`.
- [x] T030 [US4] Report the #140 PR "ready to test" with its URL and workspace when every check passed and the body does not close #140 (FR-004, FR-013). Merge nothing. Owner: orchestrator. State: done 2026-12-11: PR #156 is ready for review, its one check `test` passed, and its body says `Part of #140`. A PR with no check is not ready. Test: `test "$(gh pr view stratum-140_140 --json statusCheckRollup -q '.statusCheckRollup | length')" -ge 1 && test "$(gh pr view stratum-140_140 --json statusCheckRollup -q '[.statusCheckRollup[] | select(.conclusion != "SUCCESS")] | length')" = 0 && ! gh pr view stratum-140_140 --json body -q .body | grep -qi 'closes #140'`.
- [x] T031 [US4] The user tests and merges the #140 PR first (FR-013). Then the orchestrator runs `git pull --ff-only origin main` in the main checkout. Owner: user. State: done 2026-12-11: on the user's "merge 156 if good" the orchestrator ran the PR test plan (atlas check 34 counts, mutate.py 42 of 42, quickstart `same`, Q-N1 struck through in a browser render, CI passed) and merged PR #156 as 3b0c7fd; main pulled with `--ff-only`. Test: `test "$(gh pr view stratum-140_140 --json state -q .state)" = MERGED`.
- [ ] T032 [US2] Main and PR round of worker-153, only after the #140 merge (FR-014): write `workers/153-main-pr.md` (main and PR round form, `Part of #153`), run `followup 153`. The worker takes main, runs the tests, commits, then runs st-pr: one push key from the user. Owner: worker-153. State: running 2026-12-11: `workers/153-main-pr.md` sent with `followup 153` (worker round 5) after the regression round; it merges `origin/main` (50ac263), and its Owns list holds the files of all four earlier rounds. Test: `bash specs/030-three-issue-run/check current stratum-153 && test "$(gh pr list --head stratum-153 --state open --json number -q length)" = 1`.
- [ ] T033 [US4] Report the #153 PR "ready to test" the same way as T030: at least one check, every check passed, and the body does not close #153 (P2 is open, D154). Owner: orchestrator. State: waits for T032. Test: `test "$(gh pr view stratum-153 --json statusCheckRollup -q '.statusCheckRollup | length')" -ge 1 && test "$(gh pr view stratum-153 --json statusCheckRollup -q '[.statusCheckRollup[] | select(.conclusion != "SUCCESS")] | length')" = 0 && ! gh pr view stratum-153 --json body -q .body | grep -qi 'closes #153'`.
- [ ] T034 [US4] The user tests and merges the #153 PR. Then `git pull --ff-only origin main`. Owner: user. State: waits for T033. Test: `test "$(gh pr view stratum-153 --json state -q .state)" = MERGED`.

---

## Phase 7: User Story 3 - The 8 items of #143 (Priority: P2, waits for the user)

**Goal**: 8 decisions in the user's words, then one worker builds the ones that change something.

**Independent Test**: T035 green, and each "In scope" part of `workers/143.md` names one D number.

- [x] T035 [US3] Precondition: `check decisions` fails before the first question. Then ask the user the 8 items of #143 in this session, one at a time, each with a recommended answer. Write each decision to `specs/030-three-issue-run/decisions.md` in the form of `data-model.md` before the next question (FR-006). Items 2 and 4 ask for the user's usage facts. Owner: user. State: done 2026-12-11: D159 to D162 and D164 to D167, one line per item, `ok decisions`. Test: `bash specs/030-three-issue-run/check decisions`.
- [x] T036 [US3] Write `specs/030-three-issue-run/workers/143.md` from the decision lines only (FR-007), in the round-1 form. A part that changes a file of an unmerged worker branch is not in it: add it under "Waiting items". An item decided "no change" or "wait for data" goes under "Out of scope" with its reason. Owner: orchestrator. State: done 2026-12-11: round 1 holds D161 (first half), D162, D164 and D166; `ok text`, `ok fresh`, `ok disjoint` with 153.md and with 140.md; the Owns list was also compared with the real diff of both worker branches. W5 to W8 hold the parts that wait. Test: `bash specs/030-three-issue-run/check text specs/030-three-issue-run/workers/143.md 033 && bash specs/030-three-issue-run/check fresh stratum-143 && { test "$(gh pr view stratum-153 --json state -q .state)" = MERGED || bash specs/030-three-issue-run/check disjoint specs/030-three-issue-run/workers/143.md specs/030-three-issue-run/workers/153.md; } && { test "$(gh pr view stratum-140_140 --json state -q .state)" = MERGED || bash specs/030-three-issue-run/check disjoint specs/030-three-issue-run/workers/143.md specs/030-three-issue-run/workers/140.md; }`.
- [x] T037 [US3] Start #143 when autonomous mode is on (the user turns it on again if it is off, FR-015): `bash /home/hyuse/Desktop/stratum/scripts/st-worker.sh start 143 --task specs/030-three-issue-run/workers/143.md --test '<full test>' --lane "/stratum:st-full" --roster specs/030-three-issue-run/roster.tsv --model opus --autonomous --issue 143`, then its monitor, then G3 in `/home/hyuse/Desktop/stratum-143` (the run writes its log to `<scratchpad>/g3-143.exit`, as T016). G3 gates the #143 review (T039). Owner: orchestrator. State: done 2026-12-11: started from base a48a435 after the second push of main, monitor on, G3 run started. Test: `git rev-parse --verify -q refs/heads/stratum-143 && test -s /home/hyuse/Desktop/stratum-143/.stratum/approve/owns && grep -qF 'bash $t' /home/hyuse/Desktop/stratum-143/brief.md`.
- [ ] T038 [US3] worker-143 runs round 1 of `/stratum:st-full`: spec folder `specs/033-*`, no push. Owner: worker-143. State: running 2026-12-11. Test: `test -s /home/hyuse/Desktop/stratum-143/result.md`.
- [ ] T039 [US3] `result 143`, G2 in `/home/hyuse/Desktop/stratum-143`, and the review rounds as T022 and T023 (`workers/143-fix1.md`, `workers/143-fix2.md`). Owner: orchestrator. State: waits for T038. Test: `grep -qx 'exit 0' <scratchpad>/g3-143.exit && bash specs/030-three-issue-run/check branch stratum-143 specs/030-three-issue-run/workers/143.md 033 && { bash specs/030-three-issue-run/check review stratum-143 1 || bash specs/030-three-issue-run/check review stratum-143 2; }`.
- [ ] T040 [US3] Main and PR round of worker-143, only after the #153 merge (`workers/143-main-pr.md`, FR-014): one push key. Owner: worker-143. State: waits for T034. Test: `bash specs/030-three-issue-run/check current stratum-143 && test "$(gh pr list --head stratum-143 --state open --json number -q length)" = 1`.
- [ ] T041 [US3] Report the #143 PR "ready to test" as T033: at least one check, every check passed, and the body does not close #143. Owner: orchestrator. State: waits for T040. Test: `test "$(gh pr view stratum-143 --json statusCheckRollup -q '.statusCheckRollup | length')" -ge 1 && test "$(gh pr view stratum-143 --json statusCheckRollup -q '[.statusCheckRollup[] | select(.conclusion != "SUCCESS")] | length')" = 0 && ! gh pr view stratum-143 --json body -q .body | grep -qi 'closes #143'`.
- [ ] T042 [US3] The user tests and merges the #143 PR last. Then `git pull --ff-only origin main`. Owner: user. State: waits for T041. Test: `test "$(gh pr view stratum-143 --json state -q .state)" = MERGED`.

---

## Phase 8: Polish (after the merges)

- [ ] T043 Close each merged worker with `bash scripts/st-worker.sh close <id>`, and show each monitor record file, the approvals and the answers given by the orchestrator (`skills/st-worker/SKILL.md` step 6 end). Owner: orchestrator. State: worker-140 closed 2026-12-11 on the user's cleanup word after the #156 merge: workspace closed, worktree folder and merged local branch removed, monitor folder revoked, no record file (no answer was sent). The remote branch stays for the user. worker-153 and worker-143 wait for T042. Test: `! bash /home/hyuse/Desktop/stratum/scripts/st-worker.sh list | grep -qE 'worker-(140|153|143)'`.
- [ ] T044 Turn autonomous mode off: `bash scripts/st-worker.sh autonomous-off --roster specs/030-three-issue-run/roster.tsv`. Owner: orchestrator. State: waits for T043. Test: `! test -e /home/hyuse/Desktop/stratum/.stratum/autonomous/$CLAUDE_CODE_SESSION_ID`.
- [ ] T045 Bump the version in `.claude-plugin/plugin.json` on main and commit it. Push only on the user's word (FR-009, outside the goal). Owner: orchestrator. State: first bump made 2026-12-11 on the user's "bump" after the #156 merge (0.27.8 to 0.27.9), and issue #140 closed with a comment on the user's word; the next bump waits for the user after the later merges. Test: `git diff --name-only HEAD~1 HEAD | grep -qx .claude-plugin/plugin.json`.
- [ ] T046 Commit the last changes of `specs/030-three-issue-run/` on main through `stratum:st-git`, with exact paths. Owner: orchestrator. State: waits for T045. Test: `test -z "$(git status --porcelain -- specs/030-three-issue-run)"`.
- [ ] T047 Set `modelSettings."claude-opus-5-5".effortLevel` back to `high` in `~/.claude/settings.json` (D150), with the Edit tool. Owner: orchestrator. State: waits for T043. Test: `test "$(jq -r '.modelSettings."claude-opus-5-5".effortLevel' ~/.claude/settings.json)" = high`.

---

## Needs the user

Written at T026. One line for each step that waits for the user, in short, simple words.

- N1. Done 2026-12-11 by the user. worker-153 waited at a git guard dialog. Step 1: in workspace `stratum / 153: 153 adopt, autonomous text, pu`, tab `worker-153`, press `2` (No). Step 2: type "N1 done" in this session.
- N2. Why N1: the worker tested the guard script with the words `git push` in one Bash command. It does not push. The dialog is cut off, so no agent may answer it.
- N3. After "N1 done", the orchestrator starts the monitor of worker-153 again and gives it the rule of N3a for the worker. Later it runs gate G2 and the two review rounds (T020, T024, T025).
- N3a. The rule: "Do not put the words git push in a Bash command. Put the test strings in a file with the Write tool, or in tests/test_git_guard.py, and run the file."
- N4. Done 2026-12-11 (D158): fix the first. Two MEDIUM findings on #140: the count rule still passes `-48` and `111e3`, and the worker waived its plan review after a task was removed. Say fix or accept.
- N4a. Done 2026-12-11: accepted (D163). Review 3 of #140 has two MEDIUM findings in the count rule again. Say accept or fix. Pick: accept, then the PR round.
- N5. Done 2026-12-11. Push main one time: one key in this session, before the first PR (T028).
- N6. Done 2026-12-11, PR #156 merged. #140 PR round: one push key in the worker-140 pane. Then test the PR and merge it (T029, T030, T032).
- N7. #153 PR round, after the #140 merge: one push key, then test and merge (T031 to T034). Do the live push check W4 after the merge.
- N8. Done 2026-12-11. Answer the 8 items of #143 in this session, one at a time (T035). Then its worker starts.
- N12. Done 2026-12-11 (D161 changed): the old spec folders stay, and only the 10 spike files go, in round 1 of worker-143.
- N13. Done 2026-12-11 on the user's "push". The base of worker-143 is on GitHub before its start.
- N9. Keep this session open and do not type `/clear`. The follow-up rounds work only from this session (plan R9).
- N10. After the merges: say "bump" for the version bump (T045). The orchestrator then sets the Opus effort back to `high` (T047).
- N11. Done 2026-12-11 (O96): the user committed `README.md` and `docs/workflow-architecture.svg` as 50ac263 and pushed main (d564d72..50ac263). Main on GitHub holds each run commit, so the #153 main and PR round can take it.

## Taken while the user was away

Written as the events come (T021), checked at T026 (D152).

Night needs-you reports: 1

The one report is N1 (worker-153, a git guard dialog). No monitor folder has a record file: each of the two folders holds only `beat` and `owner`. So no monitor sent an answer, an approve, a pass or a resend in the night. The No key that the worker-153 monitor tried was refused and left no record line.

- D153. Each worker answers its own lane gates from its brief. Reviewed: Codex plan review, advisor.
- D154. #153 P2 is not built in this run (W1). Reviewed: Codex plan review, advisor.
- D155, then D156. The design of the no-key push for the #153 worker, with three conditions. D156 fixes the HIGH finding F1 of Inspect. Reviewed: advisor, Inspect, second Codex plan review.
- D157. OK to build at the build gate. Reviewed: Codex two times, Inspect, advisor three times. No HIGH or CRITICAL finding was open.
- Small edit: T002 has no red check for FR-015, because the user turned autonomous mode on before it.
- Small edit: the #153 brief says the likec4 package is in the npx cache, and the worker does not wait if the command asks for a key.
- Small edit: the gate runs G1 and G3 write their own log (second Codex review, MEDIUM).
- Small edit: both briefs start each lane phase with the Skill tool, and rule R1 names a file and does not wait (advisor).
- Dropped: the shell lines of the T001 build agent that write files. They wrote test files in the scratchpad only, and no project file.
- T013: worker-140 runs on `claude-opus-5-5` with effort `xhigh` (35 and 13 lines in its transcript).
- T014: the first doc commit of worker-140 (`e1ab03c`, 4 files in `specs/031-atlas-count-check/`) passed with no dialog, no `dropped` file and no key. Way K1 works on Claude Code 2.1.337.
- T016: gate G3 for #153 is green, and worker-153 runs on `claude-opus-5-5` with effort `xhigh`.
- worker-140: its monitor ended with `stopped` one time, while the worker waited on its own Codex plan review (a shell and a watch still ran in its pane). It was not a real stop. I continued the same monitor and sent nothing to the worker.
- Harness limit found: when a worker is idle and waits on its own background work (a Codex review, a long test run), `st-worker.sh wait` returns `state stopped` at once, so the monitor cannot keep its watch and ends. In this run the orchestrator waits for the next commit or the result file of that worker, then continues the same monitor. During that time the worker has no monitor. This is a fact for #143 item 2.
- worker-140 finished round 1: 9 commits, last `7aa7ac3`, G2 `exit 0`, branch check green. Its monitor sent no answer and made no big decision.
- #140 review round 1 (Codex, headless): `REVISE`, 2 MEDIUM and 3 LOW, no HIGH. Sent to the fix round `workers/140-fix1.md`: the count rules read only a part of a longer number (MEDIUM, `tests/test_harness_model.sh:548`), a missing atlas file gives a traceback (LOW, `:571`), the quickstart compare leaves out `CH` (LOW).
- #140 review, real but not fixed: the worker waived its plan review after a Codex LOW finding removed one task, which the advisor rules count as an approach change (MEDIUM, `specs/031-atlas-count-check/advisor.md:7`). The worker's own decisions review says the same. No file is wrong. For the user to judge.
- #140 review, not for this repo: the Open questions tab of `atlas.html` also shows the resolved question (LOW, `atlas.html:320`). The text comes from the system-atlas template outside this repo, as C2 does (W3).
- worker-140 Open line: its decision numbers D158 to D164 can be the same as numbers of worker-153; Q-N2 cites `ponytail-activate.js:125` and the copy is at `:123` now (not in scope); it skipped the Close lessons step and the docs graph step under R1; no atlas rebuild ran.
- worker-153, `needs you` report 1 (waits for the user): in Inspect, the worker ran one Bash command that sends test strings with the words `git push` to `hooks/st-git-guard.py`. The git guard reads the command text and asks. The dialog is cut off (4 more lines). The monitor tried the No key, and `st-worker.sh answer` refused it, because a line "4 more lines" comes after the options (`scripts/st-worker.sh:612`). The monitor and the orchestrator sent nothing. No agent may answer a push dialog. Second harness limit for #143 item 2 and for #153: a worker that tests the guard with the words `git push` in a Bash command stops at a dialog that no agent can answer.
- worker-140 finished its fix round: commits `384c36a` and `225c392`, G2 `exit 0` at `225c392`, branch check green. The count rules now match only a whole number, a missing atlas file gives a FAIL line, and the quickstart compare has `CH`.
- #140 confirming review (Codex, headless): `REVISE`, 2 MEDIUM and 2 LOW, no HIGH. No third round: the rule is one fix round and one confirming round, and a MEDIUM or LOW finding passes. All four are real and are listed for the user (N4): the count rule still passes `-48 skill folders` and `111e3` (MEDIUM, `tests/test_harness_model.sh:579`); the plan waiver, the same finding as in round 1 (MEDIUM); a comma count fails with a "no phrase" line that does not show the typed and the real count (LOW, `:581`); only a missing `SYSTEM.md` reaches the new FAIL line, because node stops first on a missing `data.mjs` or `atlas.html` (LOW, `:569`). My view for N4: one simpler rule fixes the first and third: take the whole word before the count words and compare it as text with the real count.
- Gate answers worker-140 gave itself (`specs/031-atlas-count-check/decisions.md`, D158 to D164 and its gate list): scope is C1 and Q-N1 only; the check goes in `c_atlas` of the test that exists; real counts come from the repo; Q-N1 closes in the builder form; spec gate agreed; Plan gate with no open decision; from the Codex plan review it took "drop the base compare task" and dropped one LOW; at Inspect it took three LOW fixes and dropped one; build OK; it dropped two LOW in its US1 review and took one LOW in its US2 review.
- Gate answers worker-153 gave itself so far (`specs/032-worker-adopt-push/decisions.md`, D180 to D196): `adopt <id> --pane <pane id> --roster <file>`; `adopt` writes no push mode, so a push in an adopted session still asks; `adopt` refuses a run from a worker worktree and undoes its writes when its own lookups fail; `start --autonomous` writes `"push": "auto"`; while the push mode is set, a `git remote` write asks; a worker cannot write `.stratum/git-guard.json`; the on reply of P3 gets one more sentence; Plan decisions OD1 and OD2 with option A. Its numbers start at D180, so they do not meet the numbers of worker-140.
- Push seen, not made by the orchestrator: `origin/main` moved to `6919c48` (the 030 spec commit) on 2026-12-11 at 00:27, "update by push" in the reflog. GitHub's main is at `6919c48`. I cannot tell who pushed. No Bash call of this session or of its 12 subagents ran a `git push` (searched in the transcripts), and both workers started after that time. Local main is 4 commits in front of GitHub, and the last night-end commit comes on top. No worker branch is on GitHub.
- worker-153: the same event in its Plan phase. It waited on its own Codex plan review, and an unsent word "continue" was in its input box. I continued the same monitor and sent nothing to the worker.

## Waiting items

- W1. #153 P2 (the allow rule for `st-worker.sh answer`): not built in this run (D154). Owner: user. State: waits for the user.
- W2. `docs/harness/atlas/data.mjs:169-170` push text after the D156 change: the #140 worker owned the file and is closed now. It is part of the atlas text update after the last merge (D165). Owner: orchestrator. State: waits for T042.
- W3. #140 C2 (atlas layout): outside this repo (D142). Owner: user. State: waits for the user.
- W5. #143 item 1 (D159): the README front door and the command doc. `README.md` is a file of the #153 branch. Owner: worker-143. State: waits for T034.
- W6. #143 item 8 (D167): the README line "tested on Linux only". Owner: worker-143. State: waits for T034.
- W7. #143 item 3, second half (D161): the old spec folders and the spikes. No rule leaves files out of the installed plugin, so "out" means 420 tracked files deleted or moved to another repo. `specs/013-harness-diagram/decisions.md` feeds the atlas check and the `specs/022-worker-monitors` contracts feed `tests/test_worker_rules.sh`. Owner: user. State: closed 2026-12-11 by the user's O92 (D161 changed): the old spec folders stay, and the 10 spike files are in round 1 of worker-143.
- W8. #143 item 5 (D164): the label at `docs/harness/model/scripts.c4:121` and the rebuilt `docs/harness/README.md`, a file of the #153 branch. Owner: worker-143. State: waits for T034.
- W9. Found 2026-12-11: the #153 guard passes a worker push with no key only when the push is the whole Bash command (D197 of spec 032). `/stratum:st-pr` step 6.1 (`skills/st-pr/SKILL.md:86`) lets the model join the push and the fetch in one command, as worker-140 did, and that form still asks. Fix: st-pr says to run the push as its own command. The file is in the Owns list of worker-143. Owner: worker-143. State: goes in the round after T034, with W5, W6 and W8.
- W4. A live push check of the D156 change after the #153 merge, with the user present: a worker in autonomous mode pushes its own branch, and the push shows no guard `ask`. The guard change removes only its own `ask`: the auto-mode classifier still judges each push, and the #153 worker tests with fakes only. Owner: user. State: waits for T034.

## Dependencies and order

- Phase 1 → Phase 2 → T011. G1 (T009) gates T011. G3 (T012), T013 and T014 gate T015.
- US1 (T017, T018) and the US4 night reviews: worker-140 and worker-153 share no file (T006), so they run at the same time once T015 starts. The review of one branch does not wait for the other.
- US2 (T021) runs the whole time.
- Phase 6 and Phase 7 wait for the user. Merge order: #140 (T031), #153 (T034), #143 (T042). The #153 PR opens only after the #140 merge (T032), and the #143 PR only after the #153 merge (T040). Each of those rounds takes main first (FR-014).
- US3 shares no file with US1 at night: the grill writes only `decisions.md`.
- T047 is the last task of the run that changes a file.

## Parallel example

```text
T017 and T018: two workers in two worktrees.
T022 and T024: two reviews of two branches (each writes only its own fix file).
```

## Implementation strategy

MVP: Phases 1 to 3 and T021 (two committed branches with green tests). Then the night reviews (Phase 5). Phases 6 to 8 come when the user is back.
