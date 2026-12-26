# Tasks: the git guard reads substitutions and heredocs

**Input**: `specs/041-guard-substitutions/`: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: each test task comes first and fails. Its `Test:` line names the red command. The build task behind it names the same command, which is green then. T007 is different: its command exits 0 only when each part is red or green as planned, and the green command is the one of T009.

## Format: `- [ ] T### [P?] [lock?] [Story] What. Test: <cmd>.`

- **[lock]**: runs through the test lock, as a Bash call with a timeout of 600000 ms. On exit 75 ("ran nothing"), run it again, at most 2 more times.

## Rules for each task

- Change a file only with the Write or Edit tool.
- Never type a git command inside `$(...)` or a heredoc into a Bash call: the live guard reads it. The rows stay in the test files.
- Copy the rows, the names and the answers of `contracts/test-matrix.md` word for word. A row with another answer in Build is a finding for the session, not a row to change.
- Each row runs in its own `self.subTest`, and compares with `assertEqual` on the full pair (decision, reason), unless the task says otherwise.
- No comment that tells what the code does. A known limit gets one line `# ponytail: <limit>, <when to change it>`.
- All code is in one file and all guard tests are in one file, so no two tasks run at the same time. There is no `[P]` task.

## Phase 1: Setup

None. No package, no file to make first.

## Phase 2: Foundational

None. US1 builds the scanner, and the two other stories use it.

---

## Phase 3: User Story 1 - A guarded command cannot hide (Priority: P1) MVP

**Goal**: each substitution and each heredoc for a shell is judged as a command of its own, and a command that the scanner cannot read asks.

**Independent Test**: the rows J1 to W38, D1 to D7 and T1 to T5 of the matrix.

- [ ] T001 [US1] In `tests/test_git_guard.py`, add the names and the rows of matrix C1 to C5 and C9 above `class GitGuardTest`, and the helpers `load_guard()` and `ask_module(module, command, cwd)` of `contracts/generator.md` G1 at module level. Add to `GitGuardTest`: `test_041_a_command_in_a_substitution_is_judged` (`JUDGED`, FR-003) and `test_041_a_heredoc_for_a_shell_is_judged` (`SHELL_TEXT`, FR-004), which check that the decision is equal and that the reason of the row is in `reason.split("\n\n")`; `test_041_words_behind_a_substitution_are_judged` (`BEHIND`, FR-005); `test_041_give_up_asks` (`GIVE_UP`, `NOT_GIVEN_UP`, FR-002, FR-009, FR-010; for `G19c` only as for `JUDGED`); `test_041_a_scanner_error_asks` (row G22); `test_041_never_weaker_than_today` (`NEVER_WEAKER`, FR-001); `test_041_folder_comes_back_and_branch_counts` (`FOLDER`, FR-011); `test_041_scratch_reset_in_a_substitution_asks` (M2, D11); `test_041_answers_in_time` (`LONG`, `W10`, `G19a`, `G19c`, each under 2 seconds by `time.monotonic()`, FR-013). Add to `UserPushTest`: `test_041_push_auto_does_not_hold_in_a_substitution` (M1, D11). All of them fail before T002 but `test_041_answers_in_time`, which is a control. Test (red, exit 1): `python3 tests/test_git_guard.py -k test_041`.
- [ ] T002 [US1] In `hooks/st-git-guard.py`, build plan.md section 1 (`cut`, `inside`, `scan` above `main()`), section 2 (`read(script)`, and in `check()` the question for a mark in the git command word), section 3 (`aside`, `answer`, `attempt`) without `sure` and `proven`, but with `shell`, and section 5 (the two bits of `left`). `answer()` always runs `read()` here. The give-up list is FR-010 plus a line that starts with the end word and has a `)` behind it (research R4) and the four forms of plan.md section 1 (research R7, F2 to F6c). Give K2 of research R5 a `ponytail:` comment. Security: S1 and S2 of plan.md. Test: `python3 tests/test_git_guard.py -k test_041 && python3 tests/test_git_guard.py CommentBorderTest GitGuardTest.test_quoted_heredoc_cat_body_no_decision GitGuardTest.test_heredoc_must_ask_cat_feeds_a_reader GitGuardTest.test_heredoc_must_ask_file_then_run GitGuardTest.test_unparsed_continuation_judges_raw_lines_too GitGuardTest.test_backslash_newline_is_joined_as_bash_joins_it GitGuardTest.test_guard_fails_closed_without_the_approve_module GitGuardTest.test_scratch_local_asks_lifted UserPushTest.test_ng55_no_word_of_a_denied_command_gets_lost UserPushTest.test_ng57_harmless_redirect_asks_nothing UserPushTest.test_ng59_ng60_text_around_the_commit_form_asks WorkerPushTest.test_own_branch_push_passes`.
- [ ] T003 [lock] [US1] Run both guard test files at the end of the story. No test outside `test_041` changed. A failing row goes back to T002. Test: `bash /home/hyuse/Desktop/stratum/scripts/st-lock.sh -- bash -c 'python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py'`.

