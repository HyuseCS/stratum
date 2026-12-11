# Feature Specification: Audit decisions of issue 143

**Feature Branch**: `stratum-143`

**Created**: 2026-12-11

**Status**: Draft

**Input**: User description: "Task 143 audit decisions. Four user decisions from `specs/030-three-issue-run/decisions.md`: D161 remove the files with no reader, D162 remove the 21 stack files with no caller, D164 save review risk per checkout, D166 add the missing existing-PR steps to `/stratum:st-pr`."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Review risk stays in its own checkout (Priority: P1)

A user runs two Stratum sessions: one in the main checkout and one in a worker worktree. Each says its own risk level. The phase hook saves each level in the `.stratum/state.json` of the checkout that said it, and the advisor script in each checkout reads its own level. One session's risk never changes the advisors of the other.

**Why this priority**: Today a worktree's risk line overwrites the main checkout's risk, so a high-risk feature in main can lose its second advisor when a worker says `risk low`. It changes behavior; the other stories remove text and files.

**Independent Test**: `python3 tests/test_phase_hook.py` and `bash tests/test_advisor_matrix.sh`.

**Acceptance Scenarios**:

1. **Given** a worktree with its own `.stratum/state.json`, **When** the hook reads `Lane: full, risk high` in the worktree, **Then** the worktree file gets `risk: high` and the main checkout's file does not change.
2. **Given** a worktree with no readable `.stratum/state.json`, **When** the hook reads a risk line there, **Then** no file is written, the main checkout's file included.
3. **Given** a worktree whose file says `risk low` and a main checkout whose file says `risk high`, **When** `st-advisor.sh run plan` runs in the worktree in mode `auto`, **Then** it uses risk low.
4. **Given** a checkout whose file has no `risk`, **When** the advisor runs in mode `auto`, **Then** it prints `risk not set: normal`, also when the main checkout's file has a risk.

---

### User Story 2 - st-pr handles a merged PR and other bases (Priority: P2)

A user runs `/stratum:st-pr` on a branch that had a PR before. When the old PR is merged and the branch has new commits, st-pr opens a new PR and asks nothing about the merged one. When the old PR is merged and the branch has no commit after it, st-pr stops and tells the user so. When the branch has PRs to other bases, st-pr names each in one line and works only with the PRs of the asked base.

**Why this priority**: Without the step, st-pr has no rule for a merged PR and can ask the user to reopen or update a PR of another base.

**Independent Test**: `bash tests/test_pr_skill.sh`.

**Acceptance Scenarios**:

1. **Given** a merged PR on the asked base and new commits after that PR's head commit, **When** st-pr runs step 4, **Then** it takes the new-PR path with no question.
2. **Given** an open PR on base `dev` and a run for base `main`, **When** st-pr runs step 4, **Then** it names the `dev` PR in one line and leaves it alone.
3. **Given** a merged PR on the asked base and HEAD at that PR's head commit, **When** st-pr runs step 4, **Then** it stops and tells the user the branch has nothing new after the merge, and asks nothing.

---

### User Story 3 - Only Flutter stack data ships (Priority: P3)

The st-ui-ux skill is kept only for Flutter screen tasks. Its stack search keeps the Flutter stack and loses the 21 others. A search with `--stack flutter` returns results. A search with a removed stack gives a clear error and no traceback.

**Why this priority**: Removes 21 files and dead code with no caller; no behavior a Stratum agent uses changes.

**Independent Test**: `bash tests/test_screen_rules.sh`.

**Acceptance Scenarios**:

1. **Given** the skill, **When** `search.py "<query>" --stack flutter --json` runs with a query that matches Flutter rows, **Then** it exits 0 with a count above 0.
2. **Given** the skill, **When** `search.py "<query>" --stack react` runs, **Then** it exits non-zero with `invalid choice` and no `Traceback`.

---

### User Story 4 - Files with no reader are gone (Priority: P4)

The repo no longer ships `docs/lessons.md`, the 10 files of `specs/003-session-mods/spikes/`, or section 7 of `DESIGN.md`.

**Why this priority**: Clean-up with no behavior change.

**Independent Test**: `git ls-files specs/003-session-mods/spikes docs/lessons.md` prints nothing, and `grep -c "Project Pool move" DESIGN.md` prints 0.

**Acceptance Scenarios**:

1. **Given** the change, **When** the full test suite runs, **Then** it exits 0, `tests/test_inspect.sh:172` included.

