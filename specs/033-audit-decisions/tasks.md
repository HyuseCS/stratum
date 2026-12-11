---

description: "Task list for 033 audit decisions"
---

# Tasks: Audit decisions of issue 143

**Input**: Design documents from `/specs/033-audit-decisions/`

**Prerequisites**: plan.md, spec.md, research.md, quickstart.md

**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. FR-005 and FR-009 change doc text and delete files, and no test file in the Owns list covers them: the `Test:` line of their task is the check, and it is red at base. Every task ends with `Test:` and its exact test command.

**Organization**: Tasks are grouped by user story. Each story has a Tests phase and a Build phase.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: Can run in parallel: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[Story]**: Which user story this task belongs to (US1 to US4)
- A test task says which checks are red at base and which are guards (green at base, kept so the rule cannot drift).
- No task is `[lock]` or `[screen]`. No task has an operator gate.
- Change a file only with the Write or Edit tool. Delete files with `rm` on the paths the task names: the 21 stack files one by one, and `specs/003-session-mods/spikes` as one folder, which holds only its 10 owned files. No `git rm`, no `git add`, no commit inside a task.

## Phase 1: Setup

No setup tasks.

## Phase 2: Foundational

No foundational tasks.

---

## Phase 3: User Story 1 - Review risk stays in its own checkout (P1) - Tests

**Goal**: The phase hook writes `risk` only to its own checkout's `.stratum/state.json`, and `st-advisor.sh` reads it only from there.

**Independent Test**: `python3 tests/test_phase_hook.py` and `bash tests/test_advisor_matrix.sh`.

- [X] T001 [P] [US1] FR-001, FR-002 and FR-004 test in tests/test_phase_hook.py. Compare the main checkout's file by bytes (`self.read_text`) in each case. (1) Rename `test_risk_goes_to_main_checkout` (:486) to `test_risk_stays_in_own_checkout` with two sub-tests and no others. "worktree file gets risk, main file unchanged": keep the main bytes, `self.stop_event(t, cwd=linked)`, the linked file has `risk` `high`, the main bytes are the same. "worktree file not JSON: no file changes": write `{bad` to the linked file, keep the main bytes, send a Stop event with a new transcript whose reply is `Lane: full, risk low (x)` and `cwd=linked` (a level the main file does not hold), the linked file is still `{bad`, the main bytes are the same. (2) Rename `test_risk_to_main_when_worktree_has_no_state` (:531) to `test_no_risk_when_worktree_has_no_state`: remove the linked file, keep the main bytes, send the same Stop event with `cwd=linked`, the main bytes are the same, and `os.listdir(os.path.join(linked, ".stratum"))` is `[]`. (3) In `test_risk_prompt`, rename the sub-test "linked worktree writes the main checkout only" (:604) to "linked worktree writes its own file only": keep the main bytes, `self.prompt("risk low", cwd=linked)`, the linked file has `risk` `low`, the main bytes are the same. Red at base: all three methods. Owns: `tests/test_phase_hook.py`. Test: `python3 tests/test_phase_hook.py PhaseHookTest.test_risk_stays_in_own_checkout PhaseHookTest.test_no_risk_when_worktree_has_no_state PhaseHookTest.test_risk_prompt` (red now: all three fail).
- [X] T002 [P] [US1] FR-003 and FR-004 test in tests/test_advisor_matrix.sh, case (m) (:241-248). Keep the setup (main `setrisk high`, worktree `{"risk": "low"}`). Change the check to "(m) linked worktree: risk comes from the worktree file (low), not the main checkout (high)", with rc 0 and first line `advisors: none (plan, risk low)`. After it add: `printf '{}' > "$wt/.stratum/state.json"`, `approve`, the same `out=$(cd "$wt" && bash "$repo/scripts/st-advisor.sh" plan specs/001-demo); rc=$?`, and the check "(m) linked worktree with no risk: risk not set, the main checkout's high is not used", with rc 0 and first line `risk not set: normal`. Red at base: both (m) checks (base gives `advisors: both (plan, risk high)`). Owns: `tests/test_advisor_matrix.sh`. Test: `bash tests/test_advisor_matrix.sh` (red now: FAIL on the two (m) checks only).

