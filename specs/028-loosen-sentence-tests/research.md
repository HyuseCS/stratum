# Research: Loosen sentence tests

## Sources

- `research/test-pin-census.md` (Written by: st-research, Round 1): pin counts and classes per test file, class rules C1 to C6, duplicate groups D1 and overlaps D2, tests that need a git repo (Q4).

Facts measured for this plan (2026-12-07, commit `3a97655`):

- All 45 test files pass. `3a97655` differs from the base `072ade8` only in `specs/028-loosen-sentence-tests/`.
- A scratch parse of the table rows at base found 742 positive in-scope rows. 14 of them match more than one line of their target file, so a uniqueness check is red at base.
- Run time of the 19 files that `tests/test_pin_unique.sh` starts: about 16 s in total.
- No skill, agent or procedure file holds an escaped backtick (`` \` ``), so the `sed` unescape of `tests/test_lane_steps.sh:15-18` does not change a line count.
- No in-scope test writes into the plugin root, so no task needs `[lock]`.
- `scripts/check-prerequisites.sh` returns `specs/009-design-lane`, because `.stratum/state.json` names it. This plan uses the feature dir the orchestrator gave.

## Decisions

### R1. How `tests/test_pin_unique.sh` finds the pins

- Decision: each wired test file gets two one-line helpers. `log` appends a row `<test file>\t<target>\t<text>\t<kind>` to `$ST_PIN_LOG` when that variable is set. `has` calls `log`, then `grep -qF`. `tests/test_pin_unique.sh` runs each wired file with `ST_PIN_LOG` set and checks the rows.
- Rationale: the test files use six table shapes, inline checks, variables and scoped greps (census F3). A log from the real calls sees all of them with one rule and cannot drift from what the test checks. With `ST_PIN_LOG` unset, the helpers change nothing.
- Alternatives considered: parse the test files as text (needs a parser per table shape and misses inline and scoped pins); a `grep` shim on `PATH` (cannot name the file of a piped or scoped grep, and also logs greps inside the hooks and scripts that tests start); a uniqueness count inside each test (copies the class rule into 19 files).

### R2. Which file list `tests/test_pin_unique.sh` runs

- Decision: a fixed list of the 19 shell files that keep prose pins. With file arguments it runs only those files and checks duplicates among them. With no argument it runs all 19 and also checks the `agents/st-test.md` rule.
- Rationale: a fixed list fails when a file loses its wiring (it logs no row). The argument form gives each US1 task its own red-to-green command.
- Alternatives considered: find wired files by `grep -l ST_PIN_LOG` (a file that loses its wiring would drop out with no failure).

### R3. Token versus prose

- Decision: `tests/test_pin_unique.sh` codes census C3 and C4 (`data-model.md` "Token rule"). Tokens are exempt from the uniqueness and word checks. A backtick-only pin counts as a token only at 5 words or fewer.
- Rationale: one coded rule gives the same class for every file and makes SC-002 countable the same way as the census. The word limit stops a whole sentence in backticks from passing as a token.
- Alternatives considered: a hand list of tokens per file (drifts, and a builder can call a sentence a token).

### R4. Python test files

- Decision: `tests/test_phase_hook.py` shrinks its two `say \`Phase: done\` on its own line` pins to the token `` `Phase: done` ``. Its positive pin on `agents/st-quick.md` shrinks to key words, and the test asserts that those key words are on exactly one line of that file. The negative on `agents/st-close.md` keeps the old text in its own variable. No log wiring in Python. `tests/test_model_hook.py` and `tests/test_git_guard.py` do not change.
- Rationale: one prose pin is left in Python. A line count in the test itself is the check over that row, with no Python copy of the log helper.
- Alternatives considered: a Python `log` helper and a Python run in `tests/test_pin_unique.sh` (more code for one row).

### R5. Mutation run and repro

- Decision: run both in a git worktree (`git worktree add <scratch>/wt <commit>`) after the build commits. A scratch Python script, written with the Write tool outside the repo, deletes one target line, runs the test, and writes the old bytes back. It writes only inside the worktree. The worktree is removed at the end.
- Rationale: `tests/test_inspect.sh:87` and `tests/test_no_frontend_design.sh:7` run `git grep`, which needs a repo and sees only tracked files (census Q4). A worktree checks out a commit, so the shrunk tests must be committed first.
- Alternatives considered: a plain copy (git calls exit 128 or find an outer repo); a committed mutation test (the orchestrator ruled it a verification step).

### R6. Which duplicate copy stays

- Decision: the copy in the file that owns the feature stays; the copy in `tests/test_lane_steps.sh` or `tests/test_on_demand.sh` (the files that collect checks of many features) goes. Table in `plan.md` "Duplicate pins".
- Rationale: one fixed rule lets the parallel US1 tasks drop copies with no talk between them.
- Alternatives considered: keep the older copy (no clear rule for which is older).

### R7. Negative duplicates

- Decision: both copies stay (D111, answer A to plan D1).
- Rationale: FR-004 and D107 keep negatives as they are. FR-006 names prose. D109's count of 29 groups includes the 14 negative groups and 2 token groups (census D1.1 to D1.29: 13 positive prose, 14 negative, 2 token).
