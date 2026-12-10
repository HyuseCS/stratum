# Research: Align harness rules (029, #139)

Read at commit 83c042f (after #141 merged). Every affected test is green at this base.
No `research/` folder and no st-research file exist for this feature.

## R1. Where the "tests are optional" rule lives (FR-001)

- Decision: edit only `procedures/tasks.md` and `templates/tasks.md`.
  - `procedures/tasks.md:67` says "Tests are OPTIONAL". Lines 41, 115, 120 and 138 say "(if requested)" or "If tests requested". All go. Line 67 becomes a REQUIRED line.
  - The CORRECT examples T001 (line 98) and T014 (line 101) get a `Test:` command (D111).
  - `templates/tasks.md:12`, the three "(OPTIONAL - only if tests requested)" headings (86, 112, 134) and the "(if requested)", "(if tests requested)" and "(if included)" words (160, 185, 205) go. Each sample task line that has no `Test:` gets `Test: [test command].`, so the template shows the same format as its own line 16.
- Rationale: `skills/st-plan/SKILL.md` step 3 and `agents/st-plan.md` already need a test task and a `Test:` command on every task. A grep of `skills/`, `agents/`, `procedures/` and `templates/` finds "tests are optional" only in these two files.
- The atlas text that quotes the old rule (`docs/harness/atlas/data.mjs:113`, Q-R1) goes too (D1: B, R11).

## R2. Full-lane gate count (FR-002)

- Decision: change only `README.md:98` "three gates" to "four gates". Keep each file's gate words.
- Rationale: the README table (lines 100 to 106), `docs/harness/atlas/data.mjs` (lines 71, 73, 79, 141, 222 to 235, 288) and `skills/st-status/SKILL.md` step 2 already name the same four gates: agree the spec, answer the open decisions, OK the build, push. Only the README count line disagrees. Changing the atlas gate words would change the LikeC4 view labels that `tests/test_harness_model.sh` (`c_lane`) checks, for no gain.
- Test: rows in `tests/test_inspect.sh`. That file already checks the README table, and it reads no file that US1's other build task changes. The atlas and st-status rows are guards (green at base). The README "three gates" row is red at base.

## R3. Model question "no" (FR-003, FR-004)

- Decision: only the "No" branch of `skills/st-init/SKILL.md` step 4 changes. It writes no `.stratum/models.json`. The "Yes" branch still starts from `templates/models.json`, and `/stratum:st-model` step 3 still copies the template when the file is missing. `README.md` lines 182 to 184 and 317 to 319 and `DESIGN.md:274` say that st-init writes the file only when the user asks for a change.
- Rationale: FR-003 and D114 name only the "No" branch. The caller asked for the smallest edit set. With no `models.json`, `hooks/st-models.py` keeps each agent's frontmatter model (DESIGN.md D19: "No file or no entry keeps the plugin default"). `tests/test_model_files.sh:27,49` and `tests/test_model_hook.py:277` need `templates/models.json` in st-init, st-model and README. Those still hold.
- FR-004: the README agent table (lines 162 to 180) already matches the `model:` line of all 17 files in `agents/`. The new row in `tests/test_model_files.sh` is a guard and is green at base. It sits in the same test task as the red FR-003 rows.
- Alternatives: drop the preset from "Yes" and from st-model too. Rejected for this feature because it is scope the spec does not name (see finding F3 in the report).

## R4. Quick lane `done` (FR-005)

- Decision: delete step 4 of `agents/st-quick.md` and the "(state.json in step 4 does not count)" note. In `skills/st-quick/SKILL.md`, add a new step 5 after the commit step: "After st-verify.sh passes and the commit lands, say `Phase: done` on its own line: the Stratum hook sets `phase` to `done`. If the check or the commit fails, do not say it." The old step 5 becomes step 6.
- Rationale: this copies the wording of `skills/st-fast/SKILL.md:42` and `skills/st-close/SKILL.md:62`. `hooks/st-phase.py:19,131` sets `done` from that line. `tests/test_phase_hook.py` `test_agents_write_done` bans "Set `phase`" in the st-quick skill, and the lower-case "sets `phase`" passes. Only `skills/st-quick/SKILL.md` starts the st-quick agent. `/st` Quick runs that skill (`skills/st/SKILL.md:45`), so it needs no copy of the step.
- Docs: `README.md:349` and `DESIGN.md:306` say the agent sets `done`. Each keeps its sentence that `tests/test_inspect.sh` H2 pins and changes only the st-quick part.

## R5. One PR test rule (FR-006)

- Decision: st-pr decides "CI on pull requests" once, in a new step 1 item 6: a file in `.github/workflows/` that runs on `pull_request` or `pull_request_target`. It says `CI: yes` or `CI: no`.
  - Current path: a new `Tests:` bullet in step 2 Facts. With `CI: yes`, run no tests. With `CI: no`, run the project's full test suite once. A failed test is a warning at the gate.
  - Workflow path: st-pr passes `ci` (a boolean) in `args`. `workflows/pr.js` keeps the `facts:tests` job in its slot. With `ci` true it starts no agent for that job and puts the fixed string `CI is the check: the PR path runs no tests.` in the slot (Codex plan review, MEDIUM: an agent told to run no tests is a wasted agent and could still run them). Else the agent runs the full suite once, with `PYTHONDONTWRITEBYTECODE=1`.
  - `README.md:122` (test scope) says the same rule.
- Rationale: `tests/test_pr_workflow.mjs` reads `facts[0]`, `facts[3]` and `facts.slice(5)`, checks an agent count of 15, and needs `PYTHONDONTWRITEBYTECODE=1` in the `facts:tests` prompt. Keeping the slot keeps those checks green. A missing `ci` falls back to running the suite, which is the safe side of the rule. The step 6.2 text that has the old CI test is replaced by item 6.
- `tests/test_test_scope.sh` has a repo rule: every "full suite" line in `skills/`, `agents/`, `procedures/` and `templates/` must hold an allowed sentence. The new st-pr line is added to that allow list (A6).
- Amended: the review rounds changed the CI rule, see step 1 item 6 of `skills/st-pr/SKILL.md` (only workflow files at HEAD; only `pull_request`; the workflow runs the tests for the event this run causes).

## R6. Checks with no CI workflow file (FR-007)

- Decision: a new PR is always a draft. With `CI: no`, step 6.3 first looks for a check for about 2 minutes (`seq 6`, D2), because GitHub can report checks from an app with no workflow file. No check by then: `gh pr ready <n>`. A check reported: the full CI wait (`seq 45`, about 15 minutes) runs, as with `CI: yes`. After the wait: every check `pass` or `skipping` gives `gh pr ready <n>`. Any `fail`, `cancel` or `pending`, or no checks, keeps the draft.
- Rationale: two timers, so a check that is reported but still `pending` when the short look ends is not cut off. Today step 6.2 makes a non-draft PR and skips the wait when there is no workflow file, so a check from an app is never waited for. Today's result line does not say what a check still `pending` after the wait does. It now keeps the draft. `gh` 2.106.1 is installed, and `gh pr checks --json` has the `bucket` field with `pass`, `fail`, `pending`, `skipping` and `cancel`.
- The first look lasts about 2 minutes (D2: A, R12).
- Amended: the review rounds changed this, see step 6.3 of `skills/st-pr/SKILL.md` (7 looks; ready only when every check is `pass`; any `skipping` keeps the draft).

## R7. Design label in the phase hook (FR-008)

- Decision, in `hooks/st-phase.py`:
  - `LABEL` gets `design="[Design lane]"`.
  - A new branch before the `PHASES` branch: when the started skill is `design` and the work is not inside Build, set `phase` and `lane` to `design`. "Inside Build" means `phase` is `build`, or a held skill runs in this session (`lane` is `none`, `skill` is set and `skill_session` is this session). This answers CHK006. The test is on saved state, not on typed prompt versus Skill tool, because `/st` and Build both start st-design with the Skill tool (`skills/st/SKILL.md:49`, `skills/st-build/SKILL.md:36`).
  - `/stratum:st-full` from `phase` `design` sets `phase` to null, as it does from `fast` and `quick`.
  - A Full phase (`st-plan` to `st-close`) from `lane` `design` sets `lane` to `full`, as it does from an unset lane.
- Rationale: line 172 lets a `fast` or `quick` lane beat the phase, so a Design start must set `lane` too, or a saved `fast` lane would keep `[Fast lane]`. Line 148 needs a `feature_directory` for any phase not in its tuple, and a standalone Design has none, so Design gets its own branch. With `design` in `LABEL`, line 146 treats a Design phase as a running lane, which is correct.
- How Design state ends (CHK008): at the next lane start, as the spec's edge case says. st-design says no `Phase: done`: the `DONE` pattern reads the whole turn, and inside Build that line would set Build's phase to `done`. So every prompt after a standalone Design gets `[Design lane]` until another lane starts. With `design` in `LABEL`, line 146 would also stop holding a later `st-build` or `st-worker` started with no lane: no `skill` would be set, and that run would show `[Design lane]`. Fix (inspect F1, the user chose it): the held-skill branch also runs when the old phase is `design`, and sets `phase` to null, so that run gets `[st-build]` or `[st-worker]` and `skill` is set as from any other finished state. T018 tests it.
- Review change (c955823, `hooks/st-phase.py:146-147`): the held branch skips `st-build` when a `feature_directory` is saved. That start takes the PHASES branch and labels `[Full lane | Build]` with `lane` `full`, as a Build after the other phases does. `st-worker`, and `st-build` with no `feature_directory`, keep the held branch. T018 tests the three cases.
- Accepted effect: a standalone Design on saved Full/Plan state replaces `phase`. The next `/stratum:st-inspect` gives the hook's one out-of-order warning line (line 164). D116 picks this ("its own phase").
- Docs: the README "Who is speaking" list and DESIGN.md D20 and D21 name the Design label and the Design phase.
- Amended: the review rounds changed this, see `hooks/st-phase.py` and the "Inside Build" paragraph in `data-model.md` (a typed prompt or a `Lane: design` line in the turn makes st-design standalone; the few-file Quick route ends Design state).

## R8. Design gate in st-status (FR-009)

- Decision: `skills/st-status/SKILL.md` step 2 ends with: `Design lane → "you OK the reference screen" in the new look and custom modes, none in autonomous`. The step's lines are wrapped so that `you OK the build` is on one line.
- Note: `skills/st-design/SKILL.md` section 3 step 3 ("On the user's OK, commit") and `README.md:115` give autonomous a final OK. D116 says "none for autonomous", and this plan follows D116 (finding F4 in the report).
- Amended: the review changed the Design gates, see FR-009 in `spec.md` and step 2 of `skills/st-status/SKILL.md` ("you OK the reference screen" in the new look mode, "you OK the screen" in the custom mode, "you OK the commit" in the autonomous mode).

## R9. Design preflight message (FR-010)

- Decision: `skills/st-design/SKILL.md` section 1 step 3 keeps the stop. Its message, on one line with "not a design file: say", becomes: "`DESIGN.md` has no `.impeccable/design.json` beside it, so it is not a design file. Stratum stops here so it never writes over it, and leaves the file untouched. Move or rename it, then run /stratum:st-design again."
- Rationale: `tests/test_design_lane.sh` pins "root `DESIGN.md` with `.impeccable/design.json` beside" and "not a design file: say". Both stay, each on one line. No other file has a copy of this stop (`scripts/st-design-check.sh` and `agents/st-design.md` have none).

## R10. Test rules after #141

- Decision: each new pin through `has` or `log` on a file under `skills/`, `agents/`, `procedures/` or `templates/` has 5 words or fewer, is on exactly one line of its file, and is owned by one test file (`tests/test_pin_unique.sh`). Each task that edits such a file runs `bash tests/test_pin_unique.sh <the test files that read it>`.
- Each story is split into a Tests phase and a Build phase. Build tasks in one phase own different files, and no build test reads a file that another build task in the same phase changes, so they can run at the same time.
- Tests that build paths from parts, and so a path grep misses them: `tests/test_phase_hook.py` reads `agents/st-quick.md` and the st, st-fast, st-quick, st-full and st-close skills. `tests/test_verify.sh` reads `skills/st-quick/SKILL.md`.

## R11. Harness docs outside the FRs

- `docs/harness/atlas/data.mjs` Q-R1 (line 113) and Q-S1 (line 105) describe the old rules. `docs/harness/model/agents.c4:70,240`, `docs/harness/model/data.c4:100` and `docs/harness/views/3-quick.c4:9` say the st-quick agent writes `phase done`. `tests/test_harness_model.sh` checks none of this text against the source. The `quick` flow of the atlas (`data.mjs:254`) also has the st-quick agent write `phase done`.
- Decision (D1: B): update them. Plan E16 drops Q-R1, Q-S1 and Q-G1 (inspect F10), relabels the Q-R2 entry of node `R` as Q-R1 (the builder numbers by place), sets the count to 10 and moves the quick flow's `phase done` hop to the skill, after the commit. Plan E17 fixes the LikeC4 summaries, the st-quick edge, the Quick view steps and the st-phase summary (Design label). The generated files are rebuilt with their own commands: the system-atlas build (it reproduced both atlas files byte for byte at base) and `npx -y likec4@1.60.0 export markdown docs/harness` (`test_harness_model.sh validate rebuild` passed at base in 5 s).
- The atlas DECISIONS row at `data.mjs:41` says "The 13 gaps of `gaps.md`". It becomes "The open gaps", so the count is not wrong in a second place.

## R12. First look for checks with no CI (D2: A)

- Decision: `seq 6` with `sleep 20`, about 2 minutes. No check by then: `gh pr ready <n>`.
