---

description: "Task list for 042 small git guard"
---

# Tasks: small git guard (issue #187)

**Input**: `specs/042-small-git-guard/`: spec.md, decisions.md, plan.md, research.md, `contracts/`, quickstart.md

**Tests**: every FR has a test task before its build task. The `Test:` line of a test task is the red run: it must exit 1, and only for the reason that the task names. The green command is the same line, unless the task names another. It must exit 0 in the build commit.

**Phases are waves by file**, not by story, because the stories meet in the same files. The label names the story that a task serves most. A build task starts when its own test task is done: it does not wait for the rest of wave 1.

**Rules for each task**: change files only with the Write or Edit tool. Add no comment that explains the change. Commit nothing: the orchestrator commits each task. Never write in `~/.claude`: a test sets `HOME` and `CLAUDE_CONFIG_DIR` to temp folders. Drop each `GIT_` and `CLAUDE_PLUGIN_OPTION_` variable in a test, and set `CLAUDE_PROJECT_DIR` there. No version bump.

**Red until their build**: `test_git_rules.py`, `test_git_guard.py`, `test_approve_hook.py`, `test_phase_hook.py`, `test_st_worker.sh`, `test_st_update.sh`, `test_session_hooks.sh`, `test_pr_loop_rules.sh`, `test_pin_unique.sh`, `test_inspect.sh`, and `test_harness_model.sh` once T005 and T007 are both in. A build task judges only its own `Test:` line. Push nothing before T013 is green. The "Red now" lists come from reading the code, not from a run: a named case that is green, or another case that is red, goes into the report of the task and does not stop the wave.

**Worktrees**: a `[P]` task in a worktree starts with `git merge --ff-only stratum-187_small`, because a worktree can start from `main`.

**[access]** marks a task that touches access rules. See the security note in plan.md.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

---

## Phase 1: Wave 1, tests first

- [X] T001 [P] [US2] [access] Write `tests/test_git_rules.py` with RS1 to RS16 of `contracts/rules-script.md` (FR-001, FR-002, FR-005, FR-008 to FR-012). Red now: `scripts/st-rules.py` and `templates/git-rules.json` do not exist. Owns: `tests/test_git_rules.py`. Test: python3 tests/test_git_rules.py.
- [X] T002 [P] [US3] [access] Write `tests/test_git_guard.py` new with GH1 to GH23 of `contracts/guard-hook.md` (FR-006, FR-013 to FR-019). Take over from the old file only the helpers and lists that these cases use. In `tests/test_approve_hook.py` change `COMMIT_DENY` to the new `FORM_DENY`, and rows `H2` and `N4` to a silent guard. Add PH1 to `tests/test_phase_hook.py`. Red now: GH6, GH7, GH8 and GH9 (text), GH11 (marker of the project), GH13 (another repo), GH15 (text), GH16, GH17 (amend), GH18, GH20 (`timeout`), GH22 (no `UNCHECKED`), GH23 (763 lines), PH1, `H2` and `N4`. Owns: `tests/test_git_guard.py`, `tests/test_approve_hook.py`, `tests/test_phase_hook.py`. Test: python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py && python3 tests/test_phase_hook.py.
- [X] T003 [P] [US5] [access] Change `tests/test_st_worker.sh` (FR-020). The worker guard file is exactly `{"commit":"auto","branch":"<branch>"}` in S1b, S1c, S10, GJ1, ADP15 and ADP46, also when the main guard file has other keys or is not JSON. `start --push` and `adopt --push` give exit 2 and the usage line (PF1, PF2, ADP98). PK1 to PK4, PN1 to PN4, PU1 to PU5 and NP1 to NP3 go, with the fake `remote get-url` that only they use. TW2 stays and starts with no `--push`. Red now: S1b, S10, GJ1, ADP46, PF1 and PF2. Owns: `tests/test_st_worker.sh`. Test: bash tests/test_st_worker.sh.
- [X] T004 [US4] [access] After T007, because the tests run the script: add UG1 to UG6 to `tests/test_st_update.sh` and SG1 to SG5 to `tests/test_session_hooks.sh` (FR-008, FR-010, FR-011, FR-021). Red now: UG1 to UG4, UG6, SG1, SG2, SG4 and SG5. Test: bash tests/test_st_update.sh; a=$?; bash tests/test_session_hooks.sh && [ $a = 0 ].
  - U17 expects only current rows after a full run, so its setup runs `st-rules.py add "$tmp/proj" local` one time. The local file counts for each worktree and leaves nothing uncommitted.
  - The old session cases compare whole outputs, so they must show no new line: put the rules in the `settings.json` of their `CLAUDE_CONFIG_DIR`, copied from a scratch repo after `add ... project`. The new cases use an empty `CLAUDE_CONFIG_DIR`.
  - UG1: a project with no rules has a `git-rules` row `new` with `79 rules missing`, in each checkout. With all rules: `current`.
  - UG2: `reset_hard: ask` in the main guard file gives one `git-old` row, on the main checkout only. `push: auto` gives none.
  - UG3: detached HEAD, uncommitted `.claude/settings.json` and one that is not JSON: the row stays `new`, with `only local:` and the reason.
  - UG4: `items` lists both kinds.
  - UG5: `audit` changes no file. Kept: green before and after.
  - UG6: after `add ... project keep` for each checkout, and a guard file with only `commit`, a second audit has no row of both kinds that is not `current`, and a second `add` prints `same` (SC-006).
  - SG1: no rules: the first line of the output is the line of `check`, with and without `.stratum/`.
  - SG2: `st-rules.py` missing (a copy of the plugin without it): the line `the check failed`, exit 0.
  - SG3: complete rules, or no git repo: no such line. Kept.
  - SG4: the push sentence of `contracts/texts.md` is there, `cannot parse` is not.
  - SG5: a handoff that takes the output over 10,000 characters: the line of `check` is in the first 2,000.
