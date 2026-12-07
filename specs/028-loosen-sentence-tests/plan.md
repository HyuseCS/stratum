# Implementation Plan: Loosen sentence tests

**Branch**: `stratum-141` (feature `028-loosen-sentence-tests`) | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/028-loosen-sentence-tests/spec.md`, decisions D102 to D112 in `decisions.md`, census in `research/test-pin-census.md`.

## Summary

Shrink the positive prose pins in 21 test files so a reworded skill, agent, procedure or template line keeps its tests green, and a deleted rule line still turns a test red. Each kept prose pin becomes the shortest run of words from its old text that matches exactly one line of its target file. A new test, `tests/test_pin_unique.sh`, runs the wired test files with a pin log turned on and checks every logged prose pin: one line in its target, 5 words or fewer (or a named exception), and no copy in a second test file. Given file names, it also fails when a named file fails, so `bash tests/test_pin_unique.sh tests/<file>` is the one Test command of each wired file. `agents/st-test.md` gets one rule line so new tests follow the same rule; that edit runs right after the new test, before the US1 wave. Proof: the issue repro and one mutation per changed test file, both in a git worktree.

## Technical Context

**Language/Version**: bash 5 test scripts, Python 3 (`python3 -I`) inside them and in 3 Python test files.

**Primary Dependencies**: none new. `grep -F`, `awk`, `sed`, `git worktree`.

**Storage**: N/A. The pin log is a temp file per run (`$ST_PIN_LOG`).

**Testing**: each test file runs alone (`bash tests/<file>.sh`, `python3 tests/<file>.py`). Suite command, for reference only (no task runs it): `f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f`.

**Target Platform**: Linux and the user's second machine (same plugin checkout). No machine-only path in any test.

**Project Type**: Claude Code plugin (skills, agents, hooks, scripts) with a shell test suite.

**Performance Goals**: `tests/test_pin_unique.sh` full run under 30 s. Measured base run time of the 19 files it starts: about 16 s (`tests/test_inspect.sh` 9.7 s, `tests/test_advisor_config.sh` 3.8 s).

**Constraints**: only test files, `agents/st-test.md` and one `README.md` line change. The README line is `bash tests/test_pin_unique.sh` in the `## Tests` block (D112), because `tests/test_inspect.sh:129-132` needs every `tests/test_*` file named in `README.md`. No other README change, and no skill, agent (other than st-test), procedure, template, DESIGN or docs change. No version bump (D110). Negative pins and outcome pins keep their text (FR-003, FR-004).

**Scale/Scope**: 28 test files, 1296 pins (census). 751 long and 161 short prose pins. 21 test files change, plus 1 new test.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- No `.stratum/constitution.md` in the project, so there is no constitution gate. No `apps/*/ORDINANCE.md` applies.
- `spec.md` has no `Program: ` line, so no program file was read.
- Re-check after design: no rule is broken. Pass.

## Rules for each pin

These rules are what every US1 task applies. They answer CHK001, CHK004, CHK005, CHK006, CHK011 and CHK014.

1. Class: use the census rules C1 to C6 (`research/test-pin-census.md` Q2). `tests/test_pin_unique.sh` codes C3 and C4 (see `data-model.md`), so one rule decides token versus prose for all files.
2. Token (FR-002): keep it as it is. A pin of more than 5 words that holds a hook token (`Phase: done`, `Lane:`, `Build done.`, `[<agent>]`) shrinks to the token, with as few words around it as uniqueness needs.
3. Negative (FR-004) and outcome (FR-003: count, order, parse, set, hook run, extract-and-run): keep the line as it is. When a positive pin shares one variable with a negative pin or an outcome check (`tests/test_phase_hook.py:315` `phrase`; `$S1`, `$S3`, `$S4`, `$S5` in `suite_bad` at `tests/test_test_scope.sh:18`; `v8` and `v8a` at `tests/test_screen_rules.sh:24`, `:84`, `:86`), split them: the negative or outcome check keeps the old text in its own variable.
4. Long prose (FR-001): cut it when the whole pin only explains why. Otherwise shrink it to its key words.
   - "Explains why": a reason (after "because", "so", "so that", "since"), an example, or a restatement of a rule that another kept pin in the same test file already guards. Deleting it changes no step an agent takes.
   - "Key words": the shortest run of whole words, taken from the old pin text in order (a `grep -F` substring), that holds the words that carry the rule (its verb and object, a tool name, a token) and matches exactly one line of the target file. Aim: 5 words or fewer.
