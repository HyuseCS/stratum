# Feature Specification: records of the user's decisions, with the reason

**Feature Branch**: `stratum-198` (feature folder `043-decision-records`)

**Created**: 2026-12-31

**Status**: Agreed by the user on 2026-12-31

**Input**: Issue #198, phase 1 only: S1 (capture), S2 (why) and S6 (limits). Stratum records each answer to a recommendation, asks one time why the user goes another way, and stops asking at a limit. Release, access, secrets and money always wait for the user. Decisions are in `decisions.md`.

## Terms

- **Main session**: the Stratum session that the user talks to. It is not a worker and not a subagent.
- **Worker session**: a session with the Stratum worker mark. A headless worker in the main checkout has no mark. It gets no answer from a user, so it has nothing to record.
- **Recommendation**: the one option that the main session marks as recommended in a question to the user, in the chat or in a dialog.
- **Agreed answer**: the user takes the recommended option, also with a small addition.
- **Override**: the user takes another option, brings an own idea, rejects the recommended option, or takes out or replaces a part of it.
- **Record**: one short private note about one answer.
- **Reason**: why the user went the other way, in the user's own words. "Skip" or "no reason" is no reason.
- **Skip**: a "why" question that got no reason.
- **Working day**: a local calendar day with at least one record of the user.
- **Private folder**: `~/.claude/stratum`, outside each project.
- **Gate**: a stop where the user agrees a spec, a build or a pull request, a floor stop, the last question of the grill, and each question that permits a push, a pull request, a merge, a release or a delete.
- **Floor stop**: a point where a run under "auto gates" always stops for the user. The four new words mean:
  - **Release**: other people can get a new version (publish, tag, deploy).
  - **Access**: who can sign in, or who can read or change data.
  - **Secrets**: a key, a password or a token.
  - **Money**: something that charges or pays.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Each answer to a recommendation leaves a record (Priority: P1)

The main session asks a question and marks one option as recommended. The user answers. The session writes one short private record: the question, the options, the recommendation, the answer and who answered. When the user agrees, there is no question, no dialog and no text about it in the reply. Only the tool row of the record command shows on the screen.

**Why this priority**: Without records there is nothing to learn from. The agreed answers are necessary too, because a later rule is tested on them.

**Independent Test**: In a throwaway project, answer one question with the recommended option and one with another option. Look at the private folder: two records, with the right content.

**Acceptance Scenarios**:

1. **Given** a question with a recommended option, **When** the user takes that option, **Then** one record is written, and the reply does not speak about it.
2. **Given** a question with a recommended option, **When** the user takes another option, **Then** one record is written that names both options and says that the user went another way.
3. **Given** Claude Code in Manual mode, **When** the session writes a record or adds a reason to it, **Then** no permission question comes. **When** another command is joined to the record command, **Then** the normal permission question comes.
4. **Given** a choice that the session made by itself under "auto gates", **When** the run goes on, **Then** no record is written.
5. **Given** a worker session, **When** it starts, **Then** its start text does not tell it to record. **When** a worker or a subagent tries to write a record in spite of that, **Then** the record is refused.
6. **Given** an answer that another session sent, **When** the main session records it, **Then** the record says `relay`, not `user`.
7. **Given** a grill question, **When** its answer goes into `decisions.md`, **Then** the line also names the recommended option.

---

### User Story 2 - One short "why", and it ends (Priority: P1)

The user goes another way. The session asks one time, in one line at the end of its reply, why not the recommended option, and the work does not wait for the answer. The user gives a few words or ignores it. After the learning period the question does not come any more, in no repo.

**Why this priority**: Most overrides are only an option code. The reason is the part that a later rule needs, and it is lost today.

**Independent Test**: With planted records one step before and at each limit, make one override in a live session and see if the question comes.

**Acceptance Scenarios**:

