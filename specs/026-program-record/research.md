# Research: program record

No `research/` folder and no st-research file for this feature. The facts below come from the code at commit `f5f980d`.

## Decisions

### R1. FR-002 needs no hook change

- Decision: keep `hooks/st-phase.py` as it is.
- Rationale: the hook takes a new folder as the feature only when `specs/<folder>/spec.md` exists (`hooks/st-phase.py:138-139`), and `folders()` scans one level (`hooks/st-phase.py:62-66`). The name check `SPEC` (`hooks/st-phase.py:21`) is `[A-Za-z0-9._-]+`, so `programs` passes it: the `spec.md` check is the only guard. Probe in a scratch project with `define_before: ["025-old"]`: (a) `specs/programs/demo/decisions.md` alone: state unchanged; (b) plus `specs/026-new/spec.md`: `feature_directory` is `specs/026-new`, although `programs` sorts after it; (c) negative control, `specs/programs/spec.md` added: `feature_directory` becomes `specs/programs`. D68 says the hook "finds features by `specs/NNN-name`"; that is not how it works, but the result holds.
- Alternatives considered: add `programs` to an ignore list in the hook. Rejected: no case needs it while `specs/programs/` never holds a `spec.md`.

### R2. The rule text goes into the existing skills and agents

- Decision: Define rules in `skills/st-define/SKILL.md`; Plan and Inspect rules in `agents/st-plan.md` and `agents/st-inspect.md`; Close rules in `agents/st-close.md` and `skills/st-close/SKILL.md`.
- Rationale: the agents read `spec.md` already, and the Define orchestrator runs the grill. `skills/st-grill/SKILL.md` is vendored (`tests/test_harness_model.sh:128`), so the program grill rule goes into st-define, as feature 021 did for its research rule.
- Alternatives considered: a script that lists open forward items. Rejected: an agent reads two or three small files; no script needed (ponytail).

### R3. Where the plan cites `P` codes

- Decision: one line `Program decisions followed: <P codes>` under `## Constitution Check` of plan.md.
- Rationale: the plan template has that section for rule checks (`templates/plan.md`), and one fixed line is easy for Inspect to read.
- Alternatives considered: a new plan section. Rejected: a template change for one line.

### R4. The form of a changed decision

- Decision: `- CHANGED by P<n>. P<m> (<date>): <old text>`.
- Rationale: the spec puts `CHANGED by P<n>` at the start of the line and defines "live" as a line that does not start with it. Feature decision files put it after the code (`- D10 (Q9): CHANGED by D18`), so the program form differs on purpose and the rule text names it exactly.
- Alternatives considered: the feature form. Rejected: it goes against the spec's "at its start".

### R5. Where the new checks live

- Decision: Define rows (US1, US4) in `tests/test_plan_rules.sh`; Plan, Inspect and Close rows (US2, US3) in `tests/test_inspect.sh`.
- Rationale: both files have a generic row form (`id|file|phrase` and `name<TAB>target<TAB>phrase`) that takes any file. `tests/test_lane_steps.sh` labels every row `FR-027 ...`, which would name the wrong feature. Two test files give two story tracks with no shared file.
- Alternatives considered: one new test file. Rejected: it must join the test command, and the two files fit.

### R6. Tests that read the touched files

- Decision: each build task runs every test that reads its file by path or by a glob: `tests/test_plan_rules.sh`, `tests/test_inspect.sh`, `tests/test_lane_steps.sh`, `tests/test_research.sh`, `tests/test_state.sh`, `tests/test_shortcuts.sh`, `tests/test_test_scope.sh`, `tests/test_worker_rules.sh`, `tests/test_local_files.sh`, `tests/test_on_demand.sh`, `tests/test_triage_rules.sh`, `tests/test_harness_model.sh coverage-data missing`. All pass at `f5f980d`.
- Rationale: `tests/test_local_files.sh:7` needs every `.stratum/<file>` name in skills and agents to have a DESIGN.md row (the new text names only `.stratum/state.json`, which has one). `tests/test_test_scope.sh:13` fails on the words "full suite" in any skill or agent. `tests/test_on_demand.sh:54` fails on a skill line in the form `` `st-x` (`stratum: ``. `tests/test_worker_rules.sh:215` fails on some "says" phrases. The new text has none of these.
- Alternatives considered: run only the three command tests. Rejected: a glob reader would go red unseen.

### R8. The FR-002 guard test (D1, user: A)

- Decision: a subtest `program folder` in `test_feature_directory_on_define` of `tests/test_phase_hook.py`. Case 1: `specs/programs/demo/decisions.md` alone, phase `define`, `define_before` set: the state file does not change. Case 2: the same plus `specs/017-w/spec.md`: `feature_directory` is `specs/017-w`. The task test command gains `python3 tests/test_phase_hook.py`.
- Rationale: a phrase row cannot fail on hook behavior. The subtest goes red when the `spec.md` check at `hooks/st-phase.py:139` goes (R1 probe c).
- Alternatives considered: no new test, cite the `folder without spec.md` subtest (`tests/test_phase_hook.py:683`). Rejected by the user.

### R9. Grill research and program decisions (D2, user: A)

- Decision: `skills/st-research/SKILL.md` does not change.
- Rationale: step 5 of that skill ignores only the feature's `<folder>/decisions.md`. A `P` line that Define writes to `specs/programs/<name>/decisions.md` while background research runs shows as a research finding at step 7. This is a known effect: the user sees one finding they caused, and a research agent that writes the program file stays seen.
- Alternatives considered: add the program file to the exclude pathspecs of step 5. Rejected by the user: it widens scope into `tests/test_research.sh` and hides a write to a committed decision file.

### R7. Docs stay as they are

- Decision: no change to `README.md`, `DESIGN.md` or `docs/harness/`.
- Rationale: the spec does not ask for it, and `tests/test_harness_model.sh` `coverage-data` covers only `.stratum/` names and the feature files list (`tests/test_harness_model.sh:126`, `:219-220`), so no check needs `specs/programs/`.
- Alternatives considered: a README line on how to start a program. Left for the user to ask.