5. Short prose (FR-005): keep it when it matches one line. When it matches more lines, add or change words as in rule 4.
6. Unique (FR-007): the count of lines of the whole target file that hold the text as a fixed string is 1. A line that holds it twice counts once. A scoped pin (section, step or line range) must also be unique in the whole file; its scope check stays as an extra condition.
7. No unique run of 5 words or fewer (CHK011): take the shortest unique run of more than 5 words and mark it `long` (see `data-model.md`). Name it in the builder report with its reason. It goes to the Exceptions list below. When even the whole old text matches more than one line, change the pin to a count check (`[ "$(grep -cF -- "<text>" "<file>")" = <n> ]`), which is an outcome pin.
8. Lists of rules (security): a pin over a never list, deny list or allow list (for example W5 `Never approve a push, ...` in `tests/test_worker_rules.sh:14`) selects the list line by its lead key words (unique, logged with `log`), then checks each listed item on that line only: `grep -F -- "<lead>" "<file>" | grep -qF -- "<item>"`, as the `items()` helper of `tests/test_update_rules.sh:9` does (`data-model.md`). Each item check also calls `log "<file>" "<item>" item`, so `tests/test_pin_unique.sh` counts it. A bare item is not enough: `approve` is on 6 lines of `skills/st-worker/SKILL.md`, so a file-wide item check stays green when the item leaves the list. No item of a list may be lost to the shrink. A line that holds many approval or never rules (W1 and W3 pin `skills/st-worker/SKILL.md:39`) gets one key-word pin per rule sentence, not one pin for the line.
9. Out-of-scope rows (target in `README.md`, `DESIGN.md`, `THIRD_PARTY_NOTICES.md`, `specs/`, `hooks/`, `scripts/`, or `$tmp/hook.out`): keep them as they are, also inside grouped tables.
10. Group names: a `phrases()` or `rows()` group keeps its name while its rows change. A group whose rows are all cut is gone.
11. Wiring: in the 19 files of `tests/test_pin_unique.sh`'s list, every positive fixed-string pin of an in-scope file goes through `has` (or `log` for a scoped pin), tokens too. Whole-line `-x` frontmatter greps and outcome greps stay as they are.
12. No comment lines in test code. Change only the pin text, the wiring and the lines named in this plan.
13. Guard per clause (commit `be17936`): a shrunk pin keeps a pin for each rule clause, FR-002 token and path that the old pin guarded. A list rule takes its items as items on the lead line (rule 8). The one-line mutation of `quickstart.md` step 4 cannot show a clause that has no pin.

## Duplicate pins (FR-006, D109)

Positive prose pins in two test files on the same target (census D1, 13 groups). The copy goes from the file named "drop":

