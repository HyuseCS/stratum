# Feature Specification: Goal loop batch 1 (issue #160 S-P2, S-P4, S-P5, S-P6)

**Feature Branch**: `stratum-160`

**Created**: 2026-12-14

**Status**: Draft

**Input**: User description: "Issue #160, batch 1: S-P2 headless goal split with a visible PASS line, S-P4 Owns paths in a new folder with a deny list and a roster overlap check, S-P5 models hook warns on a bad entry for another agent, S-P6 routine Close shortcuts become a report line." Decisions: `decisions.md` G1 to G14.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Headless goal judged on a visible PASS line (Priority: P1)

The orchestrator runs a headless worker. The goal judge decides only from what the run shows: a passing test call whose output ends in a line `PASS`. The start step (read the brief) is not part of the condition.

**Why this priority**: A quiet pass gives the judge no evidence (F1, spec 027).

**Independent Test**: `tests/test_st_worker.sh` H1 pins the exact headless prompt and argv.

**Acceptance Scenarios**:

1. **Given** a headless run, **When** `st-worker.sh` calls `claude -p`, **Then** the prompt starts with `/goal Condition, judged only on what this conversation shows after this /goal was set:`, the condition needs the test call's output to end in a line `PASS`, and the text `Start step, not part of the condition: read <brief> first and follow it.` comes after the condition.
2. **Given** a headless run, **When** `claude -p` is called, **Then** the bound is still 540 s and the turn cap is still 30.

---

### User Story 2 - Owns paths: new folders, a deny list, no overlap (Priority: P1)

The orchestrator starts autonomous workers. A task may own a file in a folder that does not exist yet. A path in a protected folder or under a symlinked parent is refused. Two live workers of one roster never own the same path.

**Why this priority**: The `Owns:` list is what the approve hook lets a worker commit without a person.

**Independent Test**: `tests/test_st_worker.sh` B7, B8 and new rows run `start`, `adopt` and `followup` with stubs.

**Acceptance Scenarios**:

1. **Given** `Owns: apps/crm/a.ts` and no `apps/crm` in the base commit, **When** `start --autonomous` runs, **Then** it starts the worker.
2. **Given** an Owns path with a part `.git`, `.stratum`, `.claude`, `.githooks` or `.husky`, **When** `start`, `adopt` or `followup` checks it, **Then** it stops with one line and makes nothing.
3. **Given** an Owns path whose parent is a symlink in the base commit, or in the worktree for `adopt` and `followup`, **When** it is checked, **Then** it stops with one line.
4. **Given** a roster row of another worker whose `.stratum/approve/owns` lists `src/a.py`, **When** `start --autonomous` runs with `Owns: src/a.py`, **Then** it stops with one line naming that worker and makes nothing.
5. **Given** a glob, absolute, `~`, `./` or `..` path, or a path with `//` inside it or a `/./` part, **When** it is checked, **Then** the refusal line `must be repo-relative, with no glob.` prints.

---

### User Story 3 - Models hook warns on another agent's bad entry (Priority: P2)

A bad `.stratum/models.json` entry for one agent no longer stops every other agent.

**Independent Test**: `tests/test_model_hook.py`.

**Acceptance Scenarios**:

1. **Given** a bad entry for `st-nobody`, **When** `stratum:st-git` starts, **Then** the call goes on with st-git's entry and the user sees a warning that names the bad entry.
2. **Given** a bad entry for `st-git`, **When** `stratum:st-git` starts, **Then** the call is denied.
3. **Given** bad JSON or a top level that is not an object, **When** any `stratum:` agent starts, **Then** the call is denied.

---

### User Story 4 - Routine Close shortcuts are a report line (Priority: P3)

At Close, a shortcut marker that names its limit and when to upgrade is reported in one line. Only other rows get the fix now or keep question.

**Independent Test**: `tests/test_shortcuts.sh` text pins on `skills/st-close/SKILL.md` step 6.

**Acceptance Scenarios**:

1. **Given** a row `a.py:3: # ponytail: global lock, use a row lock if writes contend`, **When** Close step 6 runs, **Then** it is one report line with no question.
2. **Given** a row `a.py:3: # ponytail: global lock`, **When** Close step 6 runs, **Then** the user picks fix now or keep.

### Edge Cases

- An Owns path that is itself a protected folder name (`.claude`) is refused.
- A roster row whose worktree or owns file is missing is not live and is skipped.
- A roster row on a third machine (neither `local` nor the new worker's machine) is not checked.
- An empty `.stratum/models.json` object warns about nothing and changes nothing.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The headless prompt MUST use the pane-goal form: a condition judged only on what the conversation shows, then the start step labelled as not part of the condition.
- **FR-002**: The headless condition MUST need a Bash call of the exact test command that exits 0 with output ending in a line `PASS`, and the change left uncommitted.
- **FR-003**: Headless MUST keep the 540 s bound and the 30-turn cap.
- **FR-004**: `chkowns` MUST accept an Owns path whose folder is not in the base commit.
- **FR-005**: `chkowns` MUST refuse a path with a part `.git`, `.stratum`, `.claude`, `.githooks` or `.husky`, in any letter case (G13).
- **FR-006**: `chkowns` MUST refuse a path whose parent is a symlink in the checked commit, and `chklinks` MUST refuse one whose parent is a symlink in the worktree when it exists (`adopt`, `followup`).
- **FR-007**: `start --autonomous` MUST refuse an Owns path that another live roster worker owns, before it makes anything.
- **FR-008**: The old glob, absolute, `~`, `./` and `..` refusals MUST stay. A `//` inside a path and a `/./` part are refused with the same line (new in this feature). A trailing `/` (a folder path) is accepted, as at base.
- **FR-009**: The models hook MUST deny on bad JSON, a non-object top level, or a bad entry for the called agent.
- **FR-010**: The models hook MUST let the call go on, with the called agent's entry applied, when only other entries are bad, and MUST show a warning naming them.
- **FR-011**: Close step 6 MUST report a routine shortcut row as one line with no question, and MUST still ask fix now or keep for every other row.
- **FR-012**: `skills/st-model/SKILL.md` step 6 and `skills/st-status/SKILL.md` step 7, which run the models hook as a file check, MUST show its `systemMessage` warning too, and st-status MUST say that a bad entry stops only its own agent's start (G12).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The brief's full test command prints `PASS`.
- **SC-002**: Each part has a test that was red before its fix.
- **SC-003**: No refusal of the old path rules is lost (B7 rows pass unchanged).

## Assumptions

- The live headless `/goal` probe, the live check that the S-P5 warning shows to the user, and a live Close run are done by the orchestrator (brief rule).
- Headless test commands print `PASS` on success. This project's own full test command has `*`, which `headless` refuses, so a headless run here needs a test command or script that prints `PASS` itself.
- `DESIGN.md` and `skills/st-fast/SKILL.md` drift is for the orchestrator (G8).
- Known limit: `adopt` and `followup` add Owns paths with no overlap check. FR-007 names `start` only.
- Known limit: a roster row on a third machine (neither `local` nor the new worker's machine) is skipped by the overlap check (G5). The skip is marked `ponytail:` at `scripts/st-worker.sh:461`.
- Known limit: the overlap check finds another worker's worktree, an adopted one included, by its branch in `git worktree list` (G10). A worker whose worktree is not on its roster branch is not seen.
- Known limit: the overlap match is exact text. A folder Owns path (`apps/crm`) does not collide with a file under it (`apps/crm/a.ts`). The approve hook compares its owns list by exact path too, so the two agree.
- Known limit: a roster machine field that holds the machine id, while `--machine` gets the label, does not equal the new worker's machine, so that row is skipped as a third machine.
- Known limit: a worktree path with a newline can cut a record of `git worktree list --porcelain`, so the overlap check reads that row wrong.
- Known limit: rows in another clone on the same machine are not listed. The check lists the worktrees of one clone only.
- Known limit: `start --autonomous` checks the owns files before it writes its own. Two parallel autonomous starts can both pass the check before either writes, so `skills/st-worker/SKILL.md` says to run them one at a time.
