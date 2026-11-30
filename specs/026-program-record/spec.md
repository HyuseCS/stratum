# Feature Specification: program record

**Feature Branch**: `stratum-83`

**Created**: 2026-11-30

**Status**: Draft

**Input**: User description: "Issue #83: a program record for work with many phases. Stratum works on one feature at a time. A program of many phases (each phase its own Full-lane feature) has no shared record in Stratum, so its decisions and phase reports live in RIPER-5 documents next to `/st-full`, and each phase plan is written twice. Add a program folder with shared decisions and one report per phase. Grill decisions D68 to D74 in `decisions.md`."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Start a program and keep its decisions at Define (Priority: P1)

The user says in words at Define that a feature is a phase of a program, for example "phase 1
of program parasat-rebuild". Define makes the program folder `specs/programs/<name>/` with one
`decisions.md`, and writes a `Program: <name>` line into the feature's `spec.md`. When
`specs/programs/` already holds a program, Define asks one question: is this feature part of a
program? In the grill of a program feature, a decision goes to the program `decisions.md` only
when the user says so, or when the orchestrator proposes it and the user agrees. All other
decisions stay in the feature `decisions.md`. A program decision has a `P` code, a date, the
user's words and the rejected options. A change to a program decision is a new line that names
the old one, and the old line stays.

**Why this priority**: Without the folder and its decisions there is nothing for the other
stories to read. It removes the first reason to run RIPER-5 next to the lane: the shared
decisions file.

**Independent Test**: Run Define on a feature described as "phase 1 of program demo". Check
that `specs/programs/demo/decisions.md` exists, that `spec.md` has the line `Program: demo`,
and that a decision the user sends to the program is a `P1` line in the program file and not
in the feature file. Run Define on a second feature with no program words and check that it
asks the one program question and, on "no", writes no `Program:` line.

**Acceptance Scenarios**:

1. **Given** no `specs/programs/` folder, **When** the user says "phase 1 of program demo" at Define, **Then** Define makes `specs/programs/demo/decisions.md` and the spec gets `Program: demo`.
2. **Given** `specs/programs/` with one or more programs, **When** Define starts a feature with no program words, **Then** Define asks one question: is this feature part of a program, and which one.
3. **Given** the answer "no" or no folder in `specs/programs/`, **When** Define writes the spec, **Then** the spec has no `Program:` line and the lane works as before.
4. **Given** a program feature in the grill, **When** the user says a decision is for the program, or agrees to the orchestrator's proposal to put it there, **Then** it is written to the program `decisions.md` as `- P<n> (<date>): <decision>. Your words: "<quote>". Rejected: <other>.`, with the next free `P` number.
5. **Given** a program feature in the grill, **When** a decision is not sent to the program, **Then** it goes to the feature `decisions.md` as today.
6. **Given** a program decision P3, **When** the user changes it, **Then** a new line `- P<n> (<date>) CHANGES P3: ...` is added, the P3 line gets `CHANGED by P<n>` at its start, and the old text of P3 stays.
7. **Given** a `specs/programs/<name>/` folder, **When** the phase hook looks for a new feature folder, **Then** it never takes the program folder as a feature.

---

### User Story 2 - Plan and Inspect follow the program decisions (Priority: P1)

For a feature whose spec has a `Program: <name>` line, Plan reads the program `decisions.md`
and cites in the plan each `P` code it follows. Inspect reads the same file and flags a spec,
plan or task line that goes against a live `P` decision. A decision marked `CHANGED by` is
history: Plan and Inspect follow the decision that changed it.

**Why this priority**: The program decisions are worth nothing if a phase plan can break them
with no warning. This removes the second reason for the double plan: the RIPER-5 plan was the
place where the shared decisions were checked.

**Independent Test**: Make a program with `P1: phase plans use no new dependency`. Give a
program feature a plan line that adds a dependency. Check that Inspect reports it with the
`P1` code and the line. Remove the program line from the spec and check that Inspect reports
no program finding.

**Acceptance Scenarios**:

