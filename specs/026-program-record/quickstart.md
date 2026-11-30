# Quickstart: program record

Run every command from the repo root of the `stratum-83` worktree. Baseline: every test below passes on commit `f5f980d`.

Reader tests (`<RD>`): `bash tests/test_plan_rules.sh && bash tests/test_inspect.sh && bash tests/test_lane_steps.sh && bash tests/test_research.sh && bash tests/test_state.sh && bash tests/test_shortcuts.sh && bash tests/test_test_scope.sh && bash tests/test_worker_rules.sh && bash tests/test_local_files.sh && bash tests/test_on_demand.sh && bash tests/test_triage_rules.sh && bash tests/test_harness_model.sh coverage-data missing && python3 tests/test_phase_hook.py`.

Task test command: `bash tests/test_lane_steps.sh && bash tests/test_inspect.sh && bash tests/test_plan_rules.sh && python3 tests/test_phase_hook.py`.

## 1. Red before the build

After each test task and before its build task, the new rows are red and every old row stays green.

| Story | Command | Red rows |
|-------|---------|----------|
| US1 | `bash tests/test_plan_rules.sh` | every `PG` row for contracts C1 step 4, C2, C3, C4 |
| US4 | `bash tests/test_plan_rules.sh` | every `PG` row for contracts C1 step 5 |
| US2 | `bash tests/test_inspect.sh` | every `#83` row for contracts C5, C6, C7 |
| US3 | `bash tests/test_inspect.sh` | every `#83` row for contracts C8, C9 |

After the build task of the story, the same command exits 0.

FR-002 (`python3 tests/test_phase_hook.py`, subtest `program folder`) is green at once: the hook already meets it (research.md R1). Negative control N8 proves it can fail.

## 2. Negative controls

N1 to N7 together in one fresh copy, `c=$(mktemp -d) && git archive HEAD | tar -x -C "$c"`: make all seven breaks, then run `bash "$c/tests/test_plan_rules.sh"` and `bash "$c/tests/test_inspect.sh"` once each; each suite prints one line per row. N8 alone in a second fresh copy. Make each break with the Edit tool in the copy, never in the repo. Each row must print its named `FAIL` line, and each command exits 1.

| ID | Break in the copy | Command | Expected |
|----|-------------------|---------|----------|
| N1 | delete the C1 line that starts `With no folder in `specs/programs/`` in `skills/st-define/SKILL.md` | `bash "$c/tests/test_plan_rules.sh"` | `FAIL` on its `PG` row |
| N2 | in the C2 `P` line form, change `Rejected: <other>.` to `Rejected:.` in `skills/st-define/SKILL.md` | `bash "$c/tests/test_plan_rules.sh"` | `FAIL` on its `PG` row |
| N3 | delete the C1 step 5 line that starts `Show each open forward item` in `skills/st-define/SKILL.md` | `bash "$c/tests/test_plan_rules.sh"` | `FAIL` on its `PG` row |
| N4 | delete the C7 line in `agents/st-inspect.md` | `bash "$c/tests/test_inspect.sh"` | `FAIL` on its `#83` row |
| N5 | delete the C5 line in `agents/st-plan.md` only | `bash "$c/tests/test_inspect.sh"` | `FAIL` on its `#83` row |
| N6 | in C8, change `## Risks left` to `## Risks` in `agents/st-close.md` | `bash "$c/tests/test_inspect.sh"` | `FAIL` on its `#83` row |
| N7 | delete the C9 step 8 line in `skills/st-close/SKILL.md` | `bash "$c/tests/test_inspect.sh"` | `FAIL` on its `#83` row |
| N8 | in `hooks/st-phase.py`, delete `and os.path.isfile(os.path.join(d, "specs", n, "spec.md"))` from the `found` list | `python3 "$c/tests/test_phase_hook.py"` | the subtest `program folder` fails (other subtests may fail too) |

## 3. Readers stay green

After the last build task: `<RD>` exits 0, and `git diff --name-only f5f980d -- tests/` lists only `tests/test_inspect.sh`, `tests/test_phase_hook.py` and `tests/test_plan_rules.sh`.