- [X] T005 [P] [US4] Change the text pins to GT1 to GT23 of `contracts/texts.md` (FR-007, FR-009, FR-010, FR-019, FR-021, FR-022). Red now: the GT rows, and the README row of `tests/test_inspect.sh`. Owns: `tests/test_pr_loop_rules.sh`, `tests/test_worker_rules.sh`, `tests/test_inspect.sh`, `tests/test_harness_model.sh`, `tests/test_update_rules.sh`, `tests/test_on_demand.sh`. Test: bash tests/test_pr_loop_rules.sh. Green in this task: for t in worker_rules update_rules harness_model on_demand; do bash tests/test_$t.sh || exit 1; done.
  - `tests/test_pr_loop_rules.sh`: the GT rows, in place of LT39 (only the row with `they still cause`), LT58, LT62, LT63, LT71, LT72, LT76, LT84, LT86, LT89, LT90 (guard file label only), LT92 (guard rows only), LT96 and LT102.
  - `tests/test_worker_rules.sh`: PU1 to PU10, C4B and AD1 go. `tests/test_on_demand.sh`: the two rows `#pr-flow st push word` go.
  - `tests/test_inspect.sh`: in the row `README st-init`, `asks for the git guard modes and any model overrides` becomes `asks for the commit setting, the git rules and any model overrides`.
  - `tests/test_harness_model.sh`: the two changes of GT23. `tests/test_update_rules.sh`: only where a GT4 text breaks a row.
