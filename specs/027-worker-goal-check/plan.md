# Implementation Plan: Worker goal check that can end

**Branch**: `stratum-129` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/027-worker-goal-check/spec.md`

## Summary

A pane worker's `/goal` never ends when its brief gives tasks back to the orchestrator. The goal text says "read brief.md ... and follow it", and the goal check reads that as "do every task in brief.md", in every round.

The fix changes two strings in `scripts/st-worker.sh` and adds one sentence to `skills/st-worker/SKILL.md`:

1. `goalp()` (line 128-131) builds a new goal text. The condition holds only facts the check can see in the transcript, and it names the newest round. The "read brief.md first" part is a start step, outside the condition. `start`, `goal` and `followup` send it, as today. `resend` sends the prompt that is already typed in the input box.
2. The round header that `followup` writes (line 528) no longer says the rest of the brief still applies. Only the facts, team rules and result format still apply.
3. Step 2 of `skills/st-worker/SKILL.md` gets one sentence (FR-007): the orchestrator writes each task the worker must not do in the task text with the goal's words, `<task id> is given to the orchestrator: do not run it, and name it on the Open line of result.md.` So the brief and the goal use the same words.

The exact texts are in [contracts/goal-prompt.md](contracts/goal-prompt.md). No new function, option or file.

## Technical Context

**Language/Version**: Bash 5 (`scripts/st-worker.sh`)

**Primary Dependencies**: Claude Code `/goal` (installed 2.1.332), herdr `agent prompt`. No change to either call.

**Storage**: files in the worker worktree: `brief.md`, `result.md`, `result-round<n>.md`. No format change.

**Testing**: `bash tests/test_st_worker.sh` (herdr stub, 1027 checks, green at the plan start, about 90 s). `bash tests/test_worker_rules.sh` greps skill phrases. `tests/test_lane_steps.sh`, `tests/test_state.sh` and `tests/test_on_demand.sh` also read `skills/st-worker/SKILL.md`. All four are green at the plan start. The live proof is a manual run in [quickstart.md](quickstart.md).

**Target Platform**: Linux and macOS shells that run herdr and Claude Code.

**Project Type**: CLI script in a Claude Code plugin.

**Performance Goals**: N/A

**Constraints**: the goal text is one line, starts with `/goal ` (`unsent()` at `scripts/st-worker.sh:254` greps for it), and is at most 4000 characters (Claude Code limit). The fixed part of the new text is 563 characters, so a test command plus branch name of up to 3437 characters fits.

**Scale/Scope**: two strings in one script, one sentence in one skill, the matching test checks.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- `.stratum/constitution.md` does not exist in this repo (base repo, no constitution). No app `ORDINANCE.md` applies.
- The spec has no `Program:` line. No program decisions apply.
- User rules that bind the build: minimal code, no new function, option or abstraction, no explanatory comments (only `# ponytail:` markers), test first.

Result: pass. Re-check after Phase 1: pass, the design adds no file and no option.

## Design choices (checklist answers)

The checklist is [checklists/goal-check.md](checklists/goal-check.md). Each point that needs a plan choice:

- CHK001: the condition holds four facts: the test command exits 0, the commit on the branch, `result.md` is written, and the newest-round task list. The check sees the first three from tool calls and their output. It sees the task list and the hand-back words only through the worker's read of `brief.md` in the transcript. See risk R1 in [research.md](research.md).
- CHK002: "given to the orchestrator by brief.md" means the brief's words give the task back. The worker's own choice to skip a task does not count. The new SKILL.md sentence makes the brief say it in the goal's words: `<task id> is given to the orchestrator`. The check can tell the two apart only while the brief read is in the transcript (R1), so it may miss a task the worker named on the Open line on its own. The orchestrator's review of `result.md` before the merge (`skills/st-worker/SKILL.md` step 7 and 8) is the guard (spec Edge Cases).
- CHK003: the start step goes last, after the label "Start step, not part of the condition:".
- CHK004: fixed part 563 characters. A test command plus branch up to 3437 characters fits. A new test checks the exact 4000 and 4001 edges.
- CHK005, CHK006: "newest round" has one meaning: from the first line of `brief.md` to the next line that starts with `## Round ` or `# Brief:`, else to the end of the file. A round 1 brief starts with `# Brief:` and has no `## Round` line, so its newest round is the whole file.
- CHK007: the round header says the tasks of earlier rounds are closed, and the facts, team rules and result format still apply.
- CHK008: `goalp` is the one source. `start` (line 404), `goal` (line 495) and `followup` (line 515) call it. `resend` presses Enter on the prompt that is already in the box. The headless goal (`HP`, line 950) is a different text with no rounds and no `result.md`, and FR-005 does not name it: no change.
- CHK009: a worker that runs now keeps its old goal until its next `goal` or `followup`, which send the new text. Its old round headers stay in its `brief.md`. The new goal text says that earlier round tasks do not count, so the old header words do not keep the goal open. No migration step.
- CHK010, CHK011: [quickstart.md](quickstart.md) gives the exact repo, task files, test command and checks. Each task file makes the worker end one turn before its own task is done, so a "not met" verdict must show. That is the check for SC-003 that can fail.
- CHK012: the exact text is in [contracts/goal-prompt.md](contracts/goal-prompt.md), and `tests/test_st_worker.sh` checks it word for word.

