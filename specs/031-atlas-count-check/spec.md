# Feature Specification: Atlas count check

**Feature Branch**: `031-atlas-count-check`

**Created**: 2026-12-11

**Status**: Built

**Input**: User description: "#140 C1 and Q-N1. C1: the atlas counts are typed by hand, and no test checks them. Add a check to `tests/test_harness_model.sh` that fails when a typed count in the atlas differs from the real count. Q-N1: `docs/harness/atlas/data.mjs:189` asks about a copy of `ponytail-statusline.ps1`, but `hooks/ponytail/ponytail-activate.js` copies only `ponytail-statusline.sh` (`:104`, `:123`). Close the question and fix the question count. Edit `data.mjs`, `SYSTEM.md` and `atlas.html` by hand so the three agree; do not run the rebuild." Grill decisions D158 to D164 are in `decisions.md`.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A wrong atlas count fails a test (Priority: P1)

A maintainer adds or removes a skill, agent, hook, statusline file, script or procedure, or a structure or a question in the atlas, and does not change the typed counts. The harness model test fails and names the count that is wrong.

**Why this priority**: This is C1. Today the counts are typed by hand in three files and no test reads them, so they go stale with no signal.

**Independent Test**: In a copy of the repo, change the typed skill count `48` in `docs/harness/atlas/data.mjs` to `47`, run `bash tests/test_harness_model.sh atlas`, and see it fail with a line that names the count.

**Acceptance Scenarios**:

1. **Given** the atlas counts match the repo, **When** `bash tests/test_harness_model.sh atlas` runs, **Then** it prints `ok   atlas` and exits 0.
2. **Given** one typed count in `data.mjs`, `SYSTEM.md` or `atlas.html` differs from the real count, **When** the atlas check runs, **Then** it prints a `FAIL atlas` line that names the file, the count and both numbers, and the test exits 1.
3. **Given** a typed count is removed or reworded so its words no longer match, **When** the atlas check runs, **Then** it fails and names the file and the missing count.

---

### User Story 2 - The atlas shows Q-N1 as closed (Priority: P2)

A reader of the atlas sees Q-N1 as resolved, with the reason and the date, and the question count says 9 open, 1 resolved.

**Why this priority**: The question asks about a `.ps1` copy that the hook no longer makes. An open question that is already answered wastes a reader's time.

**Independent Test**: Read the N structure in `SYSTEM.md` and `atlas.html`, and the question index in `SYSTEM.md`. Q-N1 is struck through with a ✓ answer; the status line says `9 open · 1 resolved`.

**Acceptance Scenarios**:

1. **Given** the atlas data, **When** Q-N1 is read in `data.mjs`, **Then** it has its question text and a resolved answer that cites `hooks/ponytail/ponytail-activate.js:104` and `:123` and the date.
2. **Given** `SYSTEM.md` and `atlas.html`, **When** they are read, **Then** they show Q-N1 resolved as the system-atlas builder would show it, and every question count says 9 open.

---

### Edge Cases

- The phrase "N hook files" has two meanings: 17 hook files in total, and 7 hook files next to `commands.json` and `hooks.json` in `hooks/`. The check must tell them apart.
- `atlas.html` holds only the "Plugin files mapped" count; the other counts are in `data.mjs` and `SYSTEM.md`.
- Node is not installed: the atlas check already prints `SKIP atlas` and the count check skips with it.
- A question with a routed answer (`to`) counts as resolved, as the builder counts it.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The atlas check MUST compute each real count from the repo: skill folders, agent files, all hook files, the hook files in `hooks/` other than `commands.json`, `hooks.json` and the ponytail folder, ponytail hook files, statusline files, scripts, procedures, all harness files, structures, open questions and resolved questions.
- **FR-002**: The atlas check MUST find each typed count in `data.mjs`, `SYSTEM.md` and `atlas.html` by the words next to it, and fail when a number found differs from the real count.
- **FR-003**: The atlas check MUST fail when a typed count it expects in a file is not found there.
- **FR-004**: Each failure line MUST name the file, the count and both numbers.
- **FR-005**: Q-N1 MUST be closed as resolved in `data.mjs`, `SYSTEM.md` (structure list, question index, status line) and `atlas.html` (`NODES`), in the form the system-atlas builder writes for a resolved question. `data.mjs` and the `SYSTEM.md` structure list keep the question text; the `SYSTEM.md` index line shows only the ID and the answer, as the builder writes it.
- **FR-006**: The question counts in `data.mjs` and `SYSTEM.md` MUST say 9 open questions, and the status line 9 open, 1 resolved. The chapter story of the `all` chapter (`data.mjs:313` and the `CH` line of `atlas.html:163`) MUST name the Open questions tab with no typed count: `lists the gaps by ID.`
- **FR-007**: The three atlas files MUST be edited by hand; the rebuild of `META.buildCmd` MUST NOT run.
- **FR-008**: Every test file that passes before the change MUST pass after it.

### Key Entities

- **Typed count**: a number in an atlas file, found by its words (for example "48 skill folders"), and the real count it must equal.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The full test command exits 0 on the branch.
- **SC-002**: In a copy of the repo, changing any one of the typed counts listed in the brief turns the atlas check red, each one tried.
- **SC-003**: Q-N1 shows as resolved in all three atlas files, and 0 files still say 10 open questions.

## Assumptions

- The real counts today are 48 skills, 17 agents, 17 hook files (7 in `hooks/`, 8 in `hooks/ponytail/`), 3 statusline files, 16 scripts, 10 procedures and 111 files, 24 structures, and 9 open questions after Q-N1 closes.
- The hand edits of `SYSTEM.md` and `atlas.html` match what the system-atlas builder writes for a resolved question (`~/.claude/skills/system-atlas/assets/build.mjs`), so a later rebuild makes no change.
- Q-N2 is not changed.
- No version bump (R2).