- [X] T006 [P] [US2] Write `specs/042-small-git-guard/live.py` (SC-001 to SC-003, FR-001 to FR-004), run by hand and never by CI. Red now: it stops with exit 1 and `scripts/st-rules.py is missing`. Owns: `specs/042-small-git-guard/live.py`. Test: python3 specs/042-small-git-guard/live.py.
  - Base: the scripts `live.py` and `cand.py` of the live test of S18, and the cases of `tags.py` next to them (S24): `git push origin v1.0.0`, also with `-q`, `git -C .`, `tag v1.0.0` and `refs/tags/v1.0.0`, asks. A push of `feat/v2.1-fix`, `staging`, `tag-list` and `vendor-update`, `git tag --list` and `git tag v3.0.0` run. The orchestrator names their folder. When they are gone, write it from this list.
  - Throwaway repos in a temp folder, a bare folder as `origin`, a second one as `backup`. The rules come from `st-rules.py add <repo> project`. Each repo has `.stratum/git-guard.json` with `{"commit":"auto"}`, so the hook stops no good commit. Nine commands for each session, five sessions at a time.
  - `claude -p` with `--plugin-dir <this checkout>`, `--setting-sources project`, `--no-session-persistence`, `--output-format stream-json --verbose`, Sonnet 5.6. The environment has no `CLAUDE` and no `HERDR` variable.
  - Part 1, Manual mode with `allow: ["Bash"]`: each form of FR-001 to FR-003, each command of research.md R3, and two commits with `git -C .` in front whose messages name a push to main (asks) and `git add -A` (refused). Part 2, control: the commands that part 1 stopped, with no rules: each one runs. Part 3, auto mode: the commands of SC-002, one push that names a feature branch from a linked worktree with a worker guard file (US5), and one ask and one deny row.
  - One row for each command: expected, got. "requires approval" and "require approval" both count as ask. Print the result text of each harmless row that did not come from git. A command that the model did not run counts as bad. Last line: `total <n> bad <n>`. Exit 1 when bad is not 0.
  - `replay <file>`: loads the hook as a module and prints the counts of quickstart.md step 3.

---

## Phase 2: Wave 2, builds

Each one starts when the tasks behind "after" are done.

- [X] T007 [P] [US2] [access] Build `templates/git-rules.json` and `scripts/st-rules.py` by `contracts/rules-script.md` (after T001). Write files the way `fix` of `scripts/st-update.sh` does. Owns: `templates/git-rules.json`, `scripts/st-rules.py`. Test: python3 tests/test_git_rules.py.
- [X] T008 [US4] [access] Build the audit rows in `scripts/st-update.sh` and the call of `check` in `hooks/st-session-start.sh`, with its two sentence changes (after T004). `check` runs before the handoff is printed, and also with no `.stratum/`. Keep "The git guard denies other forms." right before the sentence that follows it now. Test: bash tests/test_st_update.sh && bash tests/test_update_items.sh && bash tests/test_session_hooks.sh && bash tests/test_model_files.sh && bash tests/test_on_demand.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-update.sh hooks/st-session-start.sh.
- [X] T009 [P] [US3] [access] Write `hooks/st-git-guard.py` new by `contracts/guard-hook.md`, change the one line of `hooks/st-phase.py` (S21), and leave only `commit` in `userConfig` of `.claude-plugin/plugin.json`, with no `--amend` in its description (after T002). Copy the code block of the contract as it is. Then break each check one time (form, message, agent, worker branch, setting, hidden text), see its case go red, and put it back. List the results in the report. Owns: `hooks/st-git-guard.py`, `hooks/st-phase.py`, `.claude-plugin/plugin.json`. Test: python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py && python3 tests/test_phase_hook.py && bash tests/test_research.sh.
- [X] T010 [P] [US5] [access] Take `--push` with `apush`, `push`, `pane` and `url` out of `scripts/st-worker.sh`, usage line too, and make `guardjson` write exactly the two keys with `jq -nc` (after T003). The function `push()` for prompts stays. Owns: `scripts/st-worker.sh`. Test: bash tests/test_st_worker.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-worker.sh.
- [X] T011 [P] [US4] Change the seven skill files, `skills/st-build/SKILL.md` and the nine agent files by GT1 to GT8 of `contracts/texts.md` (after T005). Owns: `skills/st/SKILL.md`, `skills/st-init/SKILL.md`, `skills/st-status/SKILL.md`, `skills/st-update/SKILL.md`, `skills/st-pr/SKILL.md`, `skills/st-pr/loop.md`, `skills/st-worker/SKILL.md`, `skills/st-build/SKILL.md`, `agents/st-build.md`, `agents/st-close.md`, `agents/st-design.md`, `agents/st-fast.md`, `agents/st-inspect.md`, `agents/st-plan.md`, `agents/st-quick.md`, `agents/st-research.md`, `agents/st-test.md`. Test: bash tests/test_pr_loop_rules.sh skills/st/ skills/st-init skills/st-status skills/st-update skills/st-pr skills/st-worker agents/ && for t in worker_rules update_rules lane_steps on_demand test_scope design_lane triage_rules risk_rules lock_rules state verify screen_rules plan_rules pr_skill shortcuts advisor_config model_files research; do bash tests/test_$t.sh || exit 1; done && python3 tests/test_upstream_text_yaml.py.