## Security note

The change touches a contract (the goal text and round header, a CLI-visible text: T002) and an external service (the `/goal` check is a Claude model call: T002, and the live run T003). No access rule, sign-in, secret, personal data or data model changes.

- What leaves the machine: the goal text goes to the Claude Code goal check as today. It holds the test command and the branch name, as today. It holds no new data.
- The goal is a stop rule, not a guard. A worker can name a task on the Open line that the brief did not give back, and the goal check may miss it and say met (R1). The orchestrator's review of `result.md` and the diff before the merge is the guard.

## Project Structure

### Documentation (this feature)

```text
specs/027-worker-goal-check/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── goal-prompt.md
├── checklists/
└── tasks.md
```

### Source Code (repository root)

```text
scripts/
└── st-worker.sh          # goalp() line 128-131, followup round header line 528

skills/st-worker/
└── SKILL.md              # step 2 (line 15): one added sentence

tests/
├── test_st_worker.sh     # goal text line 267, length checks P6 to P6c line 578-585, FU1 and FU2 header checks line 2235 and 2241, real-branch goal P94 line 2331
└── test_worker_rules.sh  # first table (rows end at line 116, TABLE terminator at line 117): row W44 at line 47
```

**Structure Decision**: edit four existing files only. `README.md` quotes neither text (checked with grep), so it does not change. Issue #128 runs in another worker and may also edit SKILL.md step 2, so this change adds one sentence there and changes no other text.

Left as history, not changed: the old goal text in `specs/008-herdr-workers/decisions.md:13`, `specs/008-herdr-workers/research.md:160`, `specs/008-herdr-workers/contracts/script.md:168`, `specs/020-worker-workspaces/plan.md:218`, `specs/020-worker-workspaces/contracts/cli.md:73`.

## Risks

Details are in [research.md](research.md).

- R1: the check sees the task list and the hand-back words only through the brief read in the transcript.
- R3: the live run covers less than real briefs.
- R4 (known limit, no code): a task file line that starts with `## Round ` or `# Brief:` ends the newest round early, so the check can miss tasks below that line.

## PR body note

Name this in the PR body: the longest test command plus branch name that fits the goal prompt goes from 3872 to 3437 characters. A worker with a test command in this range now gets the refusal `The /goal prompt is over 4000 characters.`

## Complexity Tracking

None.

## Validate

Date: 2026-12-02. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none. Bash 5.3.20, Claude Code 2.1.332 (as the plan says), herdr 0.9.5, jq 1.8.2 are installed. No new dependency. |
| 2. Test coverage per requirement | CONCERN | F1, F2, F3. Baseline `bash tests/test_st_worker.sh`: exit 0, 1027 ok, 0 FAIL (as plan line 26 says). FR-001 to FR-006 and SC-004 have exact-text checks (`grep -qxF`) that can fail. SC-001 to SC-003 have only the manual live run (T003). |
| 3. Breaking changes | PASS | F6. Only `tests/test_st_worker.sh` quotes the two texts (grep), and T001 updates it. No stored data, no migration. |
| 4. Security and privacy | PASS | none. No secret, access rule or personal data. The goal text holds the same data as today. The orchestrator review (SKILL.md steps 7 and 8) stays the guard. |

F1. spec.md:50, spec.md:29 -> The spec says a task on the Open line that the brief did not give back keeps the goal "not met". plan.md:68 says the check stops it only while the brief read is in the transcript. No test or quickstart step tries it. -> User decision: change the edge case so it says that the orchestrator review is the guard, or add a quickstart step where the worker puts an own task on the Open line.

F2. skills/st-worker/SKILL.md:15, plan.md:96, research.md:51 -> The goal ends only when the brief gives a task back to the orchestrator in clear words. SKILL.md step 2 does not tell the orchestrator how to write this, and the plan keeps SKILL.md unchanged. The live run uses the goal's own words ("given to the orchestrator"). R3 says that a brief that says only "do not run T049" (the #129 case) is not proven. -> User decision: add one sentence to SKILL.md step 2 with the hand-back words, and a task for it, or accept R3 as a known risk.

F3. quickstart.md:33 -> The demo task says the test "exits 1". `grep -qx hello hello.txt` on a missing file exits 2 (I ran it). The worker gets a wrong fact and can stop to look into it. -> st-plan: write "It exits non-zero at this point."

F6. plan.md:34 -> The maximum length of the test command plus the branch name goes from 3872 to 3437 characters. A worker with a test command in this range now gets a refusal. -> st-plan: name this in the PR body. No code change.