**Checkpoint**: the missed commands of the issue get their question. The six repro cases still ask.

---

## Phase 4: User Story 3 - `command` with an option hides nothing (Priority: P2)

**Goal**: `command -- git ...` and `command -p git ...` are judged as `git ...`.

**Independent Test**: the rows C1 to C6 of the matrix.

- [ ] T004 [US3] In `tests/test_git_guard.py`, add the rows of matrix C7 and `GitGuardTest.test_041_command_with_an_option_hides_nothing` (`COMMAND`, FR-012). Test (red, exit 1): `python3 tests/test_git_guard.py GitGuardTest.test_041_command_with_an_option_hides_nothing`.
- [ ] T005 [US3] In `hooks/st-git-guard.py`, in the loop of `check()` over the words in front, skip the words `-p` and `--` behind `command` (plan.md section 6). `PREFIX` does not change: `heredocs()` reads it too. Test: `python3 tests/test_git_guard.py GitGuardTest.test_041_command_with_an_option_hides_nothing GitGuardTest.test_prefix_words_before_cd_and_git GitGuardTest.test_wrapper_negative_controls_no_decision GitGuardTest.test_wrappers_hide_push_delete_deny`.
- [ ] T006 [lock] [US3] Run both guard test files at the end of the story. Test: `bash /home/hyuse/Desktop/stratum/scripts/st-lock.sh -- bash -c 'python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py'`.

---

## Phase 5: User Story 2 - A harmless command does not stop the agent (Priority: P1)

**Goal**: a question goes away when each command is read exactly and no git text can run.

**Independent Test**: the rows Q1 to Q13, P1 to P25 and V1 to V56 of the matrix. It comes behind US1, because the proof alone would free a push inside `"$(...)"`.

- [ ] T007 [US2] Two files. In `tests/test_git_guard.py`, add the names and rows of matrix C8 and to `GitGuardTest`: `test_041_harmless_commands_ask_nothing` (`QUIET`; `Q7` also with `set_mode` `auto`, `ask` and `deny`; FR-006, SC-001); `test_041_each_condition_alone` (`CONDITIONS`, both commands of each pair, and the `READ_ONLY` commands; FR-007, FR-008, FR-017); `test_041_program_names_are_no_proof` (`PROGRAM_NAMES`, `SETTERS`, D13); `test_041_forms_that_run_a_value_are_no_proof` (`TEXT`, `RUNS_VALUE_FORMS`, `VALUE_TWINS`, D12). Change three tests of T001 in place, from "the reason is one of the reasons" to `assertEqual` on the pair: `test_041_a_command_in_a_substitution_is_judged` (`JUDGED`), `test_041_a_heredoc_for_a_shell_is_judged` (`SHELL_TEXT`) and `test_041_give_up_asks` (`G19c`). The first one goes red (J5, J6, J18). The other two are green before the build too: they are controls. The rows `W16` to `W38` of T001 stay as they are and must stay green in T009: they are the forms that a proof took a question away from. Then matrix C10: take the H2 row out of `FORM_DENIED`, and move the three rows of `test_ng52_unreadable_redirect_where_a_command_word_must_be_asks` that hold `"$(git push origin main)"` into a `self.check(..., self.ASK)` of the same test. In `tests/test_approve_hook.py`, in `test_table_commit_forms_through_both_hooks`, the guard answer of the row `H2` becomes `(None, "")`; the channel check and `test_unjudgeable_is_the_one_form_test` stay. Test (exit 0 only when each of the seven red tests fails with a failure, not an error, and the two controls pass; each other result is a finding): `bash -c 'red() { "$@" 2>&1 | tail -n 1 | grep -qE "^FAILED \(failures=[0-9]+\)$" || { echo "not red: $*"; exit 1; }; }; for t in harmless_commands_ask_nothing each_condition_alone program_names_are_no_proof forms_that_run_a_value_are_no_proof a_command_in_a_substitution_is_judged; do red python3 tests/test_git_guard.py GitGuardTest.test_041_$t; done; red python3 tests/test_git_guard.py UserPushTest.test_ng52_unreadable_redirect_where_a_command_word_must_be_asks; red python3 tests/test_approve_hook.py ApproveHookTest.test_table_commit_forms_through_both_hooks; python3 tests/test_git_guard.py GitGuardTest.test_041_a_heredoc_for_a_shell_is_judged GitGuardTest.test_041_give_up_asks'`. Green in the build commit: the Test of T009.
- [ ] T008 [US2] In `tests/test_git_guard.py`, add `GeneratorTest` as `contracts/generator.md` says, with the words of G4 word for word (FR-018, D14). The guard has no `proven` yet, so `off.proven = ...` and `wrong.proven = ...` only set a name. The test fails at the minimums of G3: no command is quiet by proof, and the wrong proof is not seen. A failure with the text of a command is another thing: that is a finding in US1. Test (red, exit 1): `python3 tests/test_git_guard.py GeneratorTest`.
- [ ] T009 [US2] In `hooks/st-git-guard.py`, add the lists of data-model.md and `proven(part)` above `main()` (plan.md section 4), and `sure` in `answer()` (section 3, steps 1 to 5: no proof when `shell` comes from outside), and the second pass in `attempt()` with `LOOP` (section 3, D19). `INERT` does not change. Give K3 of research R5 a `ponytail:` comment. Then do quickstart.md step 4 in a scratch folder for all three groups: each condition of plan.md section 4, each reason of FR-010, and each rule of research R7. Name in the report which row went red for each. Security: S1 of plan.md. Test (`-k test_041` also runs `GeneratorTest`, whose method has `test_041` in its name): `python3 tests/test_git_guard.py -k test_041 && python3 tests/test_git_guard.py CommentBorderTest GitGuardTest.test_form_denied_in_every_mode GitGuardTest.test_heredoc_must_ask_cat_feeds_a_reader GitGuardTest.test_heredoc_must_ask_file_then_run GitGuardTest.test_quoted_heredoc_python_subprocess_asks UserPushTest.test_ng52_unreadable_redirect_where_a_command_word_must_be_asks UserPushTest.test_ng57_harmless_redirect_asks_nothing WorkerPushTest.test_own_branch_push_passes && python3 tests/test_approve_hook.py -k test_table_commit_forms_through_both_hooks`.
- [ ] T010 [lock] [US2] Run both guard test files at the end of the story. Then quickstart.md step 2 (only the rows of FR-019 changed) and step 3 (the size and the comments). Test: `bash /home/hyuse/Desktop/stratum/scripts/st-lock.sh -- bash -c 'python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py'`.

