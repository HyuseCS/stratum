# Feature Specification: Three-issue run

**Feature Branch**: `030-three-issue-run`

**Created**: 2026-12-10

**Status**: Draft

**Input**: User description: "Orchestrate issues #140, #153 and #143 together with three pane workers, each on the Full lane, managed by this session. Output: 4 goals, 1 for the orchestrator and 1 for each worker." Triage (2026-12-10) is in `report.md` in the project root. Decisions D135 to D156 are in `decisions.md`.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Two workers build #140 and #153 with no stop (Priority: P1)

The user turns on autonomous build mode and types one goal for the orchestrator. The orchestrator starts one worker for #140 and one for #153. Each worker runs the Full lane in its own worktree, from its own task text. No branch is pushed while the user is away: the PR step is a later round, after the user is back. The user presses no key for a worker doc commit or a worker gate.

**Why this priority**: These two issues are ready to build. On 2026-12-08 and 2026-12-09 workers sat blocked for hours because their gates waited for the user.

**Independent Test**: Start the two workers from their task texts. Each one reaches a committed branch with green tests, and the user gave no key for a doc commit or a lane gate.

**Acceptance Scenarios**:

1. **Given** the task text of a worker, **When** it is read, **Then** it names the issue parts to build, the Full lane, the spec folder number, the `Owns:` files, the test command, the gate answers and the rule that the first round ends with no push.
2. **Given** main before the first worker starts, **When** it is read, **Then** it has the 030 docs and the files the doc-commit fix needs. GitHub's main gets them before the first PR opens.
3. **Given** a worker that commits a spec, plan, tasks or checklist file of its own spec folder, **When** the commit asks for approval, **Then** the orchestrator can approve it with no key from the user.
4. **Given** the #140 worker runs alone, **When** its first doc commit passes with no key from the user, **Then** the #153 worker starts. If the commit needs a key, the #153 worker does not start and the user is told.
5. **Given** the #140 task text, **When** it is read, **Then** its scope is C1 (a test checks the atlas counts) and Q-N1 (the `.ps1` text), and it says C2 and C4c are not built.
6. **Given** the #153 task text, **When** it is read, **Then** its scope is P1 (the `adopt` command) and P3 (the autonomous-on text), and P2 is in it only if the orchestrator's live test passed.

---

### User Story 2 - Nothing collides and nothing is lost (Priority: P1)

Three workers change the same repo at the same time. Each one owns its own files. The orchestrator is the one channel between them. One task list shows the real state of the full run at all times.

**Why this priority**: A clean merge is the reason the work is split. A lost task or a merge conflict costs more time than the parallel run saves.

**Independent Test**: Compare the three `Owns:` lists: no path is in two of them. Read the task list after each worker event: it matches what the worker did.

**Acceptance Scenarios**:

1. **Given** the `Owns:` lists of the workers that run at the same time, **When** they are compared, **Then** no path is in two lists.
2. **Given** a worker that needs a file outside its `Owns:` list, **When** it finds this, **Then** it stops, changes nothing in that file and names the file to the orchestrator.
3. **Given** the three worker spec folders, **When** they are listed, **Then** they are 031, 032 and 033, as the orchestrator gave them, and no number is used twice.
4. **Given** a worker branch, **When** its diff is read, **Then** it has no version change.
5. **Given** a worker event (start, gate passed, PR open, review round, ready to test, merged), **When** the orchestrator's turn that sees it ends, **Then** `specs/030-three-issue-run/tasks.md` shows the new state.
6. **Given** a merged PR, **When** another worker branch is still open, **Then** that branch takes main and its tests run again before it is called ready.

---

### User Story 3 - The user decides the 8 items of #143, then a worker builds them (Priority: P2)

While the first two workers build, the orchestrator asks the user the 8 items of #143 in this session, one at a time, each with a recommended answer. When the 8 items have a decision, the orchestrator starts the #143 worker with those decisions as its tasks.

**Why this priority**: #143 is 8 decisions and no task. A worker that picks the recommended answer would decide them in place of the user. Item 2 changes the files of #153 and item 6 changes the atlas of #140.

**Independent Test**: Read `decisions.md`: each of the 8 items has one decision line with the user's words. Read the #143 task text: each task comes from one of those lines.

**Acceptance Scenarios**:

1. **Given** the 8 items of #143, **When** the grill ends, **Then** each item has one recorded decision: change, no change, or wait for data.
2. **Given** an item decided as "no change" or "wait for data", **When** the #143 task text is written, **Then** the item is not a task, and the task list names it with its reason.
3. **Given** a #143 part that changes a file of the #153 or #140 worker, **When** that worker's PR is not merged, **Then** the part is not in the `Owns:` list of the #143 worker and the task list shows it as waiting.
4. **Given** the #143 worker, **When** it starts, **Then** its gate answers cover only choices inside the user's 8 decisions.

---

### User Story 4 - Each branch is reviewed and ready for the user's test (Priority: P2)

The orchestrator reviews each worker branch with `/stratum:st-advisor` on the local commit range, checks each finding against the source, and sends the real ones back to the worker. This needs no push. When the user is back, the user gives one push key for each PR and the worker opens its PR. The run ends with PRs that the user can test and merge.

**Why this priority**: The user tests and merges. Each PR must show only its own work and have no open serious finding when the user gets it.

**Independent Test**: For each branch: tests are green, the review had one fix round and at most one confirming round, and no HIGH or CRITICAL finding is open.

**Acceptance Scenarios**:

1. **Given** a worker branch with a green test and a commit, **When** the user is away, **Then** the branch is not pushed and its review runs on the local commit range (D151).
2. **Given** a review finding, **When** the orchestrator gets it, **Then** it is checked against the source before a worker gets it, and a false one is dropped with its reason.
3. **Given** a HIGH or CRITICAL finding that is real, **When** the review rounds end, **Then** it is fixed, not accepted.
4. **Given** a PR that is ready, **When** the orchestrator reports it, **Then** the report says "ready to test" with the PR and the workspace, and the orchestrator merges nothing.
5. **Given** PRs that are ready, **When** the user merges, **Then** they merge one at a time.
6. **Given** the user is back, **When** the PR round of a worker starts, **Then** the push takes one key from the user and the worker opens its own PR.

---

### Edge Cases

- The live classifier test for #153 P2 fails or cannot run: P2 is not built, and the task list names it as open with the reason.
- `st-worker.sh start` fails for a worker: the orchestrator shows the line, runs `list`, starts no second copy and tells the user.
- A worker stops or its pane is gone: its pane stays, nothing merges, and the user is told.
- The same area gets a serious finding again in the confirming round: the fix is to make the change simpler, not a third round.
- The session ends before the run ends: the task list is current, the handoff names each worker, and a new session finds the workers with `st-worker.sh list`.
- A merge makes another branch conflict: that worker fixes the conflict only in files of its own `Owns:` list; a conflict in another file goes to the orchestrator.
- The plan of a worker names a file that was not in its task text: the orchestrator adds it in a follow-up round if no other worker owns it; if another worker owns it, the orchestrator decides who changes it.
- The user is away during the #143 grill: the two running workers go on, and the #143 worker does not start.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The orchestrator MUST write one task text for each worker. It names the issue parts in scope and out of scope, the lane (Full), the spec folder, the `Owns:` paths, the test command, the gate answers (D153) and the step to open the PR.
- **FR-002**: No path MUST be in the `Owns:` lists of two workers that run at the same time.
- **FR-003**: The plan MUST name a way that lets a worker commit the docs of its own spec folder with no key from the user, and each worker MUST get its spec folder name (031, 032, 033) from the orchestrator (D144). Before the first worker starts, main MUST have the 030 docs and the files that way needs, and the full test suite MUST be green with them. Main is pushed one time, with the user's key, before the first PR opens (D149, D151).
- **FR-018**: The #140 worker MUST start alone. The #153 worker starts only after the first doc commit of the #140 worker passed with no key from the user.
- **FR-004**: The #140 worker MUST build only C1 and Q-N1 (D147). C2 (D142) and C4c (D139) are not built, and the PR does not say it closes #140 while C2 is open.
- **FR-005**: The #153 worker MUST build P1 as a command named `adopt` (D140) and P3. P2 is not built in this run (D154). It also builds the no-key push of D151 with the design of D156: a worker in autonomous build mode can push its own branch with no key only when its session has a live autonomous entry, the branch is its own HEAD branch and not the default branch, and a worker cannot write its `.stratum/git-guard.json`. A force push, a delete and a push of another branch keep the rules of today. It adds no new harness file.
- **FR-006**: The orchestrator MUST ask the user each of the 8 items of #143 in this session, one at a time, each with a recommended answer, and record each decision before the next question (D145).
- **FR-007**: The #143 worker MUST start only after the 8 items have a decision. Its tasks come only from those decisions. A part that changes a file of another worker waits until that worker's PR is merged.
- **FR-008**: A worker that needs a file outside its `Owns:` list MUST stop and name the file. The orchestrator decides who changes it.
- **FR-009**: No worker MUST change the version. The orchestrator bumps it on main after the merges.
- **FR-010**: The orchestrator MUST keep `specs/030-three-issue-run/tasks.md` as the one task list of the run (D148) and update it in the same turn as each worker event (D137).
- **FR-011**: No branch MUST be pushed while the user is away. The first round of a worker ends at a green test, a commit and its result file. The PR step is a later round that the orchestrator starts when the user is back: the worker pushes its branch with one key from the user and opens its own PR to main (D151).
- **FR-012**: The orchestrator MUST review each worker branch with `/stratum:st-advisor` on the local commit range: one fix round, then at most one confirming round. It checks each finding against the source first. A real HIGH or CRITICAL finding is fixed.
- **FR-013**: The orchestrator MUST NOT merge a PR. It reports a branch as "ready to push" when its tests are green, its review rounds are done, and it has no open HIGH or CRITICAL finding. It reports a PR as "ready to test" when its CI is also green. The user merges, one PR at a time, in this order: #140, #153, #143.
- **FR-014**: After each merge, each open worker branch MUST take main and run its tests again before it is called ready.
- **FR-015**: Workers MUST start in autonomous build mode only after the user ran `/stratum:st-autonomous on`. The orchestrator never turns the mode on.
- **FR-016**: The orchestrator MUST give the user the text of its own `/goal` to type. The goal ends when the #140 and #153 workers are finished with green tests and a commit, each of the two branches had its review rounds with no open HIGH or CRITICAL finding, and the task list is current. It also ends when each step that is left needs the user. The #143 grill, each push and each merge are not in the goal.
- **FR-017**: The orchestrator MUST talk to the user in short, simple words (D138).

