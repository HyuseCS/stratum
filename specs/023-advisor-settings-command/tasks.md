---

description: "Task list for the advisor settings command"
---

# Tasks: advisor settings command

**Input**: Design documents from `specs/023-advisor-settings-command/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: Test first. Every FR has a failing row in `tests/test_advisor_config.sh` (T001) before the task that builds it.

**Organization**: The four stories share one script and one test file, so they are built together. US4 must ship with US1: without it, a first `advisor effort high` would write a file with no `mode`, which means `auto` and can send code to OpenAI.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: Can run in parallel: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[lock]**: Test that cannot run at the same time as another; it runs through the test lock
- **[screen: <mode>]**: New screen; Build sends it to the Design lane in that mode
- **[Story]**: Which user story this task belongs to (US1 to US4)
- A task with an operator check as a gate names its action (the build or the first release); quickstart.md carries the same gate

No task is `[lock]`: every test uses its own `mktemp -d` folder. No task is `[screen]`: the feature has no page or view.

The feature test command (the brief's list, the new test, and every test named in a task's Test line): `bash tests/test_advisor_config.sh && bash tests/test_model_files.sh && bash tests/test_advisor.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_update_rules.sh && bash tests/test_inspect.sh && python3 tests/test_model_hook.py && python3 tests/test_phase_hook.py && bash tests/test_update_items.sh && bash tests/test_design_lane.sh && bash tests/test_st_update.sh && bash tests/test_risk_rules.sh && bash tests/test_advisor_rules.sh && bash tests/test_research.sh && bash tests/test_triage_rules.sh && bash tests/test_no_frontend_design.sh && bash tests/test_worker_rules.sh && bash tests/test_harness_model.sh`.

---

## Phase 1: User Stories 1 to 4 - failing tests (Priority: P1 and P2) 🎯 MVP

**Goal**: Every row of the feature, red before any build.

**Independent Test**: `bash tests/test_advisor_config.sh` fails in the groups `script`, `parity`, `skill`, `init` and `readme`, and passes again after T002 to T005.

- [ ] T001 [P] [US1] [US2] [US3] [US4] Write `tests/test_advisor_config.sh`, with the header of `tests/test_lane_steps.sh:1-5` (`root="${ST_ROOT:-...}"`, `check`), a `mktemp -d` folder removed on exit, `GIT_CONFIG_GLOBAL=/dev/null`, `HOME` and `XDG_CONFIG_HOME` set to empty folders in it, and group names as arguments (`script parity skill init readme`; no argument runs all, as `tests/test_harness_model.sh:10`). Fixture: a git repo with one commit and an untracked `.stratum/` folder, and a linked worktree made with `git worktree add`; a helper runs `bash "$root/scripts/st-advisor-config.sh" "$@"` from a given folder and keeps the output, the exit code and the sha256 of the advisor file before and after. Rows follow contracts/advisor-config-cli.md. Group `script`: (US1-1) `{"mode": "codex"}` and `model gpt-5 effort high`: exit 0, the file is exactly `{"mode": "codex", "model": "gpt-5", "effort": "high"}` and a newline, the reply has `mode codex, Codex model gpt-5, Codex effort high`; (US1-2) `effort low` changes only `effort`; (US1-3) `model default` removes only `model`; (US1-4) `default` removes `model` and `effort` and keeps `mode`; (US1-5, FR-012, FR-011) each change in the main checkout prints `An open Codex tab keeps its old values until you close it.` and `Commit .stratum/advisor.json to share it.`; (R-write) with an existing file and `.stratum/` at mode 555, `effort low`: exit 1, `refused: cannot write`, the bytes the same, mode 755 again after the row; skip the row when `id -u` is 0; (US1-6, FR-011) HEAD is the same, and `git status --porcelain --untracked-files=all` before and after differs only in the `.stratum/advisor.json` line; (FR-013) the temp `HOME` is still empty after every row; (FR-007) a file with `mode` and `model` and `effort high` keeps `mode` and `model`; (US2-1, FR-005) `model -x` and `mode codex model -x effort high`: exit 1, one `refused: model "-x" does not match` line, the bytes the same; (US2-2) `effort High`: the same with `refused: effort "High"`; (US2-3) `mode Auto` and `mode on`: `is not auto, codex, both or off`; (US2-4, FR-006) the files `not json`, `[]`, `{"mode": "codex", "x": "y"}`, `{"mode": 1}` and `{"effort": "High"}` with `effort low`: exit 1, a `fails the advisor rules: <why>` line with the why of contracts/advisor-config-cli.md R-file, the bytes the same; (US2-5, FR-004) `gpt-5`, `gpt-5 effort high` and `codex high`: exit 3, `ask: which key is "gpt-5" for: model, effort or mode? Nothing changed.` (`"codex"` for the last) and the `forms:` line, the bytes the same; (edge, unknown key word) `temperature 1` and `modle gpt-5`: exit 3, the ask line for `"temperature"` and `"modle"` and the `forms:` line, the bytes the same; (edge) `model a model b`, `model default model x`, `default model x`, `mode default` and `model`: exit 1, a `forms:` line, the bytes the same; (FR-005) a model with a newline (`$'gpt-5\n'`) is refused on one line; (no change) `{"mode": "codex", "effort": "high"}` with no newline and `effort high`: `Nothing changed.`, the bytes the same; (FR-008, FR-011) in the worktree with its own file, that file changes, the main checkout's bytes stay, and the reply says `Commit .stratum/advisor.json to share it.`; in the worktree with no file, the main checkout's file changes and the reply says `Commit <main>/.stratum/advisor.json in the main checkout to share it.`; with no file in either, `mode off model gpt-5` run in the worktree makes the main checkout's file, with the same main-checkout commit line; (US3-1, FR-010) no words on `{"mode": "codex"}`: exit 0, `Codex model default (Codex's own), Codex effort default (Codex's own)`, the bytes the same; no words on `{}`: `mode auto (no mode key)`; (US3-2) no words and no file: `advisor: mode not set, so the advisor is off.` and no file made; no words on a bad file: R-file, exit 1; (US4-1, FR-009) no file and `effort high`: exit 3, `ask: no advisor.json yet.`, no file made; then `mode off effort high`: the file is `{"mode": "off", "effort": "high"}`; (US4-2) no file and `mode off model gpt-5`: exit 0, both keys, no ask; (edge) no file and `default`: exit 0, `Nothing changed.`, no file made; no file and `effort High`: the value refusal comes before the ask. Group `parity` (SC-002), in a repo whose `.stratum/state.json` is `{"risk": "none"}`, with `HERDR_ENV` and `HERDR_WORKSPACE_ID` unset, `<dir>` a folder that holds a `spec.md`, `<file>` any readable file, and `bash "$root/scripts/st-advisor.sh" decisions <dir> <file>` (research.md R3): each parity row checks two verdicts, each against its expected value, and then compares them: the writer verdict (the script accepts, exit 0 and the file written, or refuses, exit 1 and no file) and the reader verdict (`st-advisor.sh` prints no `BLOCKED`, or prints `BLOCKED: bad advisor.json`); a row passes only when both verdicts are the expected ones and the compare gives `same`. For each good model `gpt-5`, `o3`, `a`, `a_b`, `gpt-6.2-astra`, `org/model:tag-1` and a 64-character model, each good effort `low`, `xhigh`, `max` and 16 `a`, each mode `auto`, `codex`, `both`, `off`: the script writes it (with `mode off` for the model and effort rows) and `st-advisor.sh` prints no `BLOCKED`; for each bad model `-x`, `.a`, `_a`, `a b`, a 65-character model, the empty string and `$'gpt-5\n'`, each bad effort `High`, `hi1`, `x-high`, 17 `a` and the empty string, each bad mode `Auto`, `on` and the empty string: the script refuses it (exit 1, no file), and the same value written by hand into the file makes `st-advisor.sh` print `BLOCKED: bad advisor.json`; each bad file of US2-4: both refuse it. Every parity row goes through one compare function that takes the writer's verdict (accept or refuse) and the reader's verdict (no `BLOCKED` or `BLOCKED`) and reports `same` or `mismatch`. Negative control, automated: pass that function one known disagreeing pair (writer accepts, reader blocks) and one (writer refuses, reader accepts); each row passes only when the function reports `mismatch`. No copy of the script is made. Group `skill`: the K1, K2 and K3 rows of contracts/skill-and-docs.md in `skills/st-model/SKILL.md` (the K2 route line before the line `1. Unknown agent` and the K3 heading after the line that starts `6. `, by line number), and (FR-015) no `advisor` word in `skills/st-status/SKILL.md`. Group `init`: D1 (the new sentence in step 11, and no `edit the file` from `11. ` to `12. `). Group `readme`: D2, D3 and D4. Also add the line `bash tests/test_advisor_config.sh` after `bash tests/test_advisor.sh` in the Tests block of `README.md` (D4), so the "README tests" row of `tests/test_inspect.sh` stays green. Owns: `tests/test_advisor_config.sh`, `README.md`. Test: bash tests/test_advisor_config.sh must exit 1: every row that runs `scripts/st-advisor-config.sh` and every row that greps text not yet written (K1 to K3, D1 to D3) is red; rows that need neither may be green before the build (the FR-015 row, the D4 row, the parity negative control, the empty-`HOME` and same-HEAD checks when the script is missing); bash tests/test_inspect.sh.

---

## Phase 2: User Stories 1 to 4 - script and skill (Priority: P1 and P2)

**Goal**: The command works: the script and the skill section, side by side.

**Independent Test**: `bash tests/test_advisor_config.sh script parity skill`.

- [ ] T002 [P] [US1] [US2] [US3] [US4] Build `scripts/st-advisor-config.sh` as contracts/advisor-config-cli.md says: `#!/usr/bin/env bash`, the file rule of `scripts/st-advisor.sh:130` and `:136-137`, and one `python3 -I` heredoc that reads the words, checks the values (mode one of `auto`, `codex`, `both`, `off`; model `[A-Za-z0-9][A-Za-z0-9._:/-]{0,63}`; effort `[a-z]{1,16}`; Python `re.fullmatch`), checks the existing file with the expression of `scripts/st-advisor.sh:142-150` copied word for word (keys a subset of `mode`, `model`, `effort`, all strings), applies the change, runs the same expression on the result, and writes `json.dumps(result) + "\n"` through a temp file in the same folder and `os.replace`. Exit 0, 1 or 3 with the exact lines of the contract. Add one `ponytail:` line: the rule is copied from `st-advisor.sh`, the parity test guards it, move it into one shared file the next time it changes. Add no other comment. It is run with `bash`, as `st-advisor.sh` is, so no mode change. By hand, once, show three negative controls go red and undo them: skip the existing-file check (the US2-4 rows), write before the value check (the mixed `mode codex model -x effort high` row), drop the A-mode exit (the US4-1 row). `bash tests/test_harness_model.sh` is red from this task until T006 (the new script has no element yet). Owns: `scripts/st-advisor-config.sh`. Test: bash tests/test_advisor_config.sh script parity; bash tests/test_advisor.sh.
- [ ] T003 [P] [US1] [US2] [US3] [US4] Write the `advisor` target in `skills/st-model/SKILL.md`: the K1 `description:` text on its one line, the K2 route line before step 1, and the K3 section at the end of the file, word for word from contracts/skill-and-docs.md. Keep steps 1 to 6, the agent list and the value table as they are (FR-016). Owns: `skills/st-model/SKILL.md`. Test: bash tests/test_advisor_config.sh skill; bash tests/test_model_files.sh; python3 tests/test_model_hook.py; bash tests/test_inspect.sh.