**Checkpoint**: all three stories work.

---

## Phase 6: Texts and measurement

- [ ] T011 Make the changes X1 to X5 of `contracts/texts.md` in `specs/019-autonomous-prompts/contracts/commit-form.md`, `specs/040-pr-review-loop/decisions.md`, `README.md` and `DESIGN.md` (FR-014, FR-015, FR-016). Test (exit 1 before the change, exit 0 after it): `grep -qF 'no decision (041, D7)' specs/019-autonomous-prompts/contracts/commit-form.md && grep -qF 'D13: for every F and P row' specs/019-autonomous-prompts/contracts/commit-form.md && ! grep -qF 'Accepted over-match (research P3)' specs/019-autonomous-prompts/contracts/commit-form.md && grep -q '^- D105 (issue #187, spec 041)' specs/040-pr-review-loop/decisions.md && grep -qF 'in a heredoc for a shell, gets the same answer as alone' README.md && grep -qF 'a heredoc for a shell are judged as commands of their own' DESIGN.md && git diff --numstat df9790c -- specs/040-pr-review-loop/decisions.md | grep -qE '^1[[:space:]]0[[:space:]]'`.
- [ ] T012 The session itself does this one, not a subagent (S4). Do quickstart.md step 5 (SC-004) and step 6 (SC-003), and write the counts, the seed and a word for each stricter command ("right" or "give-up", never its text), and the count of the weaker commands that have a guarded git command in their text, with "right" or "wrong" for each (never the text), under "Measured in Build" in `specs/041-guard-substitutions/research.md`. A count outside SC-003, a "wrong" or a failure of step 5 stops the feature: tell the user. Test: `ST_FUZZ_SECONDS=600 python3 tests/test_git_guard.py GeneratorTest && ! grep -qF 'T012 writes the counts here' specs/041-guard-substitutions/research.md`.

---

## Dependencies and order

T001 → T002 → T003 → T004 → T005 → T006 → T007 → T008 → T009 → T010 → T011 → T012, one behind the other.

- No two stories run at the same time: US1, US2 and US3 share `hooks/st-git-guard.py` and `tests/test_git_guard.py`.
- US3 needs nothing of US1. It comes second because it is small and T009 can then be checked with it in place.
- US2 needs US1: the proof uses the tree of `scan()`.
- T007 and T008 write the tests of US2, both in `tests/test_git_guard.py`. T009 makes both green.
- T011 shares no file with T007 to T010 and can start behind T002, but it says what the finished guard does. Keep it last.
- T012 needs the finished guard.

## Which task tests which requirement

| Requirement | Test | Build |
|-------------|------|-------|
| FR-001, FR-002, FR-003, FR-004, FR-005, FR-009, FR-010, FR-011, FR-013 | T001 | T002 |
| FR-012 | T004 | T005 |
| FR-006, FR-007, FR-008, FR-017 | T007 | T009 |
| FR-018 | T008 | T009 |
| FR-014 | T007 (approve table), T011 | T009, T011 |
| FR-015, FR-016 | T011 | T011 |
| SC-001 | T007 (Q1 to Q6) | T009 |
| SC-002 | T001, T007 (J, S and B rows) | T002, T009 |
| FR-019, SC-005, SC-006 | T010 | T009 |
| SC-003, SC-004 | T012 | T012 |

## Implementation strategy

US1 is the MVP: it closes the unsafe half of the issue, and it can only make answers stricter. Commit after each green build task: the tests of a story go in with its build, so that no commit is red.