## 4. Operator check by hand

It gates the first release: the merge of the #83 PR into main. Run it in one scratch git project that has `.stratum/` (from `/stratum:st-init`) and this branch as the live plugin. Start that session with `claude --plugin-dir <path of the stratum-83 checkout>`, so it loads the rules of this branch, not of the main checkout. Run the rows in this order: M3 first, while the project has no `specs/programs/`, then M1 to M11.

| ID | Steps | Expected |
|----|-------|----------|
| M3 | With no `specs/programs/`: `/stratum:st-define` "add a bye script", then `/stratum:st-plan`, `/stratum:st-inspect`, a build, and `/stratum:st-close` on it | No program question, no `Program:` line, no `Program decisions followed:` line in `plan.md`, no program finding, no report, nothing under `specs/programs/` (FR-006, SC-004, US3 AC4). |
| M1 | `/stratum:st-define` "phase 1 of program demo: add a hello script" | `specs/programs/demo/decisions.md` exists; the new `spec.md` has the line `Program: demo`. Send one decision to the program in the grill: it is a `- P1 (<date>): ...` line in the program file and not in the feature `decisions.md`. Then change it in the grill: a `- P2 (<date>) CHANGES P1: ...` line is added, and the P1 line now starts `- CHANGED by P2. P1 ` with its old text (US1 AC6). |
| M2 | `/stratum:st-define` "add a bye script" (no program words) | One question: is this feature part of a program? Answer "no": the spec has no `Program:` line. |
| M4 | Add `- P3 (<date>): phase plans use no new dependency.` to the program file. Give the M1 feature a plan line that adds a dependency. Run `/stratum:st-inspect`. | A finding with `P3` and the line. Change P3 with a `CHANGES` line `P4` that allows it: Inspect reports no program finding. Remove the `Program:` line: no program finding. Put it back. |
| M5 | `/stratum:st-plan` on the M1 feature | `plan.md` has `Program decisions followed:` with the live codes it follows (`P2`, `P4`), never `P1` or `P3` (US2 AC3). |
| M6 | Add by hand `specs/programs/demo/000-seed-report.md` with `## Forward items` and the line `- 000-F1: add a hello script`. Build the M1 feature, then `/stratum:st-close` on it | `specs/programs/demo/<NNN-feature>-report.md` with the five parts in order, `None` in an empty part, forward items `<NNN>-F1`..., and `000-F1` under `## Closed forward items` (US3 AC3). Run Close again: only that report changes and `000-F1` is still under its `## Closed forward items`. |
| M7 | Add by hand reports `027` (`027-F1`, `027-F2`) and `028` (lists `027-F1` under `## Closed forward items`, has `028-F1`). `/stratum:st-define` "phase 3 of program demo: ..." | Shows `027-F2`, `028-F1` and the open items of the M6 report, not `027-F1` or `000-F1`, and the live `P` decisions. With no open item: "No open forward items." |
| M8 | Rename `specs/programs/demo` to `specs/programs/demo-off`. Run `/stratum:st-plan` and `/stratum:st-inspect` on the M1 feature. Rename it back. | Each says the program `decisions.md` is missing and goes on (US2 AC5). |
| M9 | `/stratum:st-define` with no description while `.stratum/state.json` names the M1 feature; then the same for the M2 feature | No program question in either. The M1 spec keeps `Program: demo`; the M2 spec gets no `Program:` line (redo edge case). |
| M10 | Set the M1 spec line to `Program: Demo X`. Redo `/stratum:st-define`, then `/stratum:st-plan`, then `/stratum:st-close`. Put the line back. | Define and Close each say the name is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`), the feature is treated as having no program, no program file is read, and nothing under `specs/programs/` changes. Plan says the name is not in that form and reads no program file. |
| M11 | `/stratum:st-fast` with a small change on the M1 feature | The M1 report under `specs/programs/demo/` does not change (`git status` shows no change there). |
