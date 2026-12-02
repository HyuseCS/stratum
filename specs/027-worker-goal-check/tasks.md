---

description: "Task list for the worker goal check that can end"
---

# Tasks: Worker goal check that can end

**Input**: Design documents from `/specs/027-worker-goal-check/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/goal-prompt.md, quickstart.md

**Tests**: test first. The test task comes before the build task and must show `FAIL` lines before the build.

**Organization**: User Story 1 (goal text, hand-back sentence) and User Story 2 (round header) change the same files, so one test task and one build task cover both stories.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- No task is `[P]`, `[lock]` or `[screen]`.
- Build rules for every build task: minimal code, no new function, option or abstraction, no explanatory comment (only a `# ponytail: <limit>, <when to upgrade>` marker), and no other line changes.
- The exact texts are in contracts/goal-prompt.md. Copy them word for word.
- Line numbers are from before T001. T001 adds and removes lines, so later lines move. Find each place by its variable or check name.
- The test command of T002 runs every test file that reads `skills/st-worker/SKILL.md`: `bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_state.sh && bash tests/test_on_demand.sh`. T001 runs its two test files with `;`, so the red set of the second file shows even when the first file fails.

---

## Phase 1: User Story 1 and User Story 2 (Priority: P1) 🎯 MVP

**Goal**: `start`, `goal` and `followup` send the new goal text (FR-001, FR-002, FR-003, FR-005, FR-006). The `followup` round header no longer says that earlier round tasks still apply (FR-004). The st-worker skill tells the orchestrator to write a hand-back in the goal's words (FR-007).

**Independent Test**: the five test files are green with the new checks. Then quickstart.md section 2.2 (US1) and section 2.3 (US2).

### Tests

- [ ] T001 [US1] [US2] Goal text, round header and hand-back sentence tests in tests/test_st_worker.sh and tests/test_worker_rules.sh, red until T002.
  - Goal text: replace the literal `P` at tests/test_st_worker.sh line 267 with the new goal prompt of contracts/goal-prompt.md, with `` \`$testcmd\` `` for `<test>` and branch `repo-t004`. Write the backticks around `## Round ` and `# Brief:` as `` \` `` inside the double quotes. `P` stays the one literal goal text in the file.
  - Followup: delete the `fuP=` line (line 2225), and use `"$P"` in place of `"$fuP"` in the FU1 "one /goal prompt" check (line 2231). Today `fuP` is the same text as `P` (checked).
  - Real-branch worker: replace the `P94=` literal (line 2324) with `P94=${P//repo-t004/repo-94}`. Today `P94` differs from `P` only by the branch `repo-94` (checked).
  - Length edges, after P6 (line 578-579): `n=$((4000 - ${#P} + ${#testcmd}))` and `t4000=$(head -c "$n" /dev/zero | tr '\0' x)`. P6b: `fresh; run bash "$script" start T004 --task "$task" --test "$t4000" --lane "$lane" --roster "$roster"`, then `check "P6b a /goal prompt of exactly 4000 characters starts" '[ $rc = 0 ]'`. P6c: the same start with `--test "${t4000}x"`, then `prej P6c "The /goal prompt is over 4000 characters."`.
  - Round header: after the FU1 "brief starts with the round 2 text" check (line 2229) add `check "FU1 line 3 of brief.md is the round 2 header" '[ "$(sed -n 3p "$lw/brief.md")" = "<header>" ]'`, with `<header>` the round header of contracts/goal-prompt.md and `<n>` = 2. After the FU2 check (line 2234) add the same check named "FU2 line 3 of brief.md is the round 3 header", with `<n>` = 3.
  - Hand-back sentence: in tests/test_worker_rules.sh, add one row right after the `W43|` row (line 46) of the first table: `W44|skills/st-worker/SKILL.md|` followed by the hand-back sentence of contracts/goal-prompt.md, word for word.
  - Before T002 these must show `FAIL`: in tests/test_st_worker.sh S1 "one agent prompt with P", S3, R1, R11, FU1 "one /goal prompt", RB2 (both), OW5, NM1, P6c (3 lines), the FU1 and FU2 header checks, and NC1, NC2, NC3 and NC7 "real script is green" (18 lines). In tests/test_worker_rules.sh: W44. P6b passes before and after. A scratch copy of the repo with these tests showed exactly this red set on the old files, and after T002: tests/test_st_worker.sh 1033 ok with 0 FAIL, W44 ok, and the other three files exit 0.
  - Test: bash tests/test_st_worker.sh; bash tests/test_worker_rules.sh.

### Implementation

- [ ] T002 [US1] [US2] New goal text and round header in scripts/st-worker.sh, and the hand-back sentence in skills/st-worker/SKILL.md.
  - scripts/st-worker.sh line 129, in `goalp()`: replace the `P=` string with the goal prompt of contracts/goal-prompt.md, with `$test` for `<test>` and `$1` for `<branch>`, every backtick written as `` \` ``. Keep line 130 (the 4000-character refusal) and the callers at lines 404, 495 and 515 as they are. Do not touch the headless `HP` line (line 950).
  - scripts/st-worker.sh line 528, in `followup`: replace the second `printf` argument with the round header of contracts/goal-prompt.md, with `$r` for `<n>`. Keep the `## Round %s` line, the format string and every other line of the block.
  - skills/st-worker/SKILL.md step 2 (line 15): add the hand-back sentence of contracts/goal-prompt.md right after `then write the result file with the PR URL on the Open line."` and before `Read the project's worktree naming rule`, with one space on each side. Change no other text in step 2: issue #128 may edit it in another worker.
  - Test: bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_state.sh && bash tests/test_on_demand.sh.

**Checkpoint**: the five test files are green. Both stories are built.

---

## Phase 2: Polish & Cross-Cutting Concerns

- [ ] T003 Live run, an operator check given to the orchestrator: run quickstart.md section 2 (sections 2.1 to 2.5) by hand in a herdr pane and record pass or fail for SC-001, SC-002 and SC-003 in the PR body, with the plan.md PR body note (the longest test command plus branch name goes from 3872 to 3437 characters). The worker does not run it. It gates the first release: the merge of branch `stratum-129` to main. It does not gate the build. On the revision that passed T002, do not run the test files again: go straight to the live run. Test: quickstart.md section 2 by hand.

---

## Dependencies & Execution Order

- T001 → T002 → T003, one after the other.
- User Story 1 and User Story 2 share files (`scripts/st-worker.sh`, `tests/test_st_worker.sh`), so they do not run at the same time. T001 and T002 each cover both stories.
- T003 needs T002 built, and a herdr pane.

## Parallel Opportunities

None. T001 and T002 touch the same files, and T002 needs T001's red tests first.

## Implementation Strategy

1. T001, T002: the goal text fixes round 1 workers and gives later rounds the newest-round rule. The round header stops telling the worker that earlier round tasks apply. The skill sentence makes the brief use the goal's hand-back words.
2. T003 before the merge to main.

## Notes

- Verify the test task shows its `FAIL` lines before the build task.
- Commit after each task.
