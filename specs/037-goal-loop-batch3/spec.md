# Feature Specification: Goal loop batch 3 (issue #160 S-P8 one-run commit grant, S-P9 auto gates)

**Feature Branch**: `stratum-160-b3`

**Created**: 2026-12-16

**Status**: Draft

**Input**: User description: "#160 batch 3: S-P8 and S-P9 only." Decisions: `decisions.md` D10 to D80. Source of the acceptance tests: `docs/audit/synthesis.md` S-P8 and S-P9 rows (untracked; copied below).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A user on `commit: ask` grants commits for one build (Priority: P1)

A user whose commit mode is `ask` types "yes, commit auto" at the build gate, or "commit auto" on the task line or as the answer to the grill's last question. Until the build ends, owned commits on a feature branch go with no prompt. Commits on `main`, `master` or the default branch still ask, and every other guard still holds.

**Why this priority**: Commit prompts are the largest group of stops (issue D1), and D1 O2 allows `auto` only under an explicit grant.

**Independent Test**: `tests/test_git_guard.py` feeds guard payloads with and without a grant record; `tests` for the prompt hook feed typed and non-typed prompts.

**Acceptance Scenarios**:

1. **Given** a grant for this session and feature, **When** an owned `git commit` runs on a feature branch, **Then** the guard allows it with no prompt.
2. **Given** the same grant, **When** a commit runs on `main`, `master` or the branch `origin/HEAD` points to (with no `origin/HEAD`, only `main` and `master`), **Then** the guard asks.
3. **Given** the same grant, **When** the commit uses `--amend`, targets another folder or branch, sets `-c trailer.*`, has an attribution line, or matches a commit-form deny, **Then** the guard asks or denies exactly as it does without the grant.
4. **Given** no grant (or a grant from another session, another feature, or a build that has ended), **When** a commit runs, **Then** the guard asks.
5. **Given** the user types "yes" (not "yes, commit auto") at the gate, **When** a commit runs, **Then** it asks.
6. **Given** commit mode `auto` (plugin option or `.stratum/git-guard.json`), **When** the build gate or the grill's last question is shown, **Then** it does not offer "commit auto", and commits behave as today (D11, D26).
7. **Given** nothing is staged, **When** the guard asks for a commit, **Then** its text says "Nothing is staged yet. Files that this command adds are not listed." (D10).

---

### User Story 2 - A user grants "auto gates" for one run (Priority: P1)

A user types "auto gates" on the task line, or as the answer to the grill's last question. The Fast plan gate, the Plan choices and the Inspect "OK to build?" then pass on the orchestrator's recommended option after advisor review, unless a stop applies. Each choice is written to the feature's `decisions.md` with the tag "auto gates" and listed in the end-of-run reply. The Define grill and the spec gate still stop.

**Why this priority**: Lane gates are prompt-only stops that block runs while the user is away (issue D2 O2, formalizes D152).

**Independent Test**: Text tests in `tests/test_lane_steps.sh` for the skill rules, plus a live trace (S-P9 acceptance): a run with "auto gates" passes a gate, and each floor stop still stops.

**Acceptance Scenarios**:

1. **Given** "auto gates" was granted and no stop applies, **When** the run reaches the Fast plan gate, a Plan decision or the Inspect gate, **Then** the orchestrator gets an advisor review, takes its recommended option, writes it to `decisions.md` with the tag "auto gates", and continues.
2. **Given** "auto gates" was granted, **When** the advisor says BLOCKED, says to stop or names a HIGH or CRITICAL issue, a HIGH or CRITICAL finding is open, the Inspect verdict is BLOCKED, or the next step needs a push, PR merge, delete, outside audience or new dependency, **Then** the gate stops for the user.
3. **Given** "auto gates" was granted and the user setting for `risk: high` is on (the default), **When** the run is `risk: high`, **Then** gates stop as today, and the grill does not offer "auto gates" (D34).
4. **Given** "auto gates" was granted and the lane move-up setting is on (the default), **When** a subagent reports a higher impact area, **Then** the run stops.
5. **Given** the user turned a user-set stop off in the gate settings file, **When** that condition happens, **Then** the gate passes as in scenario 1.
6. **Given** a run ends, **When** the orchestrator writes its last reply, **Then** it lists every "auto gates" choice; a choice the user says no to is undone.
7. **Given** the task line has no "auto gates" in the Full lane, **When** the grill asks its last question, **Then** it offers "auto gates" (and "commit auto" per US1 scenario 6) when they would take effect.

