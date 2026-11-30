# Implementation Plan: program record

**Branch**: `stratum-83` | **Date**: 2026-11-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/026-program-record/spec.md`, grill decisions D68 to D74 in `decisions.md`, issue #83.

## Summary

A program is a folder `specs/programs/<name>/` with one `decisions.md` and one report per closed phase. A feature joins a program through one `Program: <name>` line in its `spec.md`. Define makes the folder, writes the line, sends the decisions the user picks to the program file as `P` lines, and shows the live `P` decisions and the open forward items. The `st-plan` agent follows and cites the live `P` decisions; the `st-inspect` agent flags lines that go against them. The `st-close` agent writes the phase report with five parts and `<NNN>-F<n>` forward items.

The change is text in five rule files and new rows in two test files, plus one guard subtest in `tests/test_phase_hook.py`. No new script. The phase hook already ignores the program folder (research.md R1).

## Technical Context

**Language/Version**: Markdown rule files (skills, agents). Bash and Python 3 for the tests.

**Primary Dependencies**: None new. Claude Code runs the skills and agents.

**Storage**: Committed files only: `specs/programs/<name>/decisions.md`, `specs/programs/<name>/<NNN-feature>-report.md`, and the `Program:` line in `specs/<NNN-feature>/spec.md`. See [data-model.md](data-model.md).

**Testing**: Phrase rows in `tests/test_plan_rules.sh` and `tests/test_inspect.sh`, and one FR-002 subtest in `tests/test_phase_hook.py` (D1). Every other test that reads a touched file runs unchanged (research.md R6). Task test command: `bash tests/test_lane_steps.sh && bash tests/test_inspect.sh && bash tests/test_plan_rules.sh && python3 tests/test_phase_hook.py`.

**Target Platform**: Linux, the user's PC and laptop. The record is in git, so every machine with the commit reads the same (SC-005).

**Project Type**: Claude Code plugin (skills, agents, hooks).

**Performance Goals**: None.

**Constraints**: Minimum text in the terse style of the rule files. A feature with no `Program:` line sees no new question and no new file (FR-006, SC-004). `skills/st-grill/SKILL.md` is vendored and does not change.

**Scale/Scope**: 5 rule files, 3 test files.

## Constitution Check

No `.stratum/constitution.md` in this repo (base repo, by choice) and no `apps/*/ORDINANCE.md`. No gate. Re-check after design: still none.

## Files and changes

| File | Change | FR |
|------|--------|----|
| `skills/st-define/SKILL.md` step 0.4 (new) | Program from the redo spec (no question in a redo), the description words, or one question when `specs/programs/` has a folder; no question with no folder in `specs/programs/`; the name form for every source, and a bad `Program:` name means no program, so nothing is read or written under `specs/programs/`; make `specs/programs/<name>/decisions.md`; show other program names | FR-003, FR-004, FR-005, FR-006 |
| `skills/st-define/SKILL.md` step 0.5 (new) | Show live `P` decisions and open forward items before the first grill question | FR-016 |
| `skills/st-define/SKILL.md` step 1 | Program decision only on the user's word; `P` line form; next free number; `CHANGES` line and `CHANGED by` start | FR-007, FR-008, FR-009 |
| `skills/st-define/SKILL.md` step 2 | `Program: <name>` line in `spec.md` | FR-005 |
| `skills/st-define/SKILL.md` gate | Commit the program `decisions.md` with the spec | FR-001 |
| `agents/st-plan.md` Read first, Rules | Read the program file from the `Program:` line only, and read none for a bad name; for a feature with a program only, follow live `P` decisions, `CHANGED by` is history; cite `P` codes under `## Constitution Check`; a missing program `decisions.md` is a finding | FR-005, FR-006, FR-010, FR-012 |
| `agents/st-inspect.md` Read, Analysis | Same read rule; flag a line against a live `P` decision with the code and the line; `CHANGED by` is history; a missing program `decisions.md` is a low finding | FR-005, FR-006, FR-011, FR-012 |
| `agents/st-close.md` step 5 (new), Report | Only on the orchestrator's "write the program report" and a `Program:` line; no report for a bad name or a missing folder. Write the report: five parts in order, `None` for an empty part, `<NNN>-F<n>` IDs, `## Closed forward items`, release status; rewrite only its own report, and leave its own old report out of the open-item check; nothing with no `Program:` line | FR-001, FR-005, FR-006, FR-013, FR-014, FR-015, FR-018 |
| `skills/st-close/SKILL.md` step 2, two lines in step 3, step 8 | Step 2: tell the agent to write the program report (Full Close only). Step 3: check the report's five parts in order and show its path; if st-close reports `none`, show its reason. Step 8: commit the report | FR-001, FR-013 |
| `tests/test_plan_rules.sh` | Rows for every C1 to C4 line | US1, US4 |
| `tests/test_inspect.sh` | Rows for every C5 to C9 line, and the guard `#83 fast writes no report` | US2, US3 |
| `tests/test_phase_hook.py` | Subtest `program folder` in `test_feature_directory_on_define`: the program folder alone changes no state; with a new feature that has `spec.md`, `feature_directory` is that feature (D1) | FR-002 |

Not changed: `hooks/st-phase.py` (R1), `skills/st-grill/SKILL.md` (vendored), `procedures/specify.md`, `templates/spec.md`, `skills/st-plan/SKILL.md`, `skills/st-inspect/SKILL.md`, `skills/st-fast/SKILL.md` (design note 7), `README.md`, `DESIGN.md`, `docs/harness/` (R7).

The exact new text is in [contracts/rule-text.md](contracts/rule-text.md).

FR-017 (one feature, one PR) is a delivery rule: this branch and its one PR meet it. No test task.

## Design notes

1. **One way to find the program.** Every reader takes `<name>` from the line of `spec.md` that starts with `Program: `. Define writes that line once, after `**Input**`. `.stratum/state.json` never holds a program.
2. **Live and history.** Live: a line that starts with `- P`. History: a line that starts with `- CHANGED by`. A `CHANGES` line is live. The same words are in Define, Plan and Inspect (contracts C1, C6, C7).
3. **Next free number.** One more than the highest `P` number in the file, `CHANGES` lines counted. Two branches that add lines at once clash in git; the second to merge renumbers (spec Edge Cases).
4. **Open forward items.** Define and Close use one rule: an item under `## Forward items` whose ID no report lists under `## Closed forward items`. When Close checks, it ignores its own old report. An unknown ID under `## Closed forward items` changes nothing.
5. **No-program path.** Define asks nothing with no folder in `specs/programs/` and nothing in a redo, Plan writes no `Program decisions followed:` line, and each agent says "With no such line, read no program file" or "write no report". The existing lane tests stay green (SC-004).
6. **Background research during the grill.** `skills/st-research/SKILL.md` step 5 ignores only `<folder>/decisions.md` of the feature. A `P` line written to `specs/programs/<name>/decisions.md` while research runs shows as a research finding. D2 (user): keep it. `skills/st-research/SKILL.md` does not change; the finding is a known effect (research.md R9).
7. **Only Full Close writes the report (user decision, Inspect F1: A).** `skills/st-fast/SKILL.md` starts the same `st-close` agent. The report step runs only when the orchestrator says "write the program report", and only `skills/st-close/SKILL.md` step 2 says it. A Fast change never rewrites the report from its partial base.

## Security notes

- **Committed user words (data model).** Program decisions hold the user's quoted words and go into git, as feature `decisions.md` files do today. No personal or minors' data is asked for; the rule text adds none. Secrets never go in a decision line: the existing rule of each agent stays.
- **Contracts.** The `Program:` line and the report headings are a contract between Define, Plan, Inspect and Close. They are fixed in contracts/rule-text.md and data-model.md.
- **Paths from user input.** The program name becomes part of a read and write path (`specs/programs/<name>/`). Define puts the description words and the answer in the form lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`). A `Program:` line whose name is not in that form means no program: Define, Plan and Inspect read no program file, Define and Close write nothing under `specs/programs/`, and each says so. This keeps `/`, `..` and spaces out of the path.
- **Access.** Close writes only its own report in `specs/programs/` (FR-018), and only in Full Close. The `st-close` agent's `## Never` list stays: no `.stratum/` state, no product code.
- No sign-in, no secrets, no external service.

## Decisions taken at Plan

- D1: A. The FR-002 guard test is a subtest in `tests/test_phase_hook.py`, and `python3 tests/test_phase_hook.py` joins the task test command (research.md R8).
- D2: A. No change to `skills/st-research/SKILL.md`; a program decision written while grill research runs shows as a research finding (research.md R9).

## Project Structure

### Documentation (this feature)

```text
specs/026-program-record/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/rule-text.md
├── decisions.md
├── checklists/
└── tasks.md
```

### Source Code (repository root)

```text
skills/st-define/SKILL.md
skills/st-close/SKILL.md
agents/st-plan.md
agents/st-inspect.md
agents/st-close.md
tests/test_plan_rules.sh
tests/test_inspect.sh
tests/test_phase_hook.py
```

**Structure Decision**: Plugin layout as it is; no new folder in the plugin. Projects get `specs/programs/` at run time.

## Complexity Tracking

None.

## Validate

Date: 2026-11-30. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | No new dependency. bash 5.3.20 and Python 3.14.10 are present. All 13 `<RD>` commands exit 0 at HEAD `d06c53c` (it differs from `f5f980d` only in `specs/026-program-record/`). All contract anchor lines are in the target files. |
| 2. Test coverage per requirement | CONCERN | F3, F7 |
| 3. Breaking changes | CONCERN | F1, F5 |
| 4. Security and privacy | CONCERN | F6 |

F1. contracts/rule-text.md:88-90, skills/st-fast/SKILL.md:29, :35-36. `skills/st-fast` starts the same `st-close` agent. C8 step 5 has no lane condition and writes the report "as a whole new file, also when it exists". A Fast change on a program feature rewrites the phase report from a base that holds only that change, so it can drop forward item IDs. st-fast step 9 commits only drift-list docs, so the report stays uncommitted. The plan does not name this caller. No spec has a `Program:` line today, so nothing breaks now. -> User decision: (A) only Full Close writes the report: `skills/st-close/SKILL.md` step 2 passes "write the program report" and C8 step 5 runs only on it (recommended), or (B) Fast rewrites the report and st-fast step 9 commits it.

F3. quickstart.md:49-55. The phrase rows check text only. Behavior depends on M1 to M7, and these scenarios have no M step: US1 AC6 through Define (M4 adds the `CHANGES` line by hand), US2 AC3 at Plan, US2 AC5 (missing folder), US3 AC3 (Close writes `## Closed forward items`, but M7 makes those reports by hand), US3 AC4 (Close of a no-program feature), the redo edge case, and SC-004 after Define (M3 checks Define only). -> st-plan: add M steps or extend M4, M5, M6 and M3 for these.

F5. contracts/rule-text.md:70. C6 does not say "for a feature with a program", so every plan gets a new `Program decisions followed: none` line. FR-006 says "as before". -> st-plan: start C6 with "For a feature with a program," or accept the extra line.

F6. contracts/rule-text.md:13-14. Only description words get the lower-case hyphen form (C1 line 2). The answer to the question (line 3) and the `Program:` line get no form check, but the name becomes a write path for Define and Close (`specs/programs/<name>/...`). The plan's security notes do not cover this. -> st-plan: apply the name form to every source, and have Close write no report for a name that is not lower-case words joined by hyphens.

F7. tasks.md:118. "Polish proves each new row can fail", but N1 to N7 break 7 of the 29 phrase rows. All rows use the same `grep -qF` code path, so the risk is low. -> st-plan: change the words to "a sample of rows in each suite" or accept them.