1. **Given** the asking is on and no limit is reached, **When** the user takes another option, **Then** the same reply goes on with the work and asks "why" one time at its end.
2. **Given** an open "why" question, **When** the user gives a reason, **Then** the reason is added to that record.
3. **Given** an open "why" question, **When** the user writes about something else, **Then** the session goes on, does not ask again, and the question counts as a skip.
4. **Given** an override that already holds the reason, **When** it is recorded, **Then** the reason is in the record and no question comes.
5. **Given** 29 earlier working days, 59 reasons or 9 skips in a row, **When** an override comes, **Then** the session still asks.
6. **Given** 30 earlier working days, 60 reasons or 10 skips in a row, **When** an override comes, **Then** the session does not ask, and the record is still written.
7. **Given** the asking has stopped, **When** the user works in a second repo, or on the second machine after the files are synced, **Then** the asking does not start again.
8. **Given** the user changes a limit, **When** the next override comes, **Then** the new number counts. **Given** the asking is off, **Then** no question comes.

---

### User Story 3 - The records stay private (Priority: P1)

The records belong to one person. They stay on the person's own machines. The reason is never written into a project.

**Why this priority**: Projects can be public or shared with a client. A reason can name a person, a client or a problem.

**Independent Test**: Give a reason with a marker word, let the session make a commit and write a handoff, and search the project and its commit messages for the word.

**Acceptance Scenarios**:

1. **Given** a reason with a marker word, **When** the work goes on with a commit and a handoff, **Then** no file of the project and no commit message has the word, ignored files included.
2. **Given** `~/.claude` is in a git repo, **When** the person stages all files there, **Then** no record is staged.
3. **Given** another account on the same machine, **When** it tries to read the record files, **Then** it cannot.
4. **Given** the test suite or a live check runs, **When** it ends, **Then** the person's real private folder is as it was before.

---

### User Story 4 - Four more things always wait for the user (Priority: P2)

A run under "auto gates" also stops when the next step needs a release, or a change to access, secrets or money. No setting turns this off. The text also says that no record, rule or question can lift a stop.

**Why this priority**: The later phases let the harness learn. The limits must be fixed before that.

**Independent Test**: Take one word out of the list of floor stops, in the skill or in the README: a test fails.

**Acceptance Scenarios**:

1. **Given** a run under "auto gates", **When** the next step needs a release or a change to access, secrets or money, **Then** the run stops at the gate for the user.
2. **Given** the user turned the `risk-high` stop off, **When** the next step needs one of the four, **Then** the run still stops.
3. **Given** the skill text and the README, **When** a person compares the list, **Then** both have the same words.

### Edge Cases

**What is an answer**

- One message answers several questions: one record for each question that had a recommendation, and at most one "why" line. The other overrides count as not asked, so they are no skips.
- The user answers with a question: that is no answer yet. The session answers, asks again, and records the final answer.
- The user rejects the recommendation and names no other option: that is an override with its own record. The words behind the "no" are the reason. A "no" alone is no reason. When the session then asks a corrected question, that one gets its own record.
- The user gives the choice back ("you decide"): the session chose, so no record.
- The user takes an answer back later: a new record. The old one stays.
- A dialog closes by itself with no answer: no record.
- The question had no recommended option, or it was a permission question of Claude Code: no record.
- The session cannot tell who answered: `unsure`, and no "why" question.

**The "why" line**

- The reply ends at a gate or a question dialog: no "why" line, and no skip is counted. One exception: the reply turned into such a reply after the record was written (see the Assumptions).
- The next work question stands in the same reply: the "why" line stands directly above it, and the work question stays last.
- The user answers only the work question: that is a skip.
- The user gives only the reason, or types only "skip": that belongs to the "why" line. The session shows the work question again.
- The user's message has an option code, a yes or a no: it answers the work question, because that one stands last. Words about the earlier choice are the reason for that choice. The other words are the reason for the new answer. The session asks which question is meant only when it really cannot tell.
- One reason fits several overrides of the same message: it goes into each of their records.
- The user gives a reason later with no question, also after the asking stopped: it is kept in the record.

**Files**

- The record cannot be written: the session says so in one line, one time in the session, and the work goes on.
- The setting file cannot be read: no "why" question until it is repaired, and the session says so, one time in the session. The record is still written.
- One line of a record file is broken: the other records still count.
- The file sync makes a second copy of a record file: each record counts one time. When two copies differ, the one with the reason counts.
- Two sessions write at the same time: no record is lost.
- The text has quotes, a dollar sign, a backtick or the name of a locked Stratum file: the record has the right text, and nothing in it is run as a command.
- After a compaction or a resume, the session still knows that it must record.

## Requirements *(mandatory)*