| Group | Target | Keep | Drop |
|---|---|---|---|
| D1.1 | `skills/st-close/SKILL.md` | `tests/test_state.sh` S1 | `tests/test_inspect.sh` row `H2 st-close skill phase` |
| D1.2 | `skills/st/SKILL.md` | `tests/test_state.sh` S3 | `tests/test_risk_rules.sh` R3 |
| D1.3 | `skills/st/SKILL.md` | `tests/test_risk_rules.sh` R1 | `tests/test_lane_steps.sh` row 15 |
| D1.4 | `skills/st/SKILL.md` | `tests/test_triage_rules.sh` TP1 | `tests/test_lane_steps.sh` row 18 |
| D1.6 | `skills/st-build/SKILL.md` | `tests/test_lock_rules.sh` L1 | `tests/test_lane_steps.sh` row 10 |
| D1.7 | `agents/st-test.md` | `tests/test_lock_rules.sh` L1 | `tests/test_lane_steps.sh` row 24 |
| D1.8 | `skills/st-build/SKILL.md` | `tests/test_worker_rules.sh` W10 | `tests/test_on_demand.sh:257-260`: the `w10` heredoc and the `grep -qF -- "$w10"` part of check `#17 FR-014 build skill`. Its count `= 1` stays (outcome). |
| D1.11 | `skills/st-build/advisor.md` | `tests/test_advisor_rules.sh` A4 | `tests/test_on_demand.sh:269` (`#18 FR-005 revise`) |
| D1.12 | `skills/st-build/advisor.md` | `tests/test_advisor_rules.sh` A7 | `tests/test_lane_steps.sh` row 9 |
| D1.15 | `skills/st-inspect/SKILL.md` | `tests/test_advisor_rules.sh` A5 | `tests/test_lane_steps.sh` row 11 |
| D1.16 | `skills/st-init/SKILL.md` | `tests/test_on_demand.sh:284` | `tests/test_lane_steps.sh` row 20 |
| D1.19 | `skills/st-plan/SKILL.md` | `tests/test_plan_rules.sh` DL9 | `tests/test_lane_steps.sh` row 13 |
| D1.20 | `skills/st-plan/SKILL.md` | `tests/test_inspect.sh` row `rename skills/st-plan/SKILL.md:35` | `tests/test_triage_rules.sh` row `keep st-inspect` |

- Token duplicates (D1.17, D1.18, D1.30 to D1.46) stay in both files (FR-006).
- Negative duplicates (D1.5, D1.9, D1.10, D1.13, D1.14, D1.21 to D1.29, 14 groups, each with one copy in `tests/test_lane_steps.sh`): both copies stay as they are (D111).
- Overlaps (census D2) are different pins. When two shrunk pins become the same text on the same target, `tests/test_pin_unique.sh` reports it, and T024 removes the copy: from `tests/test_on_demand.sh` or `tests/test_lane_steps.sh` when one of them is in the pair, else from the file whose name sorts later.

## Exceptions (SC-002)

Prose pins of more than 5 words that stay. The only valid reason is rule 7: no run of 5 words or fewer from the old text is on exactly one line of the target.

T027 result (2026-12-07, at the Close commit of 028 (after the R1 lead-log fix)): `bash tests/test_pin_unique.sh` exits 0 and prints `ok   census: 1466 pins, 120 token, 987 prose, 0 long, 359 item`. No `long` row, so there is no exception.

Rule 7 count checks (the whole old text is on 2 lines of its target, so no unique run exists; each is now an outcome pin, `grep -cF` = 2):

| Test | Check | Target | Text | Count |
|---|---|---|---|---|
| `tests/test_update_rules.sh` | `R9` | `skills/st-update/SKILL.md` | `A denied commit: quote the deny reason and` (lines 64, 92) | 2 |
| `tests/test_design_lane.sh` | `FR-006 SKILL.md twice` | `skills/st-design/SKILL.md` | `A different direction: back to step 1 at` (lines 53, 138) and `Gate rounds do not count as fix rounds.` (lines 54, 139) | 2 each |
| `tests/test_worker_rules.sh` | `K17` | `skills/st-worker/SKILL.md` | `` `worker-<id> has no monitor: this session watches it.` `` (lines 34, 35) | 2 |

## Security notes

- `tests/test_worker_rules.sh` pins the approval rules, the never list and the commit rule of `skills/st-worker/SKILL.md` and `agents/st-monitor.md`. A shrink that drops a list item loses a guard on what a worker may approve. Rule 8 checks each item on its list line, logs each item check, and gives each rule sentence of `skills/st-worker/SKILL.md:39` its own pin.
- `tests/test_git_guard.py` (the git guard) and `tests/test_model_hook.py` do not change. Their pins are outcomes and tokens.
- No task touches access rules, sign-in, the data model, contracts, secrets, personal data or an external service.

## Settled checklist points (`checklists/test-guards.md`)