**Checkpoint**: `bash tests/test_advisor_config.sh script parity skill` passes (the `init` and `readme` groups stay red until Phase 3). T007 runs the full quickstart once.

---

## Phase 3: Polish & Cross-Cutting Concerns

**Goal**: The docs name the command (FR-014), and the harness model names the script.

- [ ] T004 [P] In `skills/st-init/SKILL.md` step 11, replace `Say how to change it later: edit the file.` with the D1 sentence of contracts/skill-and-docs.md. Change no other word of step 11. Owns: `skills/st-init/SKILL.md`. Test: bash tests/test_advisor_config.sh init; bash tests/test_on_demand.sh; bash tests/test_lane_steps.sh; bash tests/test_update_rules.sh; bash tests/test_update_items.sh; bash tests/test_model_files.sh; bash tests/test_design_lane.sh; bash tests/test_inspect.sh; bash tests/test_st_update.sh.
- [ ] T005 [P] Write D2 and D3 in `README.md`, word for word from contracts/skill-and-docs.md. Change no other line. Owns: `README.md`. Test: bash tests/test_advisor_config.sh readme; bash tests/test_inspect.sh; python3 tests/test_model_hook.py; python3 tests/test_phase_hook.py; bash tests/test_on_demand.sh; bash tests/test_lane_steps.sh; bash tests/test_risk_rules.sh; bash tests/test_advisor_rules.sh; bash tests/test_update_rules.sh; bash tests/test_research.sh; bash tests/test_triage_rules.sh; bash tests/test_no_frontend_design.sh; bash tests/test_worker_rules.sh; bash tests/test_harness_model.sh readme.
- [ ] T006 [P] Add the harness model and atlas entries of plan.md D-4, with no backticks in any label or summary: the element `st-advisor-config-sh = script 'st-advisor-config.sh'` (summary at most 200 characters and 2 sentences, `path 'scripts/st-advisor-config.sh'`) after `st-advisor-sh`, and the links `scripts.st-advisor-config-sh -[reads]-> stratum.advisor-json 'mode, model and effort, from the worktree or the main checkout'` and `scripts.st-advisor-config-sh -[writes]-> stratum.advisor-json 'mode, model and effort that pass the advisor rules'`, in `docs/harness/model/scripts.c4`; the link `skills.st-model -[runs]-> scripts.st-advisor-config-sh 'advisor and its key words'` and a `st-model` summary that also names `.stratum/advisor.json` in `docs/harness/model/skills-tools.c4`; `<code>scripts.st-advisor-config-sh</code>` in the LikeC4 ids of structure `X` and one sentence on the script in its `how` in `docs/harness/atlas/data.mjs:156`. Then make `docs/harness/README.md` again with `npx -y likec4@1.60.0 export markdown docs/harness` (needs the network), and `docs/harness/atlas/atlas.html` and `docs/harness/atlas/SYSTEM.md` with the build line of `README.md:217`. Needs T002 (the `missing` check wants the path to exist). Owns: `docs/harness/model/scripts.c4`, `docs/harness/model/skills-tools.c4`, `docs/harness/README.md`, `docs/harness/atlas/data.mjs`, `docs/harness/atlas/atlas.html`, `docs/harness/atlas/SYSTEM.md`. Test: bash tests/test_harness_model.sh.
- [ ] T007 Run quickstart.md sections 2 and 3, then the live check of section 4, and write the results of section 4 in the PR. Test: operator check, quickstart.md section 4; gates the first release (the merge of the `stratum-121` PR).

