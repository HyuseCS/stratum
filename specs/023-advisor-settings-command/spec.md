# Feature Specification: advisor settings command

**Feature Branch**: `stratum-121`

**Created**: 2026-11-30

**Status**: Draft

**Input**: User description: "Issue #121: a command to set the Codex advisor model and effort. The advisor reads its mode, model and effort from `.stratum/advisor.json`, and no Stratum command changes them, so the user edits JSON by hand and a bad value stops a lane with `BLOCKED: bad advisor.json`. Grill decisions D50 to D58 in `decisions.md`."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Set the Codex model and effort with one command (Priority: P1)

The user runs `/stratum:st-model advisor model <value> effort <value>` (or says it in plain
words). The command checks each value, writes `.stratum/advisor.json`, keeps every key it does
not change, and replies with the mode, the Codex model and the Codex effort in use. The reply
says that an open Codex tab keeps its old values until it is closed, and
`Commit .stratum/advisor.json to share it.` when the written file is in this checkout, or `Commit <path> in the main checkout to share it.` when the command wrote the main checkout's file from a worktree with no file of its own.

**Why this priority**: This is the problem of the issue: the user must edit JSON by hand, and a
typo stops a lane later.

**Independent Test**: In a project with `{"mode": "codex"}`, run the command with a model and
an effort. Check that the file holds the mode, the model and the effort, and that
`scripts/st-advisor.sh` accepts the file.

**Acceptance Scenarios**:

1. **Given** `{"mode": "codex"}`, **When** the user runs `advisor model gpt-5 effort high`, **Then** the file is `{"mode": "codex", "model": "gpt-5", "effort": "high"}` and the reply names the three values.
2. **Given** a file with `model` and `effort`, **When** the user runs `advisor effort low`, **Then** only `effort` changes.
3. **Given** a file with a `model`, **When** the user runs `advisor model default`, **Then** `model` is removed and the other keys stay.
4. **Given** a file with `model` and `effort`, **When** the user runs `advisor default`, **Then** `model` and `effort` are removed and `mode` stays.
5. **Given** any change, **When** the command replies, **Then** the reply says an open Codex tab keeps its old values until it is closed, and says `Commit .stratum/advisor.json to share it.` when the written file is in this checkout, or `Commit <path> in the main checkout to share it.` when the command wrote the main checkout's file from a worktree with no file of its own.
6. **Given** any change, **When** the command ends, **Then** it made no commit.

---

### User Story 2 - Refuse a bad value and keep the file (Priority: P1)

A value that the advisor script would refuse is refused by the command, with one clear line,
and the file does not change. An existing file that the advisor script would refuse is never
overwritten.

**Why this priority**: A bad value in the file stops a lane at the next advisor point. The
command must never write a file that the script refuses.

**Independent Test**: Run the command with a bad effort (`High`) and with a bad model (`-x`).
Check that each gives one line and the file is byte for byte the same.

**Acceptance Scenarios**:

1. **Given** any file, **When** the user gives a model that does not match `[A-Za-z0-9][A-Za-z0-9._:/-]{0,63}`, **Then** the command refuses it in one line and the file does not change.
2. **Given** any file, **When** the user gives an effort that does not match `[a-z]{1,16}`, **Then** the command refuses it in one line and the file does not change.
3. **Given** any file, **When** the user gives a mode that is not `auto`, `codex`, `both` or `off`, **Then** the command refuses it in one line and the file does not change.
4. **Given** an existing file that is not valid JSON, not an object, has an unknown key, or has a bad value, **When** the user runs the command with any value, **Then** the command changes nothing, shows why, and stops.
5. **Given** a value with no key word before it (for example `advisor gpt-5`), **When** the command reads it, **Then** it asks the user which key the value is for, and writes nothing before the answer.

---

### User Story 3 - Show the settings in use (Priority: P2)

With no value, the command shows the mode, the Codex model and the Codex effort that the
advisor uses, and which file they come from.

**Why this priority**: The user needs to see the values before a change, and today must read
the JSON file.

**Independent Test**: Run `/stratum:st-model advisor` with a file and with no file. Check that
it shows the three values or says that no file exists, and changes nothing.

**Acceptance Scenarios**:

1. **Given** a file with `mode` only, **When** the user runs `advisor`, **Then** the reply shows the mode and says the model and the effort are the Codex default.
2. **Given** no file in the checkout and no file in the main checkout, **When** the user runs `advisor`, **Then** the reply says the mode is not set and the advisor is off, and no file is written.

---

### User Story 4 - First setting asks the mode first (Priority: P2)