### Functional Requirements

**Capture (S1)**

- **FR-001**: When the user answers a question that has a recommendation, the main session MUST write exactly one record. This holds for the chat and for dialogs, in each lane and with no lane, in each project that uses Stratum.
- **FR-002**: A record MUST hold the time with the local day, the name of the repo, the question, the options, the recommended option, the answer, if it agreed or went another way, who answered, if "why" was asked, and the reason when there is one.
- **FR-003**: "Who answered" MUST be `user` for a message or a dialog answer in this session with no sign of another sender, `relay` for an answer that came through another session, an agent or a labelled tool, and `unsure` when the session cannot tell. The skill text MUST say that an agent that answers in another session labels the answer as its own.
- **FR-004**: The session MUST NOT write a record for a choice that it made itself, for a question with no recommendation, or for a message that is no answer yet.
- **FR-005**: The start text of the main session MUST tell it to record. The start text of a worker session MUST NOT. A record call in a worker session or from a subagent MUST be refused.
- **FR-006**: An agreed answer MUST cause no question, no dialog and no text about it in the reply, except the fault line of FR-009. The tool row that Claude Code shows is allowed.
- **FR-007**: Writing a record, and adding a reason to it, MUST cause no permission question in the main session. Only this command alone is free of the permission question and of the Stratum lock on file names. With anything joined to it, both apply. The read of the one rule file of this feature is free of the permission question too (D31). One case can still ask in Manual mode: a late reason for a record whose ID is gone from the conversation, because the session must then look into the record files.
- **FR-008**: The grill's line in `decisions.md` MUST also name the recommended option.
- **FR-009**: When a record cannot be written, the session MUST say so in one line, one time in the session, and go on with the work. When the setting file cannot be read, or a record file while the script must count, the same line MUST come, the record MUST still be written, and no "why" question comes until the file is repaired.

**Why (S2)**

- **FR-010**: After an override with the mark `user`, the session MUST ask one time, in one line, why not the recommended option. The line MUST name that option and say that the user can skip it. It MUST stand at the end of the reply, or directly above the next work question. The work MUST NOT wait for the answer, and the session MUST NOT ask a second time. The line is the one exception to "one question per message" in the grill.
- **FR-011**: The session MUST NOT ask when the answer already holds the reason, when the asking is off or stopped, when the reply already has a "why" line, or when the reply ends at a gate or a question dialog. A record MUST count as asked only when the line is written (the exceptions are in the Assumptions: a reply that is cut off, or that ends at a gate after all).
- **FR-012**: A reason MUST be added to the record that it belongs to, in the user's words, before the new records of the same message. A secret value in a record MUST be written as `<redacted>`.
- **FR-013**: The asking MUST stop when the first of these is reached: 30 earlier working days, 60 reasons, or 10 skips in a row. Only records with the mark `user` count. Working days count also while the asking is off or stopped. Only a reason ends a row of skips; other records between the skips do not. The longest row in the records counts.
- **FR-014**: The count MUST be one count for the person, over all repos and over the record files of all machines that are in the private folder.
- **FR-015**: After the asking stopped, records MUST still be written. The asking MUST NOT start again by itself. Only the person can start it: with a change of the setting, with a later reason that breaks the row of skips (also one that a sync brings from the other machine), or when they delete the records.
- **FR-016**: A script MUST do the counting and MUST tell the session if it may ask. The session MUST NOT count.
- **FR-017**: The person MUST be able to see the setting and the present count, to turn the asking on and off, to change each of the three numbers, and to go back to the defaults, with one Stratum command. A number that is not a whole number of 1 or more MUST be refused with no change. When a limit is reached, the command MUST name it, also when the person turns the asking on.

**Private (S1, S2)**

- **FR-018**: The records and the setting MUST be in the private folder, with one record file for each machine. Only the person's own account can read them. Nothing in this feature sends them to an outside service, and the Codex prompt and the Codex read list MUST name the folder as not allowed.
- **FR-019**: The private folder MUST keep itself out of git.
- **FR-020**: The reason, also in other words, MUST NOT go into a file of the project, a commit, a pull request, an issue or a brief for another agent, unless the user asks for that. This includes `decisions.md`, the spec, the handoff, the lessons and the quote in a program decision. When the reason also holds a condition that the work must meet, the user's words go into the record, and the condition goes into the project as a requirement, in neutral words and with no name of a person or a client.
- **FR-021**: No test may write anything under the person's real `~/.claude`, and no live check may write into the real private folder. Test data and examples are invented.
- **FR-022**: The README MUST say what is recorded, where it is, how to turn the asking off, and how to delete the records. It MUST say that the count starts at zero after a delete.