### Edge Cases

- Worktree state file is missing or not JSON: the hook writes no risk anywhere (FR-002).
- A risk line said in the main checkout: written to the main checkout's file, as before.
- st-pr with an open PR and a merged PR on the same base: the open PR question runs.
- st-pr with only PRs on other bases: each is named, and the run takes the new-PR path.
- st-pr with a merged PR on the asked base and HEAD at that PR's head commit: st-pr stops and tells the user, with no question.
- st-pr with an open PR of the asked base and the user's answer to close it and open a new one: st-pr closes that PR, then opens a new one.
- A Python caller of `core.search_stack` with a removed stack: it gets the `Unknown stack` error dict, not an exception.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `hooks/st-phase.py` MUST write `risk` only to the `.stratum/state.json` of the checkout it runs in, with the same save as phase and feature.
- **FR-002**: When that file cannot be read, the hook MUST write no `risk` to any file.
- **FR-003**: `scripts/st-advisor.sh` MUST read `risk` from the `.stratum/state.json` of the checkout it runs in, with no fallback to the main checkout. With no risk it MUST print `risk not set: normal`. The advisor mode file and the review record files keep their places.
- **FR-004**: The tests at `tests/test_phase_hook.py:486-507`, `:531-536`, `:604-609` and case (m) of `tests/test_advisor_matrix.sh` MUST pin the new rule; case (m) gives low when the worktree says low and the main checkout says high.
- **FR-005**: `DESIGN.md:210` and `DESIGN.md:285-286` MUST say risk is saved in and read from each checkout's own file. The row at `:210` keeps its table form.
- **FR-006**: `skills/st-pr/SKILL.md` step 4 of "1. Scope" MUST use only PRs of this repository whose `baseRefName` is the asked base for the open and closed questions, name each other PR in one line, and, after a merged PR, take the new-PR path with no question, or stop and tell the user when HEAD is that PR's head commit. `tests/test_pr_skill.sh` MUST pin the new text; the pins in `tests/test_test_scope.sh` and `tests/test_on_demand.sh` stay true.
- **FR-007**: The 21 stack files other than `flutter.csv` MUST be deleted, and `core.py`, `search.py` and `SKILL.md` of `skills/st-ui-ux` MUST name only the Flutter stack. A search with a removed stack MUST fail with a clear error and no traceback.
- **FR-008**: `tests/test_screen_rules.sh` MUST check that a Flutter stack search returns results and that a removed stack is refused. Its existing pins stay true.
- **FR-009**: `docs/lessons.md`, the 10 tracked files of `specs/003-session-mods/spikes/` and section 7 of `DESIGN.md` MUST be deleted. `DESIGN.md:7` stays.
- **FR-010**: The full test command MUST exit 0.
- **FR-011** (round 3, D159): `README.md` MUST put install, the first task and the next step at the top, ahead of the requirements and the by-hand update. The Skills and Agents tables MUST move to `docs/commands.md` behind one README link. Each skill folder and agent file MUST be named there, and `tests/test_inspect.sh` MUST check it.
- **FR-012** (round 3, D167): the README requirements MUST say that Stratum is tested on Linux only.
- **FR-013** (round 3, D164): the st-advisor.sh label in `docs/harness/model/scripts.c4` MUST name its own checkout, and `docs/harness/README.md` MUST be the export of the model.
- **FR-014** (round 3, W9): st-pr step 6.1 MUST run the push as a Bash command of its own, with the fetch and the compare in the next command.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The full test command of the brief exits 0.
- **SC-002**: In a test repo, a risk line in a worktree changes 0 bytes of the main checkout's state file.
- **SC-003**: 21 stack files and 10 spike files and `docs/lessons.md` are gone from `git ls-files`; `flutter.csv` stays.
- **SC-004**: `grep -c` of the new st-pr pins is 1 each in `skills/st-pr/SKILL.md`.

## Assumptions

- The decisions in `decisions.md` (G1 to G11b) hold; the brief fixes the design and the grill ran with no user.
- No file outside the Owns list of the brief changes. The `docs/harness/model/scripts.c4:121` label went stale in round 1 and is fixed in round 3 (FR-013).
- The plugin version does not change.

## Known limits

- After a squash merge and one new commit, the step 2 facts of st-pr use `origin/<base>..HEAD` and can describe work of the merged PR as new (G12).
- For "close and new", st-pr pushes the new commits to the old PR before it closes it, so that PR can run its checks one more time (G13).