## Phase 4: User Story 1 - Build

- [X] T003 [P] [US1] FR-001 and FR-002 build in hooks/st-phase.py, per plan.md "US1": keep lines 119-121 (`found`, `said`, `risk = [...]`), replace lines 122-141, from `if risk:` to `save(top, other)`, with `if risk and state is not None: state["risk"] = risk[-1].lower()` (two lines), delete `import subprocess` (line 5), and change line 98 to `d = data.get("cwd") or os.getcwd()`. Owns: `hooks/st-phase.py`. Test: `python3 tests/test_phase_hook.py`.
- [X] T004 [P] [US1] FR-003 build in scripts/st-advisor.sh: line 140 `sf=$main/.stratum/state.json` becomes `sf=.stratum/state.json`. Lines 130-138 (`common`, `main`, the review record path and the `advisor.json` fallback) do not change. Owns: `scripts/st-advisor.sh`. Test: `bash tests/test_advisor_matrix.sh && bash tests/test_advisor.sh && bash tests/test_advisor_config.sh && bash tests/test_advisor_waive.sh`.
- [X] T005 [P] [US1] FR-005 build: apply E3 of plan.md to DESIGN.md lines 210 and 285. Swap the words only, with no reflow. Line 210 keeps its `| `.stratum/state.json` | own | ... |` form. The test below is red at base. It leaves out `tests/test_screen_rules.sh`, because US3 owns it and it is red between T008 and T009. Its DESIGN.md pins are on other lines, and T011 runs it. Owns: `DESIGN.md`. Test: ``! grep -qF 'reads `risk` from the main' DESIGN.md && grep -qF 'reads `risk` from the same checkout' DESIGN.md && ! grep -qF 'writes `risk` to the main' DESIGN.md && grep -qF 'writes `risk` to its own checkout' DESIGN.md && bash tests/test_local_files.sh && bash tests/test_inspect.sh && bash tests/test_on_demand.sh && bash tests/test_design_lane.sh && bash tests/test_triage_rules.sh && bash tests/test_worker_rules.sh && python3 tests/test_model_hook.py``.

**Checkpoint**: US1 done. A risk line in a worktree changes 0 bytes of the main checkout's file (SC-002).

---

## Phase 5: User Story 2 - st-pr handles a merged PR and other bases (P2) - Tests

**Goal**: st-pr step 4 counts only PRs of the asked base, names the others in one line, and opens a new PR after a merged one with no question.

**Independent Test**: `bash tests/test_pr_skill.sh`.

- [X] T006 [P] [US2] FR-006 test in tests/test_pr_skill.sh: add the `033-FR-006` 14 rows at the end of the heredoc, before `EOF`, each as name, one TAB, phrase. The names are in plan.md "US2"; the phrases are in tests/test_pr_skill.sh. After the `create without --draft` check, add two gone checks in the same form: when ``! grep -qF -- 'If a PR exists,' "$skill"`` holds, print `ok   033-FR-006 old step 4 gone`, else print `FAIL 033-FR-006 old step 4 gone` and set `fail=1`; the second one checks the old closed line, `033-FR-006 old closed line gone`, the same way. Red at base: the 14 rows and the 2 gone checks, 16 checks. Owns: `tests/test_pr_skill.sh`. Test: `bash tests/test_pr_skill.sh` (red now: FAIL on the 16 new checks only).

## Phase 6: User Story 2 - Build

- [X] T007 [P] [US2] FR-006 build: apply E1 (step 4 of "1. Scope") and E2 (step 6) of plan.md to skills/st-pr/SKILL.md, as fix 790234b built them. Keep each pin phrase of tests/test_pr_skill.sh on one line. Write no `full suite` words. Change no other line. Owns: `skills/st-pr/SKILL.md`. Test: `bash tests/test_pr_skill.sh && bash tests/test_test_scope.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_triage_rules.sh && bash tests/test_pin_unique.sh test_pr_skill.sh test_test_scope.sh test_on_demand.sh test_lane_steps.sh test_triage_rules.sh`.