- CHK001: "Rules for each pin" gives keep, shrink or cut per class: token keep (rule 2), short keep unless not unique (rule 5), long shrink or cut (rule 4), negative and outcome keep (rule 3).
- CHK002: "Duplicate pins" names the copy that stays for each of the 13 positive prose groups. Tokens stay in both. The 14 negative duplicate groups stay in both (D111).
- CHK003: the exact line for `agents/st-test.md` is under "agents/st-test.md rule" below.
- CHK004: rule 4 defines "explains why": a reason, an example, or a rule another kept pin in the same file guards.
- CHK005: rule 4 bounds "shortest key words": a `grep -F` run of whole words from the old text, unique, 5 words or fewer; more only as an exception (rule 7).
- CHK006: rule 6: unique means one line of the whole target file, counted as lines, not matches.
- CHK007: `tests/test_pin_unique.sh` codes the census C3 and C4 rules and prints a census line for the routed pins; T024 lists the raw positive greps left outside `has` and checks each is a token, an outcome or out of scope (see `quickstart.md` step 2), before the commits that the proofs use.
- CHK008: the base is commit `072ade8`. At `3a97655` (only `specs/028-loosen-sentence-tests/` added) all 45 test files pass (measured 2026-12-07).
- CHK009: the mutation run deletes, per changed test file, the target line of the first logged row whose target is in scope and whose text is on exactly one line (`quickstart.md` step 4). `tests/test_session_hooks.sh` and `tests/test_phase_hook.py` log nothing, so step 4 names their line. The file must be green before the delete and print a `FAIL` line after it.
- CHK010: the overlaps (`tests/test_on_demand.sh:240` with G28, `:256` with G20) need no new requirement: negatives keep their text (FR-004), no target file changes, and FR-010 runs both files. Rule 3 covers a positive and a negative that share one variable.
- CHK011: rule 7: the shortest unique longer run, marked `long` and named under Exceptions; a count check when no unique run exists.
- CHK012: in a grouped file the first logged row is a row of the first group, so the `FAIL` line the mutation run needs is that group's line (`quickstart.md` step 4).
- CHK013: the SC-001 repro and the mutation run use `git worktree add` at a commit, never a plain copy (T025, T026, `quickstart.md` steps 3 and 4).
- CHK014: the token versus short line is census C3 and C4 as coded in `tests/test_pin_unique.sh` (`data-model.md` "Token rule"). A pin moved between classes is moved by that code, not by hand. The rule was tried on the 742 base table rows; the census override rows it moves become short prose and stay (named in `data-model.md`).

## agents/st-test.md rule

Add this line as the last bullet of `## A test that can fail`:

```text
- A test of a skill or doc file checks tokens, tool names, step order and outcomes. For a prose rule, it checks the shortest key words that match one line of that file, never a whole sentence.
```

`tests/test_pin_unique.sh` pins `shortest key words` in `agents/st-test.md` and requires one line.

## Project Structure

### Documentation (this feature)

```text
specs/028-loosen-sentence-tests/
├── spec.md, decisions.md, checklists/, research/   # Define output
├── plan.md              # This file
├── research.md          # Sources and decisions
├── data-model.md        # Pin, pin log row, token rule
├── quickstart.md        # Proof steps
└── tasks.md             # tasks procedure output
```

No `contracts/`: the feature has no outside interface.

### Source Code (repository root)

```text
agents/st-test.md                 # one rule line (US3)
README.md                         # one line in ## Tests: bash tests/test_pin_unique.sh (D112)
tests/test_pin_unique.sh          # new (FR-001, FR-005, FR-006, FR-007, FR-008)
tests/test_advisor_config.sh      # shrink + wiring
tests/test_advisor_rules.sh
tests/test_design_lane.sh
tests/test_inspect.sh
tests/test_lane_steps.sh
tests/test_lock_rules.sh
tests/test_model_files.sh
tests/test_on_demand.sh
tests/test_plan_rules.sh
tests/test_pr_skill.sh
tests/test_research.sh
tests/test_risk_rules.sh
tests/test_screen_rules.sh
tests/test_shortcuts.sh
tests/test_state.sh
tests/test_test_scope.sh
tests/test_triage_rules.sh
tests/test_update_rules.sh
tests/test_worker_rules.sh
tests/test_session_hooks.sh       # shrink only, all tokens, no wiring
tests/test_phase_hook.py          # shrink, one prose pin with its own line count, no wiring
```