### Key Entities

- **Worker task text**: the brief of one worker. `st-worker.sh start` builds the worker's `/goal` prompt from it. It holds scope, lane, spec folder, `Owns:` paths, test command, gate answers and the no-push rule.
- **Owns list**: the exact files one worker may change and commit. No file is in two lists at the same time.
- **Task list**: `specs/030-three-issue-run/tasks.md`. One line for each piece of work of the run, with its owner and its state.
- **Orchestrator goal**: the `/goal` text the user types in this session. It names the end state of the run.
- **Decision record**: `specs/030-three-issue-run/decisions.md`. It holds the decisions of this run and the 8 decisions of #143.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 0 files are in the `Owns:` lists of two workers that run at the same time.
- **SC-002**: While the user is away, the user gives 0 keys: none for worker doc commits, worker lane gates or reviews. When the user is back, each PR takes 1 push key.
- **SC-003**: Each of #140 and #153 has 1 branch with green tests that changes only that worker's files, and later 1 PR from it.
- **SC-004**: 8 of 8 items of #143 have a recorded decision in the user's words.
- **SC-005**: At each check, 100% of the task list lines match the real state of the work.
- **SC-006**: Each branch that is called ready has 0 open HIGH or CRITICAL findings and had at most 2 review rounds.
- **SC-007**: 0 merge conflicts when the PRs merge in the order the orchestrator gives.

## Assumptions

- All three workers run on this machine.
- The user turns on autonomous build mode and types the orchestrator goal before the first worker starts.
- The #140 worker runs the Full lane, as the user said, also now that its scope is two small parts.
- C2 of #140 is not built in this run. The layout lives in the system-atlas template outside this repo. The user decides later what to do with it.
- The orchestrator made D139 to D144 and D146 to D148 itself. The user can change each one at the spec gate.
- Items 2 and 4 of #143 need usage facts that only the user has. The grill asks for them.
- The scope of the #143 worker is not known before the grill. An item can end as "no change".
- The files of the uncommitted work of another session (`README.md`, `docs/harness-audit.md`, `docs/workflow-architecture.svg`) are not staged by this run.
- The version bump after the merges is not part of the orchestrator goal: it comes after the user's merges.