**Checkpoint**: US2 done. Each new pin is on exactly one line of the skill (SC-004).

---

## Phase 7: User Story 3 - Only Flutter stack data ships (P3) - Tests

**Goal**: st-ui-ux keeps only the Flutter stack. A removed stack is refused with no traceback.

**Independent Test**: `bash tests/test_screen_rules.sh`.

- [X] T008 [P] [US3] FR-008 test in tests/test_screen_rules.sh, before `exit $fail`. Run Python with `-B`, so no `__pycache__` folder appears (`-I` also works: `search.py` adds its own folder to `sys.path`). Check "D162 flutter stack search finds rows": `python3 -B "$root/skills/st-ui-ux/scripts/search.py" "const widget rebuild" --stack flutter --json` prints JSON whose `count` is above 0. A JSON error or count 0 is FAIL. Check "D162 removed stack refused": the same query with `--stack react`, stdout and stderr together, exits non-zero, holds `invalid choice` and holds no `Traceback`. Prove the Flutter guard can fail: run its command once with the query `zzzz qqqq` and see count 0. Red at base: "D162 removed stack refused" (exit 0 today). Guard: "D162 flutter stack search finds rows". Owns: `tests/test_screen_rules.sh`. Test: `bash tests/test_screen_rules.sh` (red now: one FAIL, "D162 removed stack refused").

## Phase 8: User Story 3 - Build

- [X] T009 [P] [US3] FR-007 build. Delete the 21 stack files with `rm` (all of `skills/st-ui-ux/data/stacks/` except `flutter.csv`). Edit skills/st-ui-ux/scripts/core.py by the recipe of research.md R4. Its line numbers are at base, so apply the edits from the bottom up, or find each by its text. Edit skills/st-ui-ux/scripts/search.py as plan.md "US3" says. Edit skills/st-ui-ux/SKILL.md with the wording of plan.md E5. Owns: `skills/st-ui-ux/scripts/core.py`, `skills/st-ui-ux/scripts/search.py`, `skills/st-ui-ux/SKILL.md`, `skills/st-ui-ux/data/stacks/angular.csv`, `skills/st-ui-ux/data/stacks/astro.csv`, `skills/st-ui-ux/data/stacks/avalonia.csv`, `skills/st-ui-ux/data/stacks/html-tailwind.csv`, `skills/st-ui-ux/data/stacks/javafx.csv`, `skills/st-ui-ux/data/stacks/jetpack-compose.csv`, `skills/st-ui-ux/data/stacks/laravel.csv`, `skills/st-ui-ux/data/stacks/nextjs.csv`, `skills/st-ui-ux/data/stacks/nuxtjs.csv`, `skills/st-ui-ux/data/stacks/nuxt-ui.csv`, `skills/st-ui-ux/data/stacks/react.csv`, `skills/st-ui-ux/data/stacks/react-native.csv`, `skills/st-ui-ux/data/stacks/shadcn.csv`, `skills/st-ui-ux/data/stacks/svelte.csv`, `skills/st-ui-ux/data/stacks/swiftui.csv`, `skills/st-ui-ux/data/stacks/threejs.csv`, `skills/st-ui-ux/data/stacks/uno.csv`, `skills/st-ui-ux/data/stacks/uwp.csv`, `skills/st-ui-ux/data/stacks/vue.csv`, `skills/st-ui-ux/data/stacks/winui.csv`, `skills/st-ui-ux/data/stacks/wpf.csv`. Test: `bash tests/test_screen_rules.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_triage_rules.sh && bash tests/test_test_scope.sh && bash tests/test_harness_model.sh && bash tests/test_pin_unique.sh test_screen_rules.sh && python3 -B -c "import sys; sys.path.insert(0, 'skills/st-ui-ux/scripts'); import core; assert core.AVAILABLE_STACKS == ['flutter']; assert core.search_stack('x', 'react')['error'].startswith('Unknown stack: react')" && ! grep -qE 'threejs|shadcn|WEB_STACK|LEGACY_ONLY_STACKS|_legacy_successor_guidance' skills/st-ui-ux/scripts/core.py && [ -z "$(grep -oE -- '--stack( [^ `]+)?' skills/st-ui-ux/SKILL.md | grep -vx -- '--stack flutter')" ] && grep -qF '**Available stacks:** `flutter`.' skills/st-ui-ux/SKILL.md && ! grep -qE '22 (technology )?stacks' skills/st-ui-ux/SKILL.md && [ "$(ls skills/st-ui-ux/data/stacks)" = flutter.csv ]`.

