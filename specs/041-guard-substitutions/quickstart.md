# Quickstart: check 041-guard-substitutions

Run each command from the worktree root. Never type a repro command with git in `$(...)` into a Bash call: the live guard reads it. The rows are in the test files.

## 1. The new rows

```bash
python3 tests/test_git_guard.py -k test_041
```

Expected: `OK`. The rows and their answers are in [contracts/test-matrix.md](contracts/test-matrix.md).

## 2. The old rows

```bash
bash /home/hyuse/Desktop/stratum/scripts/st-lock.sh -- bash -c 'python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py'
```

Expected: `OK` two times. It needs about 5 minutes: use a timeout of 600000 ms. On exit 75 ("ran nothing"), run it again.

Which old rows changed (FR-019, SC-005):

```bash
git diff df9790c -- tests/test_git_guard.py tests/test_approve_hook.py | grep '^-[^-]'
```

Expected: only the H2 row of `FORM_DENIED`, the three rows of `test_ng52` and the lines of `test_table_commit_forms_through_both_hooks` that hold the guard answer for `H`.

## 3. The size and the comments (SC-006)

```bash
git diff --numstat df9790c -- hooks/st-git-guard.py
git diff df9790c -- hooks/st-git-guard.py | grep -E '^\+ *#'
```

Expected: added minus removed is under 293 (the build of this plan: 275, that is 332 added and 57 removed). The second command prints only `# ponytail:` lines.

## 4. Each condition can fail

For each condition in the table of plan.md section 4 (also each word of its patterns and name lists), for each reason of FR-010, and for each rule of research R7: copy `hooks/st-git-guard.py` and `hooks/st-approve.py` into a scratch folder, take the condition out of the copy, and run only the test method that holds its row:

```bash
ST_GIT_GUARD=<scratch folder>/st-git-guard.py python3 tests/test_git_guard.py GitGuardTest.<method>
```

| Row | Method |
|-----|--------|
| J | `test_041_a_command_in_a_substitution_is_judged` |
| S | `test_041_a_heredoc_for_a_shell_is_judged` |
| G, but not G22. One check has no row that goes red: "the heredoc has no end" (G2). Without it the next line raises an error, and that is a give-up too | `test_041_give_up_asks` |
| W | `test_041_never_weaker_than_today` |
| Q | `test_041_harmless_commands_ask_nothing` |
| B | `test_041_words_behind_a_substitution_are_judged` |
| P1 to P43 | `test_041_each_condition_alone` |
| P24 to P27 (a move behind a loop or a function, D22) | `test_041_a_move_in_a_loop_is_no_proof` |
| `SHORT_MOVES`, `LASTING_MOVES` | `test_041_a_move_that_does_not_last_is_no_proof` |
| M4 (`add` of a Stratum agent) | `test_041_agent_add_in_an_unread_folder_asks` |
| M5 (the cache of `staged_summary`) | `test_041_staged_files_are_read_one_time` |
| `PROGRAM_NAMES`, `SETTERS` | `test_041_program_names_are_no_proof` |
| T | `test_041_answers_in_time` |
| V | `test_041_forms_that_run_a_value_are_no_proof` |

Expected: the row that the matrix names for the condition fails. The whole `-k test_041` runs one time, on the unchanged guard (step 1). Never edit the file in `hooks/` for this: it is a tracked file.

## 5. The long run of the generator (SC-004)

```bash
ST_FUZZ_SECONDS=600 python3 tests/test_git_guard.py GeneratorTest
```

Expected: `OK`, and a line with the seed and the count. Use a background Bash call. When it fails, the text shows the command: it is a finding, and it becomes a row of the matrix.

## 6. The real commands (SC-003), on this machine only

The private file of real commands stays outside the repo. If it is gone after a reboot, tell the user. Do not open, quote or commit a `.json` file of the runs.

1. Put today's guard, `hooks/st-git-guard.py` and `hooks/st-approve.py` of commit `df9790c`, in a scratch folder outside the repo.
2. Run the private measurement on both guards, on this machine (D16). Its commands are not written into the repo.
3. Count in the two results (each is a list of `[decision, reason]`) how many entries are not `none`, at which places the new decision is stricter, and at which it is weaker.

Expected: no crash; at least 400 fewer questions and denials than the old file; at most 15 stricter places. The session looks at each stricter command itself and says for each: right, or a give-up. It also looks at each command with a weaker answer that has a guarded git command in its text (`push`, `reset`, `clean`, `add -A`, `commit`, `merge`, `pull`, `cherry-pick`, `revert`, `am` and the others that the guard judges), and says for each: right, or wrong. One "wrong" stops the feature: tell the user. Never write the text of a command down. Only the counts go into `research.md`, "Measured in Build".

When more than 15 are stricter, or fewer than 400 are gone, look first at the parts that the test build did not have: `<<` in any `$((...))`, `E)` (R4), a mark in front of `git`, and the give-ups of R7. The pattern for `=(` must not look into quoted text: that cost 18 more stricter answers in a try.

## 7. One look at the live hook

After the merge, in a session with the new plugin, let the agent run the loop of row `Q1` in this repo with two real folders. Expected: no question.