---

### User Story 3 - Only the user's typed words create a grant (Priority: P1)

A grant comes only from a message the user typed, in an exact position. Claude, subagents, other sessions, wakeups and Skill calls cannot create, change or extend a grant.

**Why this priority**: D25: in auto mode a guard `ask` can pass with no person seeing it, so the grant must rest on something the model cannot produce.

**Independent Test**: Prompt hook tests with each non-typed source, each of which must write no grant (negative controls).

**Acceptance Scenarios**:

1. **Given** a subagent report, a message from another session, a scheduled or loop wakeup, or any turn that the transcript does not mark as typed by a person, **When** its text holds "auto gates" or "commit auto", **Then** no grant is written.
2. **Given** a Skill tool call whose args hold "auto gates" or "commit auto", **When** the hook sees it, **Then** no grant is written.
3. **Given** a typed message that only quotes or discusses the phrases (for example a pasted issue, or the words in the middle of a sentence), **When** the hook sees it, **Then** no grant is written.
4. **Given** "yes, commit auto" typed when no build gate is open, **When** the hook sees it, **Then** no grant is written.
5. **Given** a pane worker checkout, **When** any prompt arrives, **Then** no grant is written; D153 task text stays the worker rule.
6. **Given** a Claude tool call that writes the grant record, the gate settings file or the typed stamp folder `.stratum/typed`, **When** the write lock in `hooks/st-approve.py` sees it, **Then** it denies it, from the main session too.

### Edge Cases

- The grant is typed on `main` at task start, and the build later runs on a feature branch: the grant covers the feature branch and never `main` (D35).
- The session ends or a new session starts: the old grant does not hold.
- A new feature starts in the same session: the old grant does not hold.
- The grant record or settings file cannot be read or does not parse: no grant, and all four stops apply.
- The user types both phrases on one task line: both grants are written.
- The Fast lane has no grill, so "auto gates" comes only from the task line (D33). The Quick lane has no gate and does not change.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The prompt hook MUST write a grant only from a turn that the host marks as typed by a person, and never from Skill tool args.
- **FR-002**: The task-line phrases MUST count only as trailing words on a typed `/stratum:st` lane command line. The gate and grill answers MUST count only as the whole message ("yes, commit auto", "auto gates", "commit auto", "auto gates commit auto" or "commit auto auto gates", case and spacing as the plan fixes).
- **FR-003**: "yes, commit auto" MUST count only while a build gate is open (Inspect gate, or the Fast change-plan gate). The grill answer MUST count only while Define is at its last question.
- **FR-004**: A commit grant MUST bind to the session, the run and the lane: the record's `lane` MUST equal the state's `lane`, and that lane MUST NOT be `quick` or `design` (D45, D54, D62). It MUST bind to the feature when the run has a spec folder (D45). It MUST NOT cover the default branch (`refs/heads/main`, `refs/heads/master` and the branch `origin/HEAD` points to; with no `origin/HEAD`, only `main` and `master`; a detached HEAD gets no grant; D40, D50), and MUST NOT apply in the Quick or Design lane, also when `/stratum:st` routes to Quick (D45, D54). It MUST end when the build ends, the run ends (including a refused gate, D43), the lane changes, the session ends or the feature changes. The guard MUST check these on every read, since Claude cannot remove the record: the state's `session` MUST be null or the record's session (D77), and the commit's repo MUST have the project's git common dir (D49).
- **FR-005**: With a valid commit grant and mode `ask`, the guard MUST allow an owned commit on a non-default branch with no prompt. Every other commit check (amend, elsewhere, trailer config, attribution, commit-form deny) MUST stay as today.
- **FR-006**: When the commit mode is already `auto`, the gates and the grill MUST NOT offer "commit auto", and guard behavior MUST NOT change (D11, D26).
- **FR-007**: The guard's empty-stage line MUST read "Nothing is staged yet. Files that this command adds are not listed." (D10).
- **FR-008**: Under "auto gates", the Fast plan gate, Plan choices and the Inspect gate MUST pass on the recommended option after advisor review, unless a stop applies. A `WAIVED` plan review line MUST NOT pass the Inspect gate (D45). The grant MUST end at the run's end, at a lane change (D28) and when the user types any answer other than "yes" or "yes, commit auto" at an open gate (D43). Each main-thread lane start writes the note `Stratum: auto gates on.` or `off.` (D78). Before each of these gates passes, the skill MUST run the read-only check `python3 <plugin root>/hooks/st-phase.py --gates` and pass only when it prints `auto gates on` (D79).
- **FR-009**: The floor stops MUST always stop: advisor BLOCKED, an advisor answer that names a HIGH or CRITICAL issue or says to stop, an open HIGH or CRITICAL finding, an Inspect verdict BLOCKED (D45), and the Always rules (push, PR merge, delete, outside audience, new dependency).
- **FR-010**: The `risk: high` stop and the lane move-up stop MUST be on by default and MUST be turnable off only in a gate settings file in `.stratum/`.
- **FR-011**: Each "auto gates" choice MUST be written to the feature's `decisions.md` with the tag "auto gates" and listed in the end-of-run reply; a choice the user rejects MUST be undone.
- **FR-012**: In the Full lane, when the task line has no "auto gates" and the grant would take effect, the grill's last question MUST offer it.
- **FR-013**: The write lock in `hooks/st-approve.py` MUST deny Claude tool writes (Edit, Write, MultiEdit, NotebookEdit and the Bash forms it can read) to the grant record, the gate settings file and the typed stamp folder `.stratum/typed`, in the main session too (D48, D72).
- **FR-014**: A pane worker checkout MUST write no grant; D153 stays the worker rule.
- **FR-015**: The Define grill and the spec gate MUST still stop under "auto gates".