**Checkpoint**: US3 done. A search with `--stack flutter` returns rows. A search with `--stack react` exits 2 with `invalid choice`.

---

## Phase 9: User Story 4 - Files with no reader are gone (P4)

**Goal**: `docs/lessons.md`, the 10 spike files and DESIGN.md section 7 are gone.

**Independent Test**: the `Test:` line of T010.

- [X] T010 [P] [US4] FR-009: `rm docs/lessons.md`, then `rm -r specs/003-session-mods/spikes` (it holds the 10 tracked files and nothing else; check with `find specs/003-session-mods/spikes -type f | wc -l`, which must print 10). With the Edit tool, delete DESIGN.md lines 334-338: the blank line, `## 7. Project Pool move`, the blank line and the two text lines. The file then ends with the D25 line and one newline. Line 7 stays. Leave the other files of `specs/003-session-mods/` as they are. The test below is red at base. Run it after T005, which also owns DESIGN.md. Owns: `docs/lessons.md`, `DESIGN.md`, `specs/003-session-mods/spikes/check.sh`, `specs/003-session-mods/spikes/cleanup.sh`, `specs/003-session-mods/spikes/spike-send/.claude-plugin/plugin.json`, `specs/003-session-mods/spikes/spike-send/hooks/hooks.json`, `specs/003-session-mods/spikes/spike-send/hooks/register.tsx`, `specs/003-session-mods/spikes/spike-send/types/index.d.ts`, `specs/003-session-mods/spikes/spike-start/.claude-plugin/plugin.json`, `specs/003-session-mods/spikes/spike-start/hooks/hooks.json`, `specs/003-session-mods/spikes/spike-start/hooks/register.tsx`, `specs/003-session-mods/spikes/spike-start/types/index.d.ts`. Test: `test ! -e docs/lessons.md && test ! -e specs/003-session-mods/spikes && ! grep -qF 'Project Pool move' DESIGN.md && [ "$(sed -n 7p DESIGN.md)" = 'Agreed with the owner in a grilling session on 2026-10-03. First project: Project Pool.' ] && tail -n 1 DESIGN.md | grep -q '^- \*\*D25\. ' && bash tests/test_inspect.sh && bash tests/test_local_files.sh && bash tests/test_on_demand.sh && bash tests/test_design_lane.sh && bash tests/test_triage_rules.sh && bash tests/test_worker_rules.sh && python3 tests/test_model_hook.py`.

**Checkpoint**: US4 done. After the commit, `git ls-files specs/003-session-mods/spikes docs/lessons.md` prints nothing (SC-003).

---

## Phase 9b: Round 3 parts (after the #153 merge)

