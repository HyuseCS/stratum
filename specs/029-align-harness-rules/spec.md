# Feature Specification: Align harness rules

**Feature Branch**: `029-align-harness-rules`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "#139 Rules disagree across files: test tasks, model setup, Quick done, PR test scope, Design label. Each item is a place where two files give different rules." Triage (2026-12-07) confirmed all five. Decisions D111 to D117 are in `decisions.md`.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Plans follow one test rule (Priority: P1)

An agent writes a plan from the task template. The Plan check accepts it, because the template, the procedure and the check say the same thing: every task has a test task and a `Test:` command.

**Why this priority**: Today an agent that follows the template writes a plan that the Plan check sends back.

**Independent Test**: Read `procedures/tasks.md`, `templates/tasks.md` and `skills/st-plan/SKILL.md`; none says tests are optional, and every CORRECT example has a `Test:` command.

**Acceptance Scenarios**:

1. **Given** the task template and procedure, **When** they are read, **Then** no line says tests are optional.
2. **Given** the CORRECT examples in `procedures/tasks.md`, **When** they are read, **Then** each ends with a `Test:` command.
3. **Given** the README, the atlas and st-status, **When** they name the Full-lane gates, **Then** all name the same four: agree the spec, answer the plan's open decisions, OK the build, push.

---

### User Story 2 - Setup "no" keeps the documented models (Priority: P1)

A user runs `/stratum:st-init` and answers "no" to the model question. Every agent keeps the model its agent file and the README table name.

**Why this priority**: Today "no" changes 8 agents with no word to the user.

**Independent Test**: Read step 4 of `skills/st-init/SKILL.md`: "no" writes no `.stratum/models.json`.

**Acceptance Scenarios**:

1. **Given** no `.stratum/models.json`, **When** the user answers "no", **Then** no `models.json` is written, and each agent uses its file's default.
2. **Given** the README agent table, **When** it is compared with the agent files, **Then** each model matches.

---

### User Story 3 - Quick lane state matches the work (Priority: P2)

A Quick-lane check or commit fails. The state still says the work is not done.

**Why this priority**: Today `phase` is `done` before the check and the commit run.

**Independent Test**: Read `agents/st-quick.md` and `skills/st-quick/SKILL.md`: only the parent sets `done`, after the check and the commit pass.

**Acceptance Scenarios**:

1. **Given** a Quick edit, **When** `st-verify.sh` or the commit fails, **Then** `phase` is not `done`.
2. **Given** a Quick edit, **When** both pass, **Then** the parent says `Phase: done` and the hook sets it.

---

### User Story 4 - Both PR paths use one test rule (Priority: P2)

A user opens a PR on a small branch or a big branch. The same test rule applies: CI is the check, and the full suite runs in the PR path only when the project has no CI on pull requests.

**Why this priority**: Today the big-branch path runs every test command, the normal path runs none, and the README says a third thing.

**Independent Test**: Read `skills/st-pr/SKILL.md`, `workflows/pr.js` and the README test-scope line: all state the same rule.

**Acceptance Scenarios**:

1. **Given** a project with CI on pull requests, **When** either PR path runs, **Then** it runs no test suite itself and waits for CI.
2. **Given** a project with no CI on pull requests, **When** either PR path runs, **Then** it runs the full suite once.
3. **Given** no CI workflow file, **When** GitHub still reports checks for the PR, **Then** st-pr waits for them.

---

### User Story 5 - Standalone Design has its own label (Priority: P3)

A user runs `/stratum:st-design` with saved Full/Plan state. Replies start with `[Design lane]`, and st-status names the Design gate.

**Why this priority**: Today the reply label still says `[Full lane | Plan]`.

**Independent Test**: Run `hooks/st-phase.py` on saved Full/Plan state with the prompt `/stratum:st-design a page`; it prints `[Design lane]`.

**Acceptance Scenarios**:

1. **Given** saved Full/Plan state, **When** the prompt is `/stratum:st-design a page`, **Then** the hook prints `Start your reply with [Design lane].`
2. **Given** a screen task inside Build, **When** st-design runs, **Then** the Build label stays.
3. **Given** a root `DESIGN.md` with no `.impeccable/design.json`, **When** the Design preflight runs, **Then** it stops, says why, and says the file stays untouched.

### Edge Cases

- A project already has `.stratum/models.json`: st-init changes nothing (as today).
- Design state ends: the next prompt for another lane sets that lane's label.
- #141 shrinks the tests that pin skill text. This feature's edits to skill text must keep those tests green.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `procedures/tasks.md` and `templates/tasks.md` MUST NOT say tests are optional. Every CORRECT task example MUST end with a `Test:` command.
- **FR-002**: README, `docs/harness/atlas/data.mjs` and `skills/st-status/SKILL.md` MUST name the same four Full-lane gates.
- **FR-003**: In `skills/st-init/SKILL.md`, "no" to the model question MUST write no `.stratum/models.json`.
- **FR-004**: The README agent table MUST match each agent file's `model:`.
- **FR-005**: `agents/st-quick.md` MUST NOT set `phase` to `done`. `skills/st-quick/SKILL.md` MUST say `Phase: done` only after `st-verify.sh` and the commit pass.
- **FR-006**: Both PR paths MUST follow one rule: no own test run when the project has CI on pull requests; the full suite once when it has none. The README test-scope line MUST state the same rule.
- **FR-007**: With no CI workflow file, st-pr MUST wait for any check GitHub reports before it marks the PR ready.
- **FR-008**: `hooks/st-phase.py` MUST give a standalone `/stratum:st-design` the label `[Design lane]` and keep the parent label for a screen task inside Build.
- **FR-009**: `skills/st-status/SKILL.md` MUST name the Design gate: "you OK the reference screen" for the new look mode, "you OK the screen" for the custom mode, "you OK the commit" for the autonomous mode.
- **FR-010**: The Design preflight MUST still stop on a root `DESIGN.md` with no `.impeccable/design.json`, and its message MUST say why and that the file stays untouched.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 0 files in the harness say tests are optional.
- **SC-002**: The gate count is the same in all 3 places that name it.
- **SC-003**: A fresh st-init with "no" leaves 0 agents on a model other than their file's default.
- **SC-004**: A failed Quick check leaves `phase` not `done` in 100% of runs.
- **SC-005**: The hook test for standalone Design prints `[Design lane]`.
- **SC-006**: Every test that passes at the base commit passes at the end.

## Assumptions

- This feature builds after #141 merges, in its own worker.
- Projects with `models.json` from an earlier st-init keep it.
- One patch version bump on main after the merge.