When no `advisor.json` exists and the user gives no `mode`, the command first asks the advisor
mode question of `st-init` step 11, then writes the mode with the given values. Nothing goes to
OpenAI unless the user chose it.

**Why this priority**: A file with no `mode` means `auto`, which can send code to OpenAI. The
user must choose that.

**Independent Test**: In a project with no file, run `advisor effort high`. Check that the mode
question comes first and the file holds the chosen mode and the effort.

**Acceptance Scenarios**:

1. **Given** no file, **When** the user runs `advisor effort high`, **Then** the command asks the mode question first, and then writes `{"mode": "<answer>", "effort": "high"}`.
2. **Given** no file, **When** the user runs `advisor mode off model gpt-5`, **Then** the command asks no question and writes both keys.

### Edge Cases

- A worktree with its own `.stratum/advisor.json`: the command writes that file. A worktree with no file: the command writes the main checkout's file, the file the advisor script reads.
- `advisor default` with no file: nothing to remove. The command changes nothing and says so.
- Two values for one key (`model a model b`), or `<key> default` with a value for the same key: the command changes nothing and shows the forms.
- An unknown key word: the command asks which key the word is for and shows the forms, and changes nothing.
- `mode default`: refused, since D56 never removes the mode.
- The Claude Code `/advisor` model: the command does not change it.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `/stratum:st-model` MUST accept the target `advisor`, which sets the advisor mode, the Codex model and the Codex effort in `.stratum/advisor.json` (D50, D51).
- **FR-002**: Each value MUST come after its key word: `model <value>`, `effort <value>`, `mode <value>`. `model default` and `effort default` MUST remove that key (D52).
- **FR-003**: `advisor default` with no key MUST remove `model` and `effort` and keep `mode` (D56). The command MUST never remove `mode`.
- **FR-004**: A value with no key word MUST not fail: the command MUST ask the user which key it is for, and write nothing before the answer (D52).
- **FR-005**: The command MUST check each value with the rules of `scripts/st-advisor.sh`: model `[A-Za-z0-9][A-Za-z0-9._:/-]{0,63}`, effort `[a-z]{1,16}`, mode `auto`, `codex`, `both` or `off`. A bad value MUST be refused with one line that names the key, the value and the rule, and the file MUST not change, also when other values in the same command are good.
- **FR-006**: An existing file that fails the rules of `scripts/st-advisor.sh` MUST never be overwritten: the command MUST change nothing, show why, and stop (D58).
- **FR-007**: The command MUST keep every key it does not change.
- **FR-008**: The command MUST write `.stratum/advisor.json` in the checkout where it runs when that file exists, else the main checkout's file, the same rule the advisor script reads by (D53).
- **FR-009**: When no file exists and no `mode` is given, the command MUST first ask the advisor mode question of `st-init` step 11, then write the mode with the given values (D55).
- **FR-010**: With no value, the command MUST show the mode, the Codex model and the Codex effort in use, and change nothing (D57).
- **FR-011**: The command MUST not commit. Its reply after a change MUST say `Commit .stratum/advisor.json to share it.` when the written file is in this checkout, or `Commit <path> in the main checkout to share it.` when it wrote the main checkout's file from a worktree with no file of its own (D54).
- **FR-012**: The reply after a change MUST say that an open Codex tab keeps its old values until it is closed.
- **FR-013**: The command MUST not change the Claude Code `/advisor` model (D50).
- **FR-014**: `skills/st-init/SKILL.md` step 11 and `README.md` MUST name the command in place of "edit the file".
- **FR-015**: `/stratum:st-status` MUST not change (D57).
- **FR-016**: The `st-model` forms for agents in `.stratum/models.json` MUST keep working as today.

### Key Entities

- **Advisor settings file** (`.stratum/advisor.json`): a JSON object with at most the keys `mode`, `model` and `effort`, all strings. It is committed. With no `mode`, the advisor uses `auto`. With no `model` or `effort`, Codex uses its own default.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The user sets the Codex model and effort with one command and no hand edit of the file.
- **SC-002**: Every value the command writes passes the advisor script's check: 0 lanes stop with `BLOCKED: bad advisor.json` after a change made by the command.
- **SC-003**: A bad value gives one line, and the file is byte for byte the same.
- **SC-004**: The command with no value shows the three values in one reply.

## Assumptions

- The command is a skill (instructions for the model), as `st-model` is today, that runs `scripts/st-advisor-config.sh`. The script does the checks, the merge and the write (research.md R1), with the same rules as the advisor script.
- The command writes no file when the user answers no question it asks.
- `advisor.json` stays committed, as `st-init` step 11 says. The command only tells the user to commit it.
