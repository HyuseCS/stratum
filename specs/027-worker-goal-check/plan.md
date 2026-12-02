# Implementation Plan: Worker goal check that can end

**Branch**: `stratum-129` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/027-worker-goal-check/spec.md`

## Summary

A pane worker's `/goal` never ends when its brief gives tasks back to the orchestrator. The goal text says "read brief.md ... and follow it", and the goal check reads that as "do every task in brief.md", in every round.

The fix changes two strings in `scripts/st-worker.sh`:

1. `goalp()` (line 128-131) builds a new goal text. The condition holds only facts the check can see in the transcript, and it names the newest round. The "read brief.md first" part is a start step, outside the condition. `start`, `goal`, `resend` and `followup` all send it, as today.
2. The round header that `followup` writes (line 528) no longer says the rest of the brief still applies. Only the facts, team rules and result format still apply.

The exact texts are in [contracts/goal-prompt.md](contracts/goal-prompt.md). No new function, option or file.

## Technical Context

**Language/Version**: Bash 5 (`scripts/st-worker.sh`)

**Primary Dependencies**: Claude Code `/goal` (installed 2.1.332), herdr `agent prompt`. No change to either call.

**Storage**: files in the worker worktree: `brief.md`, `result.md`, `result-round<n>.md`. No format change.

**Testing**: `bash tests/test_st_worker.sh` (herdr stub, 1027 checks, green at the plan start, about 90 s). The live proof is a manual run in [quickstart.md](quickstart.md).

**Target Platform**: Linux and macOS shells that run herdr and Claude Code.

**Project Type**: CLI script in a Claude Code plugin.

**Performance Goals**: N/A

**Constraints**: the goal text is one line, starts with `/goal ` (`unsent()` at `scripts/st-worker.sh:254` greps for it), and is at most 4000 characters (Claude Code limit). The fixed part of the new text is 563 characters, so a test command plus branch name of up to 3437 characters fits.

**Scale/Scope**: two strings in one script, the matching test checks.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- `.stratum/constitution.md` does not exist in this repo (base repo, no constitution). No app `ORDINANCE.md` applies.
- The spec has no `Program:` line. No program decisions apply.
- User rules that bind the build: minimal code, no new function, option or abstraction, no explanatory comments (only `# ponytail:` markers), test first.

Result: pass. Re-check after Phase 1: pass, the design adds no file and no option.

## Design choices (checklist answers)

The checklist is [checklists/goal-check.md](checklists/goal-check.md). Each point that needs a plan choice:

- CHK001: the condition holds four facts: the test command exits 0, the commit on the branch, `result.md` is written, and the newest-round task list. The check sees the first three from tool calls and their output. It sees the task list and the hand-back words only through the worker's read of `brief.md` in the transcript. See risk R1 in [research.md](research.md).
- CHK002: "given to the orchestrator by brief.md" means the brief's words give the task back. The worker's own choice to skip a task does not count. The check can tell the two apart only while the brief read is in the transcript (R1). The orchestrator's review before the merge (`skills/st-worker/SKILL.md` step 7 and 8) still reads the Open line.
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
- The goal is a stop rule, not a guard. A worker can write a task on the Open line that the brief did not give back. The check stops that only while the brief read is in its transcript (R1). The orchestrator review before the merge stays the real guard: it reads `result.md` and the diff.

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

tests/
└── test_st_worker.sh     # P line 267, P6 line 578-579, FU1 line 2229, fuP line 2225, P94 line 2324
```

**Structure Decision**: edit the two existing files only. `skills/st-worker/SKILL.md` and `README.md` quote neither text (checked with grep), so they do not change.

Left as history, not changed: the old goal text in `specs/008-herdr-workers/decisions.md:13`, `specs/008-herdr-workers/research.md:160`, `specs/008-herdr-workers/contracts/script.md:168`, `specs/020-worker-workspaces/plan.md:218`, `specs/020-worker-workspaces/contracts/cli.md:73`.

## Complexity Tracking

None.
