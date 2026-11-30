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

N1 to N7 together in one fresh copy, `c=$(mktemp -d) && cp -r . "$c"`: make all seven breaks, then run `bash "$c/tests/test_plan_rules.sh"` and `bash "$c/tests/test_inspect.sh"` once each; each suite prints one line per row. N8 alone in a second fresh copy. Make each break with the Edit tool in the copy, never in the repo. Each row must print its named `FAIL` line, and each command exits 1.

| ID | Break in the copy | Command | Expected |
|----|-------------------|---------|----------|
| N1 | delete the C1 line that starts `With no `specs/programs/` folder` in `skills/st-define/SKILL.md` | `bash "$c/tests/test_plan_rules.sh"` | `FAIL` on its `PG` row |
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

It gates the first release: the merge of the #83 PR into main. Run it in a scratch git project that has `.stratum/` (from `/stratum:st-init`) and this branch as the live plugin.

| ID | Steps | Expected |
|----|-------|----------|
| M1 | `/stratum:st-define` "phase 1 of program demo: add a hello script" | `specs/programs/demo/decisions.md` exists; the new `spec.md` has the line `Program: demo`. Send one decision to the program in the grill: it is a `- P1 (<date>): ...` line in the program file and not in the feature `decisions.md`. |
| M2 | `/stratum:st-define` "add a bye script" (no program words) | One question: is this feature part of a program? Answer "no": the spec has no `Program:` line. |
| M3 | In a project with no `specs/programs/`, `/stratum:st-define` "add a bye script" | No program question, no `Program:` line, no new folder under `specs/programs/`. |
| M4 | Add `- P2 (<date>): phase plans use no new dependency.` to the program file. Give the M1 feature a plan line that adds a dependency. Run `/stratum:st-inspect`. | A finding with `P2` and the line. Change P2 with a `CHANGES` line that allows it: Inspect reports no program finding. Remove the `Program:` line: no program finding. |
| M5 | `/stratum:st-plan` on the M1 feature | `plan.md` has `Program decisions followed:` with the live codes it follows. |
| M6 | `/stratum:st-close` on the M1 feature | `specs/programs/demo/<NNN-feature>-report.md` with the five parts in order, `None` in an empty part, forward items `<NNN>-F1`... Run Close again: only that report changes. |
| M7 | Reports `027` (`027-F1`, `027-F2`) and `028` (lists `027-F1` under `## Closed forward items`, has `028-F1`). `/stratum:st-define` "phase 3 of program demo: ..." | Shows `027-F2` and `028-F1`, not `027-F1`, and the live `P` decisions. With no open item: "No open forward items." |