- [X] T012 FR-011 (W5, D159): `README.md` puts install, the first task and the next step at the top. The Skills and Agents tables move to `docs/commands.md` behind one link. The tests whose pinned rows moved now read `docs/commands.md`: `tests/test_inspect.sh`, `tests/test_no_frontend_design.sh`, `tests/test_model_files.sh`, `tests/test_research.sh`, `tests/test_advisor_config.sh`, `tests/test_screen_rules.sh` and `tests/test_triage_rules.sh`. Check: the D159 checks in `bash tests/test_inspect.sh` (skill and agent names, one link, order), red before the change.
- [X] T013 FR-012 (W6, D167): `README.md` `### Requirements` starts with the Linux-only line. Check: "D167 README requirements say Linux only" in `bash tests/test_inspect.sh`, red before the change.
- [X] T014 FR-013 (W8, D164): `docs/harness/model/scripts.c4` label names its own checkout, and `docs/harness/README.md` is exported again. Check: `bash tests/test_harness_model.sh risklabel rebuild`, red before the change.
- [X] T015 FR-014 (W9): `skills/st-pr/SKILL.md` step 6.1 runs the push as a Bash command of its own. Check: the `033-R3` rows of `bash tests/test_pr_skill.sh`, red before the change.

## Phase 10: Polish

- [X] T011 FR-010 final gate: run the full test command of the brief once, after T001 to T010. After the story commits, run the tracked-file check of quickstart.md section 4 (`git ls-files specs/003-session-mods/spikes docs/lessons.md skills/st-ui-ux/data/stacks`). It must print only `skills/st-ui-ux/data/stacks/flutter.csv`: no spike file, no `docs/lessons.md` and no other stack file. Test: `f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f`.

---

## Dependencies & Execution Order

### Phase Dependencies

- Phases 1 and 2 are empty.
- Inside each story, the Tests phase runs before its Build phase: each build task needs its red test first (T001 before T003, T002 before T004, T006 before T007, T008 before T009).
- T011 runs last, after every story.

### User Story Dependencies

- US2 (`tests/test_pr_skill.sh`, `skills/st-pr/SKILL.md`) and US3 (`tests/test_screen_rules.sh`, the st-ui-ux files) share no file with any other story. They run at the same time as US1 and US4.
- US1 and US4 both own `DESIGN.md` (T005 and T010). Run them one after the other, US1 first. They share no other file.

### Parallel Opportunities

- Phase 3: T001 and T002 together.
- Phase 4: T003, T004 and T005 together.
- US2, US3 and US1 run side by side. US4 joins after T005.

## Parallel Example: User Story 1

```bash
Task: "T001 risk tests in tests/test_phase_hook.py"
Task: "T002 case (m) in tests/test_advisor_matrix.sh"
# then
Task: "T003 hooks/st-phase.py"
Task: "T004 scripts/st-advisor.sh"
Task: "T005 DESIGN.md lines 210 and 285"
```

## Implementation Strategy

1. MVP: US1 (the only behavior change). Stop and run its Independent Test.
2. Then US2, US3 and US4 in any order, with US4 after T005.
3. T011 last. Commit each finished story with the st-git agent, exact paths only. The deleted paths are staged by name.

## Notes

- `docs/harness/model/scripts.c4:121` ("risk level of the main checkout") and the same label at `docs/harness/README.md:782` and `:1104` go stale with US1. They were out of scope in round 1 and are fixed in round 3.
- No Bash command and no test data holds the two git words of a push.
- Review fix round 1 (round 2 of the brief): `st-advisor.sh` reads risk from the checkout root (`project_root`), also from a subfolder. st-pr step 4 counts only PRs of this repository (`isCrossRepository`), lists up to 200 PRs, and the gate says when the push also updates an open PR to another base. The Flutter search check also needs exit 0 of the search. The `-I` text and the T006 count are fixed.
- Round 3 (after the #153 merge): `origin/main` is merged in. D159 moves the command tables to `docs/commands.md` and puts install, the first task and the next step at the top of `README.md`. D167 adds the Linux line. The D164 harness label is fixed and the page exported again. W9 runs the st-pr push as a Bash command of its own. Each part had a failing check first.
- Round 4 (review fix round 2): `st-advisor.sh` reads `advisor.json` and `state.json` from one checkout root, so a worktree's own mode wins from a subfolder. st-pr stops when `gh` targets another repository than `origin`, and lists open PRs in their own call. The README update text asks for `risk <level>` again in each worktree. T012 to T015 record the round 3 parts. `risklabel` also needs the new label on the relation. Each fix had a failing check first.
