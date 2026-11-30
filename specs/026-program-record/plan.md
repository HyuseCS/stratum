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

Program decisions followed: none (this feature has no `Program:` line).

## Files and changes

| File | Change | FR |
|------|--------|----|
| `skills/st-define/SKILL.md` step 0.4 (new) | Program from the redo spec, the description words, or one question when `specs/programs/` has a folder; no question with no folder; make `specs/programs/<name>/decisions.md`; show other program names | FR-003, FR-004, FR-005, FR-006 |
| `skills/st-define/SKILL.md` step 0.5 (new) | Show live `P` decisions and open forward items before the first grill question | FR-016 |
| `skills/st-define/SKILL.md` step 1 | Program decision only on the user's word; `P` line form; next free number; `CHANGES` line and `CHANGED by` start | FR-007, FR-008, FR-009 |
| `skills/st-define/SKILL.md` step 2 | `Program: <name>` line in `spec.md` | FR-005 |
| `skills/st-define/SKILL.md` gate | Commit the program `decisions.md` with the spec | FR-001 |
| `agents/st-plan.md` Read first, Rules | Read the program file from the `Program:` line only; follow live `P` decisions, `CHANGED by` is history; cite `P` codes under `## Constitution Check`; missing folder is a finding | FR-005, FR-006, FR-010, FR-012 |
| `agents/st-inspect.md` Read, Analysis | Same read rule; flag a line against a live `P` decision with the code and the line; `CHANGED by` is history; missing folder is a low finding | FR-005, FR-006, FR-011, FR-012 |
| `agents/st-close.md` step 5 (new), Report | Write the report: five parts in order, `None` for an empty part, `<NNN>-F<n>` IDs, `## Closed forward items`, release status; rewrite only its own report; nothing with no `Program:` line | FR-001, FR-005, FR-006, FR-013, FR-014, FR-015, FR-018 |
| `skills/st-close/SKILL.md` steps 3 and 8 | Check the report's parts and show its path; commit the report | FR-001, FR-013 |
| `tests/test_plan_rules.sh` | Rows for every C1 to C4 line | US1, US4 |
| `tests/test_inspect.sh` | Rows for every C5 to C9 line | US2, US3 |
| `tests/test_phase_hook.py` | Subtest `program folder` in `test_feature_directory_on_define`: the program folder alone changes no state; with a new feature that has `spec.md`, `feature_directory` is that feature (D1) | FR-002 |

Not changed: `hooks/st-phase.py` (R1), `skills/st-grill/SKILL.md` (vendored), `procedures/specify.md`, `templates/spec.md`, `skills/st-plan/SKILL.md`, `skills/st-inspect/SKILL.md`, `README.md`, `DESIGN.md`, `docs/harness/` (R7).

The exact new text is in [contracts/rule-text.md](contracts/rule-text.md).

FR-017 (one feature, one PR) is a delivery rule: this branch and its one PR meet it. No test task.

## Design notes

1. **One way to find the program.** Every reader takes `<name>` from the line of `spec.md` that starts with `Program: `. Define writes that line once, after `**Input**`. `.stratum/state.json` never holds a program.
2. **Live and history.** Live: a line that starts with `- P`. History: a line that starts with `- CHANGED by`. A `CHANGES` line is live. The same words are in Define, Plan and Inspect (contracts C1, C6, C7).
3. **Next free number.** One more than the highest `P` number in the file, `CHANGES` lines counted. Two branches that add lines at once clash in git; the second to merge renumbers (spec Edge Cases).
4. **Open forward items.** Define and Close use one rule: an item under `## Forward items` whose ID no report lists under `## Closed forward items`. An unknown ID under `## Closed forward items` changes nothing.
5. **No-program path.** Define asks nothing with no `specs/programs/` folder, and each agent says "With no such line, read no program file" or "write no report". The existing lane tests stay green (SC-004).
6. **Background research during the grill.** `skills/st-research/SKILL.md` step 5 ignores only `<folder>/decisions.md` of the feature. A `P` line written to `specs/programs/<name>/decisions.md` while research runs shows as a research finding. D2 (user): keep it. `skills/st-research/SKILL.md` does not change; the finding is a known effect (research.md R9).

## Security notes

- **Committed user words (data model).** Program decisions hold the user's quoted words and go into git, as feature `decisions.md` files do today. No personal or minors' data is asked for; the rule text adds none. Secrets never go in a decision line: the existing rule of each agent stays.
- **Contracts.** The `Program:` line and the report headings are a contract between Define, Plan, Inspect and Close. They are fixed in contracts/rule-text.md and data-model.md.
- **Access.** Close writes only its own report in `specs/programs/` (FR-018). The `st-close` agent's `## Never` list stays: no `.stratum/` state, no product code.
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
