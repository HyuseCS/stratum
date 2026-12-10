# Implementation Plan: Align harness rules

**Branch**: `stratum-139` (feature `029-align-harness-rules`) | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/029-align-harness-rules/spec.md`. Decisions D111 to D117 are in [decisions.md](decisions.md).

## Summary

Five places where two harness files give different rules are made to agree: test tasks are required (procedure, template), the Full lane has four gates (README), st-init "no" writes no `models.json`, the Quick lane sets `done` only after its check and commit pass, both st-pr paths use one CI rule, and a standalone `/stratum:st-design` gets the `[Design lane]` label, a Design gate line in st-status and a clearer preflight stop message. Details and reasons: [research.md](research.md).

## Technical Context

**Language/Version**: Markdown skill and agent files; Python 3.14 (`hooks/st-phase.py`); JavaScript ES modules on Node 24 (`workflows/pr.js`); Bash 5.3 tests.

**Primary Dependencies**: none new. `gh` 2.106.1 (`gh pr checks --json name,bucket,link`, `gh pr ready`), unchanged calls.

**Storage**: `.stratum/state.json` (new `design` value for `phase` and `lane`), `.stratum/models.json` (no longer written on "no"). See [data-model.md](data-model.md).

**Testing**: `tests/*.sh`, `tests/*.py`, `tests/*.mjs`. Each task runs only the tests that read its files. `tests/test_pin_unique.sh` checks every new pin.

**Target Platform**: Claude Code plugin, Linux and macOS.

**Project Type**: Claude Code plugin (the harness itself).

**Performance Goals**: N/A.

**Constraints**: no change to the YAML frontmatter of `agents/st-close.md`, `skills/st-design/SKILL.md`, `skills/st-fast/SKILL.md`, `skills/st-init/SKILL.md`, `skills/st-model/SKILL.md` and `skills/st-status/SKILL.md` (another worker owns it). Body edits only. No version bump. The full test suite stays green.

**Scale/Scope**: 14 product files, 10 harness doc files (D1), 10 test files, 25 tasks. The review fix (c955823) adds two product files and two test files, see its section.

## Constitution Check

`.stratum/constitution.md` does not exist (base repo, no constitution by choice). No `apps/` folder, so no ordinance applies. The spec has no `Program:` line, so no program file is read.

Lessons in `.stratum/lessons.md` that apply:

- L3: the st-init step 4 rows search step 4's range only (`sed -n "/^4\. /,/^5\. /p"`), as the existing step 4 rows do.
- L10: only `skills/st-quick/SKILL.md` starts the st-quick agent. `/st` Quick runs that skill (`skills/st/SKILL.md:45`). Both are named.
- L17: each `grep -qF` pin holds one line of text.

Gate: pass. Re-checked after design: pass.

## Project Structure

### Documentation (this feature)

```text
specs/029-align-harness-rules/
├── spec.md, decisions.md, checklists/   (Define)
├── plan.md
├── research.md
├── data-model.md
├── contracts/interfaces.md
├── quickstart.md
└── tasks.md
```

### Source Code (repository root)

```text
procedures/tasks.md             FR-001
templates/tasks.md              FR-001
README.md                       FR-002, FR-003 docs, FR-005 docs, FR-006, FR-008 docs
DESIGN.md                       FR-003 docs, FR-005 docs, FR-008 docs
skills/st-init/SKILL.md         FR-003 (body only)
agents/st-quick.md              FR-005
skills/st-quick/SKILL.md        FR-005
skills/st-pr/SKILL.md           FR-006, FR-007
workflows/pr.js                 FR-006
hooks/st-phase.py               FR-008
skills/st-status/SKILL.md       FR-009 (body only)
skills/st-design/SKILL.md       FR-010 (body only)
scripts/st-update.sh            review fix (c955823)
skills/st-update/SKILL.md       review fix (c955823)
docs/harness/atlas/data.mjs, atlas.html, SYSTEM.md            D1 (E16)
docs/harness/model/agents.c4, data.c4, hooks.c4, skills-core.c4, skills-tools.c4,
docs/harness/views/3-quick.c4, docs/harness/README.md         D1 (E17)

tests/test_plan_rules.sh        FR-001
tests/test_inspect.sh           FR-002, FR-006 (README rows)
tests/test_model_files.sh       FR-003, FR-004
tests/test_phase_hook.py        FR-005, FR-008
tests/test_pr_skill.sh          FR-006, FR-007
tests/test_pr_workflow.mjs      FR-006
tests/test_test_scope.sh        FR-006
tests/test_design_lane.sh       FR-009, FR-010
tests/test_st_update.sh         review fix (c955823)
tests/test_update_rules.sh      review fix (c955823)
```

**Structure Decision**: edit files in place. No new product file. `atlas.html`, `SYSTEM.md` and `docs/harness/README.md` are generated: only their build commands write them. FR-004 needs no product edit: the README agent table already matches all 17 agent files, so its test is a guard.

## Edits

Each edit is the exact text the build task writes. Line numbers are at base 83c042f.

### E1. `procedures/tasks.md` (FR-001)

- Line 41: `tests (if requested), implementation tasks` becomes `tests, implementation tasks`.
- Line 67 becomes: `**Tests are REQUIRED**: every FR gets a test task that can fail, placed before the task that builds it.`
- Line 98 becomes: ``- ✅ CORRECT: `- [ ] T001 Create project structure per implementation plan. Test: test -d src.` ``
- Line 101 becomes: ``- ✅ CORRECT: ``- [ ] T014 [US1] Implement UserService in src/services/user_service.py. Test: pytest tests/test_user_service.py.`` `` (double backticks, like line 99).
- Line 115: `- If tests requested: Tests specific to that story` becomes `- Tests specific to that story`.
- Line 120: `- If tests requested: Each interface contract` becomes `- Each interface contract` (rest of the line kept).
- Line 138: `Tests (if requested) →` becomes `Tests →`.
- Write no "full suite" words (repo rule in `tests/test_test_scope.sh`).

### E2. `templates/tasks.md` (FR-001)

- Line 12 becomes: ``**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command.``
- Lines 86, 112, 134: `### Tests for User Story N (OPTIONAL - only if tests requested) ⚠️` becomes `### Tests for User Story N ⚠️`.
- Line 160: `Additional unit tests (if requested) in` becomes `Additional unit tests in`.
- Line 185: `Tests (if included) MUST` becomes `Tests MUST`.
- Line 205: `together (if tests requested):` becomes `together:`.
- Each line that starts with `- [ ] T` and has no `Test:` gets ` Test: [test command].` at its end (after a `.` if the line has none): lines 55, 56, 69, 72, 73, 74, 97 to 100, 120 to 122, 142, 143, 158, 159, 161, 162.

### E3. `README.md:98` (FR-002)

`**Full lane:** five phases and three gates.` becomes `**Full lane:** five phases and four gates.`

### E4. `skills/st-init/SKILL.md` step 4 (FR-003, body only)

`No: copy` + `` `<plugin root>/templates/models.json` to `.stratum/models.json`. `` becomes:
``No: write no `.stratum/models.json`; every agent keeps the model and effort of its agent file.``
Keep `No: write no `.stratum/models.json`` on one line. The "Yes" sentence then names the template file, because the deleted sentence was the only place step 4 named it, and it names the file it writes, so "it" no longer points at the plugin template:
``Yes: ask for the changes, apply them to `<plugin root>/templates/models.json` with the rules of `/stratum:st-model` (allowed values, `model default`, `effort default`, `default`), then write the result to `.stratum/models.json`.``
Keep `write the result to` on one line (pinned in T005). `tests/test_model_files.sh:27` needs `templates/models.json` in st-init.

### E5. README and DESIGN model text (FR-003 docs)

- `README.md:182-184` becomes: ``The Model column is the plugin default, and an agent keeps it unless `.stratum/models.json` changes it. `st-init` writes that file only when you ask for a change at setup; it then starts from `templates/models.json`, which runs `st-build`, `st-debug`, `st-quick`, `st-plan`, and `st-fast` on Opus with effort high, and `st-close`, `st-git`, and `st-test` on Haiku with effort xhigh. See **Model overrides** under [Built in](#built-in).``
- `README.md:317`: ```st-init` writes it from `templates/models.json`:`` becomes ``With no file, each agent keeps its default. `st-init` writes the file only when you ask for a change, starting from `templates/models.json`:``. Keep line 320 (``st-inspect` and `st-review` have no entry and keep the plugin default``, pinned by `tests/test_inspect.sh`).
- `DESIGN.md:274`: ``written by `st-init` from `templates/models.json`)`` becomes ``written by `st-init` from `templates/models.json` only when the user asks for a change)``.

### E6. `agents/st-quick.md` (FR-005)

- Delete step 4 (`4. If the edit is done and the file exists, set `phase` to `done` ...`).
- Never list: `Touch a second file (state.json in step 4 does not count).` becomes `Touch a second file.`

### E7. `skills/st-quick/SKILL.md` (FR-005)

After step 4, insert, and renumber the old step 5 to 6:
``5. After st-verify.sh passes and the commit lands, say `Phase: done` on its own line: the Stratum hook sets `phase` to `done`. If the check or the commit fails, do not say it.``

### E8. README and DESIGN Quick text (FR-005 docs)

- `README.md:349`: `, and the `st-quick` agent (Quick lane) does it at the end of its run.` becomes `, and the `st-quick` skill (Quick lane) does it after its check and commit pass.` Keep the sentence before it (pinned).
- `DESIGN.md:306`: `The `st-quick` agent does it at the end of its run.` becomes `The `st-quick` skill does it after its check and commit pass.` Keep line 305 (pinned).

### E9. `skills/st-pr/SKILL.md` (FR-006, FR-007)

- Step 1, new item 6: ``6. CI. The project has CI on pull requests when a file in `.github/workflows/` runs on `pull_request` or `pull_request_target`. Say `CI: yes` or `CI: no` in one line.``
- Workflow path step 2, after the `commits` arg: ``, and `ci`: `true` when step 1 said `CI: yes`.``
- Step 2 Facts, new bullet: ``- Tests: CI is the check. With `CI: yes`, run no tests. With `CI: no`, run the project's full test suite once from the project root, and note each command, its exit code and its pass and fail counts. A failed test is a warning at the gate.``
- Step 6.2: delete ``No CI workflow on pull requests in `.github/workflows/`: create without `--draft` and skip 3.``
- Step 6.3: the first line becomes `Update and reopen: report the checks only. Wait for checks in one background Bash call:` (review fix, see its section below). Before the code block, add: ``With `CI: no`, first look for a check, because GitHub can still report checks from an app: run the loop with `seq 6` (about 2 minutes, D2) in place of `seq 45`, and break as soon as `$out` is not empty and not `[]`. No check by then: `gh pr ready <n>`, and skip the rest of this step. A check reported: run the loop below.`` The result line after the code block becomes: ``Every check `pass` or `skipping`: `gh pr ready <n>`. Any `fail`, `cancel` or `pending`, or no checks after the wait: keep the draft. Do not fix code here.``

The review rounds changed the CI rule: see step 1.6 of `skills/st-pr/SKILL.md` (`pull_request` only, runs the tests, for the event this run causes: `opened`, `synchronize` or `reopened`). They also changed the ready rule: see step 6.3 (7 looks in the first look; ready only when every check is `pass`; any `skipping` keeps the draft, D133).

### E10. `workflows/pr.js` (FR-006)

- Add `ci` to the `args` destructuring on line 13.
- The `facts:tests` entry keeps its place (index 0) in `factJobs`: `facts[3]`, `facts.slice(5)` and the warning labels depend on it. Its prompt: the current prompt, with `Run each once` changed to `Run the project's full test suite once`, keeping `PYTHONDONTWRITEBYTECODE=1`.
- Line 61, the `parallel` map: for `facts:tests` when `ci` is true, the thunk starts no agent and returns the fixed string `CI is the check: the PR path runs no tests.` (`async () => ...`, so it is a promise like the others). Every other job, and `facts:tests` when `ci` is false or missing, calls `ask()` as now. `refute:commands` then gets that string as its `facts:tests result:`.
- With default args (no `ci`) the agent count stays 15.

### E11. `README.md:122` (FR-006)

`The full suite runs only when you ask.` becomes ``Outside `st-pr`, the full suite runs only when you ask. At `st-pr`, CI is the check: with CI on pull requests the PR path runs no tests itself, and with none it runs the full suite once.``

### E12. `hooks/st-phase.py` (FR-008)

- Line 11: `LABEL.update(fast="[Fast lane]", quick="[Quick lane]", design="[Design lane]")`.
- Line 146, the held-skill branch, runs also when the old phase is `design`, and then sets `phase` to null, so a later `st-build` or `st-worker` with no lane gets `[st-build]` or `[st-worker]`, not `[Design lane]`. Except `st-build` with a saved `feature_directory`: that start skips the branch and goes to the PHASES branch, so it gives `[Full lane | Build]`, `lane` `full`, and one out-of-order note (`BEFORE["build"]` is `inspect`). `st-worker` is not a phase, so it always takes the branch:
  `if name in HELD and (old not in LABEL or old == "design" and not (name in PHASES and state.get("feature_directory"))):` then `state.update(lane="none", skill="st-" + name, skill_session=sid)`, and `if old == "design": state["phase"] = None`. Built as written (`hooks/st-phase.py:146-150`, review fix c955823).
- Before the `elif name in PHASES` branch (line 148), a new branch: `name == "design"` and not inside Build (`old != "build"` and not `state.get("lane") == "none" and state.get("skill") and state.get("skill_session") == sid`): `state.update(phase="design", lane="design")`.
- Line 152: `elif old in ("fast", "quick"):` becomes `elif old in ("fast", "quick", "design"):`.
- Line 162: `state.get("lane") in (None, "", "none")` becomes `state.get("lane") in (None, "", "none", "design")`.
- Amended: the review rounds changed this, see `hooks/st-phase.py` and the "Inside Build" paragraph in `data-model.md` (a typed prompt or a `Lane: design` line in the turn makes st-design standalone; the few-file Quick route ends Design state).

### E13. README and DESIGN Design label (FR-008 docs)

- `README.md:346-347`: the label list becomes `` `[Full lane | Plan]`, `[Fast lane]`, `[Quick lane]` or `[Design lane]` while a lane runs``.
- `DESIGN.md:282-283` (D20, first bullet): `` When `st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close`, `st-fast`, `st-quick` or `st-full` starts`` becomes `` When `st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close`, `st-fast`, `st-quick`, `st-full` or `st-design` starts`` (the rest of the bullet kept).
- `DESIGN.md:300-301` (D20, last bullet): ``With no `feature_directory`, only `st-define`, `st-fast`, `st-quick` and `st-full` write.`` becomes ``With no `feature_directory`, only `st-define`, `st-fast`, `st-quick`, `st-full` and `st-design` write.``
- `DESIGN.md` D20, new bullet after the st-fast and st-quick bullet: ``- A standalone `st-design` start sets `phase` and `lane` to `design`. Inside Build (`phase` is `build`, or a held `st-build` or `st-worker` runs in this session) it changes nothing. `st-full` from `design` sets `phase` to null, and `st-plan` to `st-close` set `lane` to `full`. From `design` with a `feature_directory`, `st-build` sets `phase` to `build` and `lane` to `full`. A held `st-build` (no `feature_directory`) or `st-worker` started from `design` sets `phase` to null. After a finished feature (`phase` is `done`), a standalone `st-design` then `st-build` with a saved `feature_directory` gives `[Full lane | Build]`, where it gave `[st-build]` before.``
- `DESIGN.md` D21: after ``or `[Quick lane]` when `lane` is `fast` or `quick`, whatever the phase.`` add ``, or `[Design lane]` when `phase` is `design`.`` in the same sentence.

### E14. `skills/st-status/SKILL.md` step 2 (FR-009, body only)

Step 2 becomes (wrap so `you OK the build` is on one line):
``2. **Next gate:** Define → "you agree the spec"; Plan → "you answer its open decisions"; Inspect → "you OK the build"; Build → "none unless blocked"; Close → "push on your word"; Fast lane → "you OK the change plan"; Design lane → "you OK the reference screen" in the new look and custom modes, none in autonomous.``

Amended by Q32: autonomous is "you OK the commit" and custom is "you OK the screen". See D116 in `decisions.md` and FR-009.

### E15. `skills/st-design/SKILL.md` section 1 step 3 (FR-010, body only)

Step 3 becomes one line:
``3. A design file is a root `DESIGN.md` with `.impeccable/design.json` beside it. A root `DESIGN.md` or `design.md` without it is not a design file: say "`DESIGN.md` has no `.impeccable/design.json` beside it, so it is not a design file. Stratum stops here so it never writes over it, and leaves the file untouched. Move or rename it, then run /stratum:st-design again." and stop.``

## Security notes

- T015, T016 (`skills/st-pr/SKILL.md`, `workflows/pr.js`) touch an external service, GitHub. No new data leaves the machine: the PR body, push and `gh pr ready` are as today. The change adds a wait for checks and makes every new PR a draft first. With `CI: no` the PR path runs the project's own test commands on this machine. The workflow path already does that today. The `facts:tests` prompt stays read-only and treats repo text as data.
- T020 (`hooks/st-phase.py`) changes the data model of `.stratum/state.json`: a new `design` value for `phase` and `lane`. The file is local, has no personal data, and is still written in one atomic replace (`save`).
- T006 (`skills/st-init/SKILL.md`) writes fewer files. No secret or personal data is involved.
- T024 runs `npx -y likec4@1.60.0` (a package from the npm registry, pinned to one version). `tests/test_harness_model.sh` already runs it. It sends no project data.
- No task touches access rules, sign-in, secrets or minors' data.

## Edits added by D1

### E16. Atlas (D1: B)

In `docs/harness/atlas/data.mjs`:
- Line 9: `Its 13 open questions are gaps between harness files.` becomes `Its 10 open questions are gaps between harness files.`
- Line 41: `The 13 gaps of `gaps.md` are the open questions` becomes `The open gaps of `gaps.md` are the open questions` (the rest of the row kept).
- Node `S` (lines 104 to 106): delete its `cond: [ ... ]` array with Q-S1, so the node ends after `how: '...'` with ` },`.
- Node `R` (line 113): delete the Q-R1 entry. Relabel the Q-R2 entry as Q-R1 in the source, because the atlas builder numbers questions by place (built: `data.mjs:110`). `quickstart.md` checks for no `Q-R2`.
- Node `G` (lines 144 to 146): delete its `cond: [ ... ]` array with Q-G1 (inspect F10: the user chose to drop it with the other two), so the node ends after `steps: [...]` with ` },`.
- Flow `quick` (line 254): delete the hop `['C', 'S', 'phase done', { phase: 'done' }, 'yx'],` and add `['L', 'S', 'phase done', { phase: 'done' }, 'yx'],` right after the hop `['Z', 'I', 'commit', { commit: 'fix: footer typo' }, 'xy'],` (the same form as the `fast` flow, line 248).

Then rebuild `docs/harness/atlas/atlas.html` and `docs/harness/atlas/SYSTEM.md` from the repo root with the README build command:
`t=$(mktemp -d) && cp ~/.claude/skills/system-atlas/assets/build.mjs ~/.claude/skills/system-atlas/assets/template.html docs/harness/atlas/data.mjs "$t" && node "$t/build.mjs" && cp "$t/atlas.html" "$t/SYSTEM.md" docs/harness/atlas/ && rm -rf "$t"`
At base this command reproduces both files byte for byte (checked 2026-12-08).

### E17. LikeC4 model (D1: B)

- `docs/harness/model/agents.c4:70`: the st-quick summary becomes `'Makes one small text or visual edit in one file and checks it. It stops when the change needs more.'`
- `docs/harness/model/agents.c4:240`: delete `agents.st-quick -[writes]-> stratum.state-json 'phase done'`.
- `docs/harness/model/data.c4:100`: the state-json summary becomes `'The current feature, phase, lane and risk level of this checkout. st-phase.py writes it and specify.md makes it empty.'`
- `docs/harness/model/data.c4:355`: the templates-models-json summary becomes `'The preset agent model and effort file. st-init starts from it only when the user asks for a change, and /st-model copies it when .stratum/models.json is missing.'` (162 characters, 2 sentences).
- `docs/harness/model/skills-tools.c4:211`: the label `'default agent entries'` becomes `'preset entries when the user asks for a change'`.
- `docs/harness/model/skills-core.c4`: after line 121 (`skills.st-quick -[runs]-> scripts.st-verify-sh ...`), add `  skills.st-quick -[passes]-> hooks.st-phase-py 'Phase: done line'` (the form of line 115 for st-fast).
- `docs/harness/model/hooks.c4:70`: the st-phase summary becomes `'Writes state.json: phase and lane when a lane or phase skill starts (a standalone st-design too), risk, phase done, the label clear and the new spec folder. On each prompt it adds the reply label.'` (196 characters, 2 sentences: the `c_summaries` limit is 200 and 2).
- `docs/harness/views/3-quick.c4`: delete step `(6) phase done` (`agents.st-quick -> stratum.state-json`). Renumber the old steps 7 to 10 as 6 to 9. After the commit step `agents.st-git -> git '(9) commit'`, add `skills.st-quick -> hooks.st-phase-py '(10) Phase: done line after the check and the commit pass'` and `hooks.st-phase-py -> stratum.state-json '(11) phase done'`. The old steps 11 to 19 become 12 to 20. Labels other than the number stay.

- Close drift fix (st-update no longer asks the models question): in `docs/harness/model/skills-tools.c4`, delete the edge `skills.st-update -[writes]-> stratum.models-json` (line 236), and the label of `skills.st-update -[reads]-> skills.st-init` (line 234) becomes `'questions of steps 3, 7 and 11'`.

Then re-export the page from the repo root: `npx -y likec4@1.60.0 export markdown docs/harness` (writes `docs/harness/README.md`, the README command at line 243).

## Review fix (c955823)

Commit c955823 fixed three review findings. Four of its files are not in the file list above: `scripts/st-update.sh`, `skills/st-update/SKILL.md`, `tests/test_st_update.sh` and `tests/test_update_rules.sh`. The other files it changed are in the list, and their edits are in E9, E12, E13 and T018. The changes are listed here.

- `hooks/st-phase.py:146-147` and `DESIGN.md` D20 (lines 300 to 302): the held branch and the `st-build` rule from `design`, see E12 and E13.
- `scripts/st-update.sh:356`: a missing `.stratum/models.json` counts as `current` (detail `missing`), not `new`.
- `skills/st-update/SKILL.md`, the `file` row rule: no question for `models.json`. The questions are st-init steps 3, 7 and 11.
- `tests/test_st_update.sh`, after line 621: check "missing models.json is current".
- `tests/test_update_rules.sh`, pin R7d: `3, 7 or 11, one`.
- `skills/st-pr/SKILL.md` step 6.3: the first line, see E9.
- `README.md`, phase-tracking bullet (line 344): `st-design` joins the phase skills.
- `tests/test_phase_hook.py`: the `st-build` case of T018.

## Decisions taken

- D1: B. Polish tasks T023 (atlas, E16) and T024 (LikeC4, E17).
- D2: A. With no CI workflow file, st-pr looks for a first check for 2 minutes (`seq 6`). No check by then: `gh pr ready`. A check that shows up gets the full CI wait (`seq 45`).
- F1: `.stratum/state.json` stays as it is. The orchestrator passes the feature dir to every phase.
- Validate F1, user chose (b). A review fix (c955823) then narrowed it: `st-build` with a `feature_directory` goes to the PHASES branch (E12).

## Complexity Tracking

None.

## Validate

Date: 2026-12-08. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | Python 3.14.10, Node v24.14.1, Bash 5.3.20, gh 2.106.1, likec4 1.60.0 in the npx cache, system-atlas `build.mjs` and `template.html` present. The atlas build command rebuilds both files byte for byte at base. |
| 2. Test coverage per requirement | CONCERN | F4, F5. FR-001 to FR-010 each have a test task that is red at base or a guard beside a red row. All named tests are green at base. |
| 3. Breaking changes | CONCERN | F1, F2. No other reader switches on `phase` or `lane` values. No migration. |
| 4. Security and privacy | PASS | No secret, sign-in or personal data. st-pr with `CI: no` runs the project's own tests on this machine, as the workflow path does today. |

F1. plan.md:163-168 (E12), data-model.md:16-22. `phase` `design` never ends: st-design never says `Phase: done`, and `design` in `LABEL` turns off the `HELD` branch (`old not in LABEL`). Checked on a copy of the hook in memory: after a standalone Design with no lane, `/stratum:st-build x` and `/stratum:st-worker x` print `[Design lane]` and set no `skill`. At base they print `[st-build]` and `[st-worker]`. research.md:57 records this as an accepted effect on the label only, but plan.md and the spec do not state it, and T018 does not test it. -> User decision: (a) keep it and state it in plan.md and DESIGN.md D21, or (b) the `HELD` branch also runs when `old` is `design` and sets `phase` to null (checked in memory: this prints `[st-build]`; the `HELD` change alone still prints `[Design lane]`). A `Phase: done` line in st-design is not an option: research.md:57 shows it would end Build's phase inside Build. Add a T018 case for either choice.
F2. plan.md:121 (E4). The new "Yes" sentence reads "apply them to `<plugin root>/templates/models.json` ..., then write it". `it` now points at the plugin template, so the agent can write the plugin's own file. -> st-plan: end the sentence with "then write the result to `.stratum/models.json`", and pin that phrase in T005.
F4. tasks.md:129 (T025), spec.md:119 (SC-006). No task checks SC-006 in full. T025 runs `tests/test_pin_unique.sh` (19 test files) and `tests/test_harness_model.sh`. No task runs these after the last edit of a file they read: `tests/test_local_files.sh` (DESIGN.md, edited in T010 and T022), `tests/test_no_frontend_design.sh` (README.md), `tests/test_git_guard.py` (skills/st-init/SKILL.md), `tests/test_session_hooks.sh` (agents/*.md, T009). All four are green at base. -> st-plan: add them to the T025 `Test:` command.
F5. tasks.md:56 (T006). `tests/test_git_guard.py` reads skills/st-init/SKILL.md (`the commit subject is`), but T006 does not name it. This breaks the rule at procedures/tasks.md:93. -> st-plan: add `python3 tests/test_git_guard.py` to T006.