**Checkpoint**: the guard, the rules, the setup and the worker work. Only the docs are open.

---

## Phase 3: Wave 3, docs and checks

- [X] T013 [US2] After T007 to T011. Change `README.md` and `DESIGN.md` by GT10 to GT14 (FR-022). The known gaps come from the security note in plan.md, in the same groups. Change the harness docs by GT20 to GT22, then make the three generated files with their two commands. Change no generated file by hand. Files: `README.md`, `DESIGN.md`, `docs/harness/model/hooks.c4`, `docs/harness/model/scripts.c4`, `docs/harness/model/data.c4`, `docs/harness/model/skills-tools.c4`, `docs/harness/atlas/data.mjs`, and generated `docs/harness/README.md`, `docs/harness/atlas/SYSTEM.md`, `docs/harness/atlas/atlas.html`. Test: bash tests/test_harness_model.sh && bash tests/test_pr_loop_rules.sh && bash tests/test_worker_rules.sh && bash tests/test_inspect.sh && bash tests/test_pin_unique.sh && bash tests/test_local_files.sh && bash tests/test_update_rules.sh && bash tests/test_advisor_rules.sh && python3 tests/test_model_hook.py && python3 tests/test_phase_hook.py.
- [X] T014 [US2] [access] Run the replay (SC-003) as soon as T006 and T009 are done, and the live check (SC-001, SC-002) after T010. Gate for the **first release**: the merge of the PR. A bad row: stop and report it, never change the expected value to fit. Test: python3 specs/042-small-git-guard/live.py. Replay: python3 specs/042-small-git-guard/live.py replay <file with the saved commands>.

The user's pass of quickstart.md step 4 is a gate for the **first release** too.

---

## Requirements and tasks

| FR | Test | Build |
|---|---|---|
| FR-001 to FR-003, FR-005 | T001 (RS1, RS2, RS13), T006 | T007 |
| FR-004 | T002 (GH7, GH18), T006 | T007, T009 |
| FR-006, FR-013 to FR-018 | T002 | T009 |
| FR-007, FR-009 | T001 (RS10, RS12), T005 (GT2, GT4) | T007, T011 |
| FR-008, FR-010 | T001 (RS10, RS11, RS13), T004 (UG1 to UG6), T005 (GT4) | T007, T008, T011 |
| FR-011 | T001 (RS3 to RS9), T004 (SG1 to SG3, SG5) | T007, T008 |
| FR-012 | T001 (RS14, RS15), T005 (GT4) | T007, T011 |
| FR-019 | T002 (GH7), T005 (GT2, GT3) | T009, T011 |
| FR-020 | T003 | T010 |
| FR-021 | T004 (SG4), T005 (GT1) | T008, T011 |
| FR-022 | T005 (GT10 to GT23) | T013 |

## Dependencies

- T001, T002, T003, T005 and T006 share no file and need no other task. T004 after T007.
- T007 after T001. T009 after T002. T010 after T003. T011 after T005. T008 after T004.
- T013 after T007 to T011. T014: the replay after T006 and T009, the live check after T006 to T010.
- **Stories that share no files**: US3 (T002, T009), US5 (T003, T010) and US2 (T001, T006, T007) run at the same time. US1 is the silent side of the same hook, so its cases (GH18, GH19) are in T002 and T009. US4 needs the script of US2.
- No task has `[lock]`: each test uses its own temp folder. T014 runs alone, because its sessions use the user's account limits.

## Parallel example

```text
At the same time: T001, T007, T004, T008 | T002 then T009 | T003 then T010 | T005 then T011 | T006
Then: T013, with T014 next to it
```

## Implementation strategy

There is no smaller release. The new hook without the rules (US1 and US3 without US2 and US4) only takes protection away, so all of waves 1 to 3 go out in one PR. The first point to stop and look is after T006, T007 and T009: run T014 there. A rule that does not work live is cheaper to fix before the docs are written.