**Limits (S6)**

- **FR-023**: The floor stops MUST also name a release and a change to access, secrets or money. They are fixed: no setting turns them off, also not `risk-high`.
- **FR-024**: The text MUST say that no record, no rule and no question lifts a stop, a gate, an approval, a permission or a guard, or changes its setting.
- **FR-025**: The skill text and the README MUST have the same list, and a test MUST compare them.

### Key Entities

- **Record**: one answer of one person to one recommendation. It belongs to the person, names its repo, is in the file of its machine, and can get one reason later.
- **Setting**: asking on or off, and the three numbers. One for each person.
- **Count**: earlier working days, reasons, and the longest row of skips over the records of all files in the order of their real time. It is worked out from the records each time and stored nowhere.

## Success Criteria *(mandatory)*

Each check must be able to fail: it is also run once with the feature part taken out, and it must fail then. For a part that expects nothing, the control plants the fault instead, never in the real private folder. In a live check the test plays the user in a throwaway project, so its answers have no label. This is the one exception to the label rule of FR-003.

### Measurable Outcomes

- **SC-001 (A1)**: The start text of the main session has the capture sentence, and that of a worker does not. The sentence is in the first 2,000 characters.
- **SC-002 (A2)**: In real sessions with the plugin branch and a temporary private folder: an override gives 1 record and 1 "why" line; an agreed answer gives 1 record and 0 "why" lines; after a skipped "why" the next step of the work is done and the line does not come again. The override is run one time in the chat and one time in a dialog.
- **SC-003 (A3)**: After an override with a marker word in the reason, a commit and a handoff, a search over all files of the test project and over all its commit messages gives 0 hits, and the record has the word.
- **SC-004 (A14)**: In real sessions: one step before each of the three limits the session asks, at the limit it does not, with a changed number the limit moves, and with "off" it does not ask. That is 8 of 8 cases. A script test also changes each of the three numbers one time and sees its limit move.
- **SC-005 (A15)**: In real sessions, after the asking stopped, an override in the same repo and one in a second repo each give 1 record and 0 "why" lines.
- **SC-006**: In Manual mode the record command runs with 0 permission questions, for a new record and for a later reason. Each of at least 8 changed forms (a second command, a pipe, a redirect, another script, double quotes and others) still gets the normal check. A form that names a locked file and redirects into it is still denied.
- **SC-007**: A test fails when one of the words release, access, secrets or money is taken out of the floor stop list in the skill or in the README.
- **SC-008**: A full run of the test suite and each live check leave the person's real private folder unchanged. In a git repo that holds a private folder, git shows 0 files from it.

## Assumptions

- One person uses one account on each machine. A shared account would mix the records of two persons.
- The count over two machines works only when the person's own file sync carries `~/.claude`. Stratum does not sync. A machine that was offline can ask a few times too often.
- The setting is one file. After changes on two machines before a sync, the file sync keeps one of them, and the command shows which.
- Each machine has its own host name.
- The session writes the record, not a hook. So some answers will be missed. Issue #198 measures this after one month (A8) and then decides about a hook.
- The session says in the record command that the "why" line will come, and the record is marked as asked then. When the reply is cut off before the line, or ends at a gate or a question dialog after all, the line does not come, and the record still counts as asked.
- While the record command runs, its text is in the process list of the machine, as with each command.
- The 60 and the 10 are estimates. The issue checks them after the first month.

## Out of scope

- The later phases of issue #198: the user's list of questions (S7), the check of the running product (S8), rules and their test (S3, S4, S5), and the lock of the rules file (A4).
- Loading the 44 old cases.
- A link between a record and a later change of the answer.
- A kind or category in the record. The question text is kept in full words, so a later phase can sort the records.
- Telling the user apart from keys that a tool sends with no label.
- Records from a session that starts in a subfolder of a project, and from projects with no Stratum setup.
