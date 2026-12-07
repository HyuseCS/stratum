# Feature Specification: Loosen sentence tests

**Feature Branch**: `028-loosen-sentence-tests`

**Created**: 2026-12-07

**Status**: Built

**Input**: User description: "#141 Tests pin whole sentences in skill files. A safe change in wording fails them, though the behavior does not change. Remove checks that freeze explanation text. Keep checks for tool names, exact tokens a hook reads, step order that matters, and outcomes you can see." Grill decisions D102 to D110 are in `decisions.md`. Counts are from `research/test-pin-census.md`.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Rewording a skill does not fail tests (Priority: P1)

A maintainer rewords a sentence in a skill, agent, procedure or template file. The meaning and every token stay the same. No test fails.

**Why this priority**: This is the issue. Today 751 pins hold more than 5 words of text, so most wording edits fail a test. #139 changes skill text next and would hit them.

**Independent Test**: Change "After the commit lands" to "After the commit succeeds" in `skills/st-close/SKILL.md`, run `tests/test_state.sh` and `tests/test_inspect.sh`, and see both pass.

**Acceptance Scenarios**:

1. **Given** the issue repro edit, **When** the two tests run, **Then** S1 and H2 (or what replaces them) pass.
2. **Given** a test file with long prose pins, **When** the feature is done, **Then** each pin is a token, the shortest key words that are unique in the target file, or gone.

---

### User Story 2 - Deleting a rule still fails a test (Priority: P2)

A maintainer deletes a rule line from a skill by mistake. A test fails.

**Why this priority**: Shrunk checks must still guard. A short phrase that also matches another line would stay green after the rule is gone.

**Independent Test**: In a git worktree, delete one guarded rule line per changed test file and run that test. It fails.

**Acceptance Scenarios**:

1. **Given** a shrunk pin, **When** its key words are searched in the target file, **Then** they match exactly one line.
2. **Given** a git worktree, **When** one guarded rule line is deleted for a changed test file, **Then** that test fails.

---

### User Story 3 - New tests follow the rule (Priority: P3)

The st-test agent writes a test for a skill or doc file. It checks tokens, tool names, step order and outcomes, and a prose rule by its shortest unique key words, never a whole sentence.

**Why this priority**: The agent copies the style of an existing test (`agents/st-test.md:30`). Without a written rule, new tests bring the problem back.

**Independent Test**: Read `agents/st-test.md` and find the rule.

**Acceptance Scenarios**:

1. **Given** `agents/st-test.md`, **When** it is read, **Then** it holds the rule of D106.

---

### Edge Cases

- Key words match two lines in the target file: pick other or more words until they match one line.
- A positive pin and a negative pin overlap on one file (`skills/st-worker/SKILL.md`: `tests/test_on_demand.sh:240` and `:256` against G28 and G20 in `tests/test_worker_rules.sh`). Both must still pass after the change.
- Grouped rows (`phrases()` and `rows()` helpers) print one line per group name. A group keeps its name while its rows change.
- Some tests need a git repo (`tests/test_inspect.sh:87`, `tests/test_no_frontend_design.sh:7`). The mutation run uses a git worktree, not a plain copy.
- A prose pin is pinned in two test files: one stays, the copy goes: 13 positive prose groups (D111). Negative and token duplicates stay.
- A token pinned in two test files (17 agent names in `tests/test_model_files.sh:43` and `tests/test_model_hook.py:268`) stays in both.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Each long prose pin (more than 5 words) MUST become one of: a token, the shortest key words that are unique in its target file, or nothing when it only explains why.
- **FR-002**: Token pins MUST stay: tool names, script names, commands, paths, and tokens a hook reads, like `Phase: done`, `Lane:` and `Build done.`.
- **FR-003**: Step-order checks and outcome checks (counts, parses, hook runs, 40 pins) MUST stay.
- **FR-004**: Negative checks (121 pins, text that must be absent) MUST stay as they are.
- **FR-005**: A short prose pin (5 words or fewer, 161 pins) MUST stay unless it matches more than one line in its target file. Then it changes as in FR-001.
- **FR-006**: When two test files pin the same positive prose text against the same file, one pin MUST stay and the copy MUST go. Duplicate token pins and duplicate negative pins stay (D111).
- **FR-007**: Every kept prose pin MUST match exactly one line in its target file. A check over every row proves it.
- **FR-008**: `agents/st-test.md` MUST hold one rule: a test of a skill or doc file checks tokens, tool names, step order and outcomes; a prose rule gets the shortest key words that are unique in that file, never a whole sentence.
- **FR-009**: `procedures/tasks.md:93` MUST stay as it is.
- **FR-010**: Every test file that passes before the change MUST pass after it.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The issue repro ("lands" to "succeeds" in `skills/st-close/SKILL.md`) fails 0 tests.
- **SC-002**: A new census counts 0 long prose pins in `tests/`. Each exception is named in the plan with its reason.
- **SC-003**: 100% of kept prose pins match exactly one line in their target file.
- **SC-004**: In a git worktree, deleting one guarded rule line turns each changed test file red.
- **SC-005**: Every test file that passed at the base commit (072ade8) passes at the end.

## Assumptions

- Scope is the 28 test files and 1296 pins of the census. Hook-output checks that read no skill, agent, procedure or template file are out of scope.
- The census line between token and short is a judgment at the edges. The plan may move a pin between them with a reason.
- No user-facing behavior changes. Only tests and one agent rule change.
- One patch version bump on main after the PR merges (D110).