### Key Entities

- **Grant record**: written only by the prompt hook. Holds the session, the prompt id, the lane, the feature, which grants (commit, gates), each end mark with its reason (`ended_by`), and the UTC time of the last write (data-model E2).
- **Gate settings file**: written only by the user. Holds the two user-set stops (`risk: high`, lane move-up), each on or off; on when missing.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With a commit grant, a build on a feature branch makes zero commit prompts, and each of the 6 still-ask cases of US1 scenario 3 plus a `main` commit still asks or denies (guard test negative controls).
- **SC-002**: Each of the 5 non-typed sources in US3 scenarios 1 and 2 writes zero grants (hook tests).
- **SC-003**: Removing the session, feature or branch check from the guard turns at least one guard test red (negative control).
- **SC-004**: In one live trace with "auto gates", one gate passes on its own with an advisor review and a `decisions.md` line, and one floor stop still stops.
- **SC-005**: With a plain "yes" at the gate, behavior is the same as today: the existing guard and lane tests stay green.

## Assumptions

- The `UserPromptSubmit` hook input has no sender field, and the turn's transcript line is not written yet when the hook runs (research.md R1). The host's sender mark comes from a plugin module: `hooks/st-typed.mjs` handles `prompt.submit` on every prompt and writes a one-use typed stamp for this session at `.stratum/typed/<session id>.json`. The stamp holds the SHA-256 of the prompt only when the origin is `composer` with no `isMeta`, never the text (D69, D72). `hooks/st-phase.py` writes a grant only when the stamp matches this session and this exact prompt (D37, research.md R2). The module API is early access: if it changes, no stamp is written and no grant is made. The `composer` mark was checked in an interactive session before Build (T001, D44).
- Keys sent into the main session's pane (for example a `herdr send-keys` that an agent runs) get the `composer` mark like typed input, so they could make a grant. This is an accepted limit, as D12 is (D38).
- A subagent's tool calls (st-git commits) carry the parent session id, so a main-session grant covers them (research.md R3). A resumed session keeps its id, so the grant also ends at `SessionEnd` and at `SessionStart` with source `resume` or `clear` (D39).
- The Bash write lock (`grant_lock` in `hooks/st-approve.py`) matches command strings, so a disguised write can pass it (D36, D52). This is an accepted limit, as D12 is.
- The FR-013 branch race of spec 034 stays an accepted limit (D12).
- If the user leaves a build with no gate open (no refused gate, no `Build done.`, no `Phase: done`), the commit grant stays on until the next typed lane command, a lane change or the session end. The user accepted this limit (D46): the hook has no other signal that the run stopped. The guard still asks on the default branch, in the Quick and Design lanes, when the record's lane differs from the state's lane, and after `close` or `done`.
- At an open gate, only "yes" or "yes, commit auto" keeps the grants. Any other typed answer, an option code such as "064" or a question ends both (D43). Open gates are only the build gate offer and a floor stop under "auto gates" (D47): a grill question, the spec gate, a Plan open decision without auto gates, an Inspect finding question and the Close gate end nothing.
- Out of scope: the batch 2 follow-ups (Q2), a project file of monitor command forms, Codex runtimes (issue D5).
