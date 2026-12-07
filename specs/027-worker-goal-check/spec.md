# Feature Specification: Worker goal check that can end

**Feature Branch**: `stratum-129`

**Created**: 2026-12-02

**Status**: Built

**Input**: User description: "#129: a pane worker's /goal never ends when its brief hands tasks back to the orchestrator. Grill: the goal holds only facts the goal check can test, for start and followup; proof is a goal text test plus one live worker run."

## Evidence

The worker `parafibr-prod-2841` (2026-12-01) ran 5 rounds. Its goal check said "not met" 154 times and "met" 6 times. Every "not met" gave the same reason: "brief.md point 2 requires T001 to T050, and T049 and T050 were never run". The brief itself told the worker not to run those operator checks, the worker put them under Open in `result.md`, and the user chose to give them to the orchestrator. The test, the commit and `result.md` were fine each time. In rounds 3 to 5 the reason said "Round 1 point 2, carried into later rounds". The goal check reads only the goal text and the transcript. It does not open files.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A worker's goal ends when its own tasks are done (Priority: P1)

The orchestrator starts a pane worker with a brief. Some tasks in the brief are for the orchestrator (for example a human browser check). The worker does its own tasks, the test command exits 0, it commits, and it names the handed-back tasks on the Open line of `result.md`. The goal ends by itself. Nobody types `/goal clear`.

**Why this priority**: This is the bug. Today the worker loops until Claude Code's cap of 9 blocked turn ends, and the user must clear the goal by hand.

**Independent Test**: Start one live worker whose brief gives one task back to the orchestrator. Watch the goal end with no `/goal clear`.

**Acceptance Scenarios**:

1. **Given** a brief that gives task X to the orchestrator, **When** the worker finishes every other task, the test exits 0, the work is committed and `result.md` names X on the Open line, **Then** the goal check says met and the worker stops.
2. **Given** the same worker, **When** the test command exits non-zero, **Then** the goal check says not met.
3. **Given** the same worker, **When** a task that is the worker's own is not done and not named on the Open line as given to the orchestrator, **Then** the goal check says not met.

---

### User Story 2 - A followup round ends on its own tasks (Priority: P1)

The orchestrator sends a followup round. The round's task goes on top of `brief.md`, and the earlier rounds stay below it. The goal ends when the new round's task is done, even when an earlier round had tasks given to the orchestrator.

**Why this priority**: In the evidence, rounds 3, 4 and 5 looped on round 1's handed-back tasks.

**Independent Test**: After the User Story 1 run, send one followup round with a small task. Watch the goal end with no `/goal clear`.

**Acceptance Scenarios**:

1. **Given** a round 2 on top of a round 1 that gave task X back, **When** the round 2 task is done, the test exits 0, the work is committed and `result.md` is written, **Then** the goal check says met.

---

### Edge Cases

- A brief with no task given back: the goal ends as it does today, when the test exits 0, the work is committed and `result.md` is written.
- The worker names a task on the Open line that the brief did not give back: the goal check may miss it and say met, because it does not read files. The orchestrator's review of `result.md` before the merge is the guard. Only the brief can hand a task back.
- The goal prompt grows past the 4000-character limit: `start`, `goal` and `followup` refuse it, as today.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The `/goal` condition MUST hold only facts the goal check can see in the transcript: the test command exits 0, the change is committed on the worker's branch, `result.md` is written, and each task of the newest round of `brief.md` is done or is named on the Open line of `result.md` as given to the orchestrator by `brief.md`.
- **FR-002**: The goal prompt MUST still tell the worker to read `brief.md` first and follow it, as a start instruction, not as a part of the condition.
- **FR-003**: The newest round MUST be the round at the top of `brief.md`. Tasks of earlier rounds MUST NOT keep the goal open.
- **FR-004**: The round header that `followup` writes MUST NOT say that earlier round tasks still apply. The facts, rules and result format of the brief still apply.
- **FR-005**: `start`, `goal` and `followup` MUST send the same goal text for the same branch and test command. `resend` sends the prompt that is already typed in the worker's input box.
- **FR-006**: The goal prompt MUST stay at or under 4000 characters, and the existing refusal over that limit MUST stay.
- **FR-007**: The st-worker skill MUST tell the orchestrator to write each task the worker must not do (for example an operator check) in the task text with the words the goal uses: `<task id> is given to the orchestrator: do not run it, and name it on the Open line of result.md.`

### Key Entities

- **Goal prompt**: the one `/goal` line the orchestrator sends to a pane worker. It holds the condition and the start instruction.
- **Round**: one block of `brief.md`. Round 1 is the start brief. Each followup adds a round on top.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In the live run, a worker whose brief gives one task back ends its goal with 0 hand `/goal clear` and 0 goal-loop stop warnings.
- **SC-002**: In the live run, one followup round on that worker ends its goal with 0 hand `/goal clear`.
- **SC-003**: The goal check still says not met at least once while the worker's own task is not done (it does not end early).
- **SC-004**: The test suite checks the exact goal text for `start`, `goal` and `followup`, the round header text, and the hand-back sentence of the st-worker skill.

## Assumptions

- The goal check is a model that reads the goal text and the transcript, and does not read files (seen in the evidence: "The transcript does not show that brief.md was read").
- The orchestrator writes which tasks the brief gives back. The worker does not decide it.
- Picked by the user: a goal with checkable facts only, for `start` and `followup` (rejected: a round-only goal written by `followup`, a `--leave-open` task id list on `start`, and a sentence fix with no round rule).
- Picked by the user: proof is a goal text test plus one live worker run with a followup round (rejected: test only).
- No change to how `result.md` is written: its `Open:` line already exists.