---

## Dependencies & Execution Order

### Phase Dependencies

- Phase 1 (T001) first: every build needs its red rows.
- Phase 2 (T002, T003) after T001.
- Phase 3 (T004, T005, T006) after Phase 2. T006 needs T002. T004 and T005 need only T001, but they go after Phase 2 so the docs never name a command that does not exist.
- T007 last.

### User Story Dependencies

- US1, US2, US3 and US4 share `scripts/st-advisor-config.sh`, `skills/st-model/SKILL.md` and `tests/test_advisor_config.sh`. No two stories share no files, so no story runs on its own.
- US4 must ship with US1 (the `mode` guard, plan.md Security notes).

### Within Each Phase

- Phase 2: T002 and T003 run at the same time (different files, both need only T001).
- Phase 3: T004, T005 and T006 run at the same time (different files).

### Parallel Opportunities

| Phase | Together | Owns |
|-------|----------|------|
| 2 | T002, T003 | `scripts/st-advisor-config.sh` / `skills/st-model/SKILL.md` |
| 3 | T004, T005, T006 | `skills/st-init/SKILL.md` / `README.md` / `docs/harness/model/scripts.c4`, `docs/harness/model/skills-tools.c4`, `docs/harness/README.md`, `docs/harness/atlas/data.mjs`, `docs/harness/atlas/atlas.html`, `docs/harness/atlas/SYSTEM.md` |

## Parallel Example: Phase 3

```text
T004 skills/st-init/SKILL.md         bash tests/test_advisor_config.sh init; ...
T005 README.md                       bash tests/test_advisor_config.sh readme; ...
T006 docs/harness/...                bash tests/test_harness_model.sh
```

## Implementation Strategy

### MVP First

T001 to T003: the command sets, refuses, shows and asks the mode. That covers US1 to US4 and SC-001 to SC-004. Stop and run `bash tests/test_advisor_config.sh script parity skill`.

### Incremental Delivery

Phase 3 adds the docs and the harness model. T007 is the gate before the merge.

## Notes

- T001 adds the README Tests line early, so `tests/test_inspect.sh` stays green while the new test file exists. T005 owns the other README lines.
- No change to `scripts/st-advisor.sh`, `skills/st-status/SKILL.md`, `skills/st-advisor/SKILL.md` or `DESIGN.md`.