1. **Given** a program feature, **When** Plan writes the plan, **Then** the plan names each `P` code it follows.
2. **Given** a program feature and a spec, plan or task line that goes against a live `P` decision, **When** Inspect runs, **Then** it reports a finding with the `P` code and the line.
3. **Given** a `P` decision marked `CHANGED by P<n>`, **When** Plan or Inspect reads it, **Then** it follows P<n> and does not flag a line for going against the old text.
4. **Given** a feature with no `Program:` line, **When** Plan and Inspect run, **Then** they read no program file and work as before.
5. **Given** a `Program: <name>` line whose `decisions.md` does not exist, **When** Plan or Inspect runs, **Then** it says that the program `decisions.md` is missing and does not stop the lane on it.

---

### User Story 3 - Close writes the phase report (Priority: P2)

At Close of a program feature, the lane writes `specs/programs/<name>/<NNN-feature>-report.md`
with five parts: what was built, known differences from the plan, risks left, forward items
for later phases, and release status. Each forward item has an ID `<NNN>-F<n>`. When this phase
closes forward items of earlier phases, the report lists them under "Closed forward items". The
report is committed like a spec.

**Why this priority**: The report replaces the RIPER-5 phase report. It is needed for the
fourth story, but a program can already use stories 1 and 2 without it.

**Independent Test**: Close a program feature `027-demo-p1`. Check that
`specs/programs/demo/027-demo-p1-report.md` exists with the five parts, and that each forward
item has an ID like `027-F1`. Close a feature with no program and check that no report is
written.

**Acceptance Scenarios**:

1. **Given** a program feature at Close, **When** Close ends, **Then** `specs/programs/<name>/<NNN-feature>-report.md` exists with the five parts in this order: what was built, known differences from the plan, risks left, forward items, release status.
2. **Given** a report with forward items, **When** it is written, **Then** each forward item has a unique ID `<NNN>-F<n>`, counted from 1 inside the report.
3. **Given** a phase that closes forward items of earlier reports, **When** its report is written, **Then** it lists their IDs under "Closed forward items".
4. **Given** a feature with no `Program:` line, **When** Close runs, **Then** it writes no program report.
5. **Given** a phase with nothing for one of the five parts, **When** the report is written, **Then** that part says "None" and is not left out.

---

### User Story 4 - Define shows the open forward items (Priority: P2)

At Define of a program feature, the lane reads the program `decisions.md` and the forward items
of each earlier report, and shows the user the live `P` decisions and each forward item that no
report closed, before the grill questions.

**Why this priority**: This carries the work of one phase into the next, which the RIPER-5
reports did by hand. It needs the reports of story 3.

**Independent Test**: Make a program with two reports: `027` with forward items `027-F1` and
`027-F2`, and `028` that lists `027-F1` under "Closed forward items" and has `028-F1`. Start
Define on a third feature of the program. Check that it shows `027-F2` and `028-F1` and not
`027-F1`.

**Acceptance Scenarios**:

1. **Given** a program feature at Define, **When** the program is known, **Then** Define shows each live `P` decision and each open forward item with its ID and its report.
2. **Given** a forward item listed under "Closed forward items" in any report, **When** Define shows the open items, **Then** that item is not shown.
3. **Given** a program with no reports or no open forward items, **When** Define starts, **Then** it says there are no open forward items.

---

### Edge Cases

