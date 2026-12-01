# Data model: program record

All data is committed Markdown. No state file holds a program (FR-005, D70).

## Program folder

- Path: `specs/programs/<name>/` (D68). `<name>` is lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`), as a feature short name (spec Assumptions), from every source: description words and the answer to the program question are put in that form. A `Program:` line whose name is not in that form means no program: Define, Plan and Inspect read no program file for it, Define and Close write nothing under `specs/programs/`, and each says so.
- Holds: one `decisions.md` and one `<NNN-feature>-report.md` per closed phase (FR-001).
- Made by: Define (`skills/st-define/SKILL.md` step 0.4) when a program has no folder yet (FR-003).
- Committed: at the Define gate (`decisions.md`) and at Close (the report), with exact paths.
- Never a feature folder: `hooks/st-phase.py:138-139` records a new folder only when `specs/<folder>/spec.md` exists, and it scans one level only. `specs/programs/` has no `spec.md` (FR-002).

## Program line

- Form: a line in the feature's `spec.md` that starts with `Program: `. `<name>` is the rest of the line. Example: `Program: demo`.
- Place: after the `**Input**` line, with a blank line before it. One per spec.
- Writer: Define step 2. A redo keeps it if it is there, adds none if it is not, and asks no program question.
- Readers: Define (redo), the `st-plan`, `st-inspect` and `st-close` agents. They read it from `spec.md` only, never from `.stratum/state.json` (FR-005).
- No line: the feature has no program and every phase runs as before (FR-006).

## Program decisions file

- Path: `specs/programs/<name>/decisions.md`.
- Start: `# Program decisions: <name>`, a blank line, then `A line that starts with "- CHANGED by" is history: follow the decision it names.`
- Writer: the Define orchestrator in the grill, only for a decision the user sends to the program or agrees to send (FR-007).

### Program decision line (FR-008)

```text
- P<n> (<YYYY-MM-DD>): <decision>. Your words: "<quote>". Rejected: <other>.
```

- `<n>`: one more than the highest `P` number in the file, `CHANGES` lines counted.
- Live: a line that starts with `- P`.

### Change line (FR-009)

```text
- P<n> (<YYYY-MM-DD>) CHANGES P<m>: <decision>. Your words: "<quote>". Rejected: <other>.
```

The changed line keeps its text and gets a new start:

```text
- CHANGED by P<n>. P<m> (<YYYY-MM-DD>): <old decision>. Your words: "<old quote>". Rejected: <old other>.
```

- History: a line that starts with `- CHANGED by`. Plan and Inspect follow `P<n>` (FR-012). Define does not show it.
- A change line is live and can itself be changed later the same way.
- Example: P3 changed by P7. P7 starts with `- P7 (2026-12-02) CHANGES P3:`. P3 starts with `- CHANGED by P7. P3 (2026-11-30):`.
- Two branches that add `P` lines at once: the second branch to merge resolves the clash and gives its line the next free number (spec Edge Cases). No tool does this.

## Phase report

- Path: `specs/programs/<name>/<NNN-feature>-report.md`, with `<NNN-feature>` the feature folder name, for example `027-demo-p1-report.md` (FR-013).
- Writer: the `st-close` agent, only when Full Close (`skills/st-close/SKILL.md` step 2) tells it "write the program report". The whole file each run. It changes no other report (FR-018). A Fast change never writes it.
- Parts, in this order, each a `##` heading: `What was built`, `Known differences from the plan`, `Risks left`, `Forward items`, `Release status`. A part with nothing says `None` (US3 scenario 5).
- `## Closed forward items`: only when this phase closed earlier forward items, right after `## Forward items` (FR-015). One line `- <ID>` each.
- Release status: free text, the state of the feature's branch at Close, for example "not merged, PR open".

## Forward item

- Line: `- <NNN>-F<n>: <item>` under `## Forward items`. `<NNN>` is the feature number, `<n>` counts from 1 in the report (FR-014). Example: `- 027-F2: move the export to the new API`.
- Open: no report lists its ID under `## Closed forward items`. When Close checks, it ignores this feature's own old report.
- Closed: some report lists its ID there. An ID there that no report has changes nothing.
- Shown: at Define of a program feature, each open item with its ID and its report (FR-016).