**Structure Decision**: tests stay flat in `tests/`, one file per area, as now. No shared helper file: each wired file gets the one-line helper `log`, and `has` too except in `tests/test_lane_steps.sh` (`data-model.md`). Files with nothing to change get no task: `tests/test_git_guard.py`, `tests/test_harness_model.sh`, `tests/test_local_files.sh`, `tests/test_model_hook.py`, `tests/test_no_frontend_design.sh`, `tests/test_update_items.sh`, `tests/test_verify.sh` (census: tokens, negatives and outcomes only).

## Open decisions

None. D1 (negative duplicates) was answered A and is recorded as D111 in `decisions.md`.

## Complexity Tracking

No constitution violations.

## Validate

Date: 2026-12-07. Verdict: BLOCKED

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none. bash 5.3.20, Python 3.14.10, git 2.56.1, node v24.14.1. No new dependency. All 45 test files pass at `c41ee38` (full run 366 s). |
| 2. Test coverage per requirement | CONCERN | F2, F3, F4, F6 |
| 3. Breaking changes | FAIL | F1 |
| 4. Security and privacy | CONCERN | F5 |

Resolved: F1 by D112 (`README.md` now lists `tests/test_pin_unique.sh`).

F1. `tests/test_inspect.sh:129-132` requires every `tests/test_*` file to be named in `README.md`. T001 adds `tests/test_pin_unique.sh`, and `plan.md:27` and `tasks.md:16` forbid a README change. Proved in a scratch clone: with the new file present, `tests/test_inspect.sh` prints `FAIL README tests`. Then the Test of T002 (`tasks.md:37`) fails first, and after it T006, T024, T025 (`wt-head` expects `rc=0`), T026 (green baseline) and T029 (FR-010, SC-005) -> needs a decision. O1: allow one README line `bash tests/test_pin_unique.sh` in the `## Tests` block (recommended). O2: give the checker a name outside the `tests/test_*` glob.

F2. `tasks.md:92` (T028) only prints removed lines for a reader, and `echo rc=$?` makes it exit 0. Its pattern has no token form, but `tasks.md:114` says it "fails on a lost negative, outcome or token". FR-002, FR-003 and FR-004 have no test that can fail -> st-plan: make T028 compare the negative, outcome and token pins at `072ade8` and HEAD and exit 1 on a loss, or reword `tasks.md:114` and accept a review step.

F3. `data-model.md:50` (token rule 5) makes a backtick-only run of 5 words or fewer a token, and tokens skip the line count (`research.md:32`). A prose pin shrunk to its backtick span (a command named on many lines) passes T001 but no longer guards its rule line. T026 tests one row per file -> st-plan: T001 also counts lines for rule-5 tokens, or the builder report lists every pin that moved from prose to token.

F4. `tests/test_test_scope.sh:18` (`suite_bad`, the repo rule at `:28`) accepts a line when it holds `$S1`, `$S3`, `$S4` or `$S5`. T018 (`tasks.md:64`) shrinks S1 to S6 and keeps line 28, so the repo rule (an outcome, FR-003) accepts more lines. Same pattern in `tests/test_screen_rules.sh:24` (`v8a` is built from `v8`, used at `:84` and `:86`) for T015. Rule 3 (`plan.md:45`) covers it in general, the tasks do not name it -> st-plan: T018 and T015 keep the old text in their own variables for these checks.

F5. Rule 8 (`plan.md:52`) item checks are not logged, so no check fails when the shrink drops a list item: T021's Test checks only logged rows, T026 deletes one line, and T028's pattern does not match `W` rows. Also W1 and W3 (`tests/test_worker_rules.sh:10`, `:12`) pin one line of `skills/st-worker/SKILL.md:39` that holds many approval rules (for example `Never pick an option that says "don't ask again"`). Rule 8 covers lists only, so a 5-word shrink guards one sentence of that line -> st-plan: one key-word pin per approval or never sentence, and log rule 8 item checks so T001 counts them.

F6. Positive greps left outside `has` and `log` are checked by hand only (`quickstart.md:23-27`, T024). The SC-002 census counts logged rows only -> st-plan: accept as a review step, or have T001 list the raw positive greps of the 19 files.