- The user names a program that does not exist yet while other programs exist: Define makes the new folder, as in story 1, and shows the names it found so a typo can be caught.
- Two features of one program run on two branches at the same time: each writes only its own report, and both add `P` lines to the same `decisions.md`. The second branch to merge resolves the clash and gives its new line the next free `P` number.
- A program name with a space or upper-case letters: Define uses the lower-case hyphen form, as for a feature short name. A `Program:` line with such a name means the feature has no program: no program file is read, and nothing is written under `specs/programs/`.
- A forward item ID in "Closed forward items" that no report has: Define ignores it and the item list stays right.
- A feature redo at Define (state names an existing feature): Define keeps the existing `Program:` line if it has one, and does not ask the program question, also when the spec has no `Program:` line.
- A `Program:` line in `spec.md` and a `program` value elsewhere (state file): only the spec line counts.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The program folder MUST be `specs/programs/<name>/`, holding one `decisions.md` and one `<NNN-feature>-report.md` per closed phase, and it MUST be committed like a spec (D68).
- **FR-002**: The phase hook MUST never take `specs/programs/` or a folder under it as a feature folder (D68).
- **FR-003**: Define MUST make `specs/programs/<name>/decisions.md` when the user says in words that the feature is a phase of a program that has no folder yet (D71).
- **FR-004**: When `specs/programs/` holds one or more programs and the user gave no program words, Define MUST ask one question: is this feature part of a program (D70).
- **FR-005**: A program feature's `spec.md` MUST carry one `Program: <name>` line, and every agent MUST find the program from that line only, not from `.stratum/state.json` (D70).
- **FR-006**: A feature with no `Program:` line MUST run every phase as before, with no new question when `specs/programs/` holds no folder (D70).
- **FR-007**: In the grill of a program feature, a decision MUST go to the program `decisions.md` only when the user says so or agrees to the orchestrator's proposal; every other decision MUST go to the feature `decisions.md` (D71).
- **FR-008**: A program decision MUST use the form `- P<n> (<YYYY-MM-DD>): <decision>. Your words: "<quote>". Rejected: <other>.`, with `n` the next free number in that program, counting `CHANGES` lines too (D69).
- **FR-009**: A change to a program decision MUST be a new line `- P<n> (<date>) CHANGES P<m>: ...`; the P<m> line MUST get `CHANGED by P<n>` at its start and keep its old text (D69).
- **FR-010**: Plan MUST cite in the plan each `P` code of the feature's program that it follows (D72).
- **FR-011**: Inspect MUST flag each spec, plan or task line that goes against a live `P` decision, with the `P` code and the line (D72).
- **FR-012**: Plan and Inspect MUST treat a line marked `CHANGED by` as history and follow the decision that changed it.
- **FR-013**: Close MUST write `specs/programs/<name>/<NNN-feature>-report.md` for a program feature, with five parts in order: what was built, known differences from the plan, risks left, forward items, release status (D72).
- **FR-014**: Each forward item MUST have an ID `<NNN>-F<n>`, with `NNN` the feature number and `n` counted from 1 in that report (D73).
- **FR-015**: A report MUST list, under "Closed forward items" after the forward items part, the IDs of earlier forward items this phase closed (D73).
- **FR-016**: Define of a program feature MUST show the live `P` decisions and each forward item that no report lists as closed (D72, D73).
- **FR-017**: All four parts MUST ship as one feature and one PR (D74).
- **FR-018**: When Close runs again on the same feature, it MUST rewrite that feature's own report, change no other report, and leave that old report out of its open-item check.

### Key Entities

- **Program**: a named set of features, one per phase. It has a folder under `specs/programs/`, one decisions file and the phase reports.
- **Program decision**: a line with a `P` code, a date, the decision, the user's words and the rejected options. It can be changed by a later decision; it is never deleted.
- **Phase report**: one file per closed program feature, with five parts and an optional "Closed forward items" list.
- **Forward item**: work a phase leaves for a later phase, with an ID `<NNN>-F<n>`. It is open until a later report lists it as closed.
- **Program line**: the `Program: <name>` line in a feature's `spec.md` that ties the feature to its program.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A program of three phases runs with the Full lane alone: no RIPER-5 document and no second plan is needed to keep its shared decisions and phase reports.
- **SC-002**: In a test program, Inspect reports 100% of the seeded lines that go against a live `P` decision, and reports none for a decision marked `CHANGED by`.
- **SC-003**: At Define of a later phase, the list of open forward items matches the reports exactly: every open item shown, no closed item shown.
- **SC-004**: A feature with no program shows no new question and no new file in any phase, and every existing lane test still passes.
- **SC-005**: The program record reads the same on every machine that has the commit, because it lives only in committed files.

## Assumptions

- The program name follows the feature short-name rule: lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`).
- "Live" `P` decision means a line that starts with `- P`. A line that starts with `- CHANGED by` is history.
- Release status is free text written at Close: the state of the feature's branch at Close (for example "not merged, PR open").
- Close writes the report as part of its existing doc work, only on a Full-lane Close (a Fast-lane Close writes none), and it is committed with the other Close files.
- A `track` setting for a program (#84) is out of scope.
- Moving the parasat rebuild's existing RIPER-5 documents into a program folder is out of scope; the user can do it by hand.
