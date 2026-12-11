# Research: 033 audit decisions

No `research/` folder and no st-research file. Every design point is fixed by D161, D162, D164 and D166 of `specs/030-three-issue-run/decisions.md` and by G1 to G10 of `decisions.md`. The items below record what the code says today, checked on branch `stratum-143`.

## R1. Risk write in the phase hook

- Decision: replace the block at `hooks/st-phase.py:122-141` (from `if risk:` to `save(top, other)`; lines 119-121 `found`, `said` and `risk = [...]` stay) with `if risk and state is not None: state["risk"] = risk[-1].lower()`. Drop `import subprocess` (line 5) and the `cwd` name of line 98 (`cwd = d = ...` becomes `d = ...`).
- Rationale: `grep -n "subprocess\|cwd" hooks/st-phase.py` gives lines 5, 98 and 125 only, so the git call is their only user (G2). The later `if state != loaded: save(path, state)` (line 188) saves `risk` with phase and feature (G1). When the file does not load, `state` is `None` and the hook returns before any write (FR-002).
- Alternatives considered: create the file for risk only (rejected in G1).

## R2. Risk read in the advisor script

- Decision: `scripts/st-advisor.sh:140` `sf=$main/.stratum/state.json` becomes `sf=.stratum/state.json`. Nothing else changes.
- Rationale: `common` and `main` (line 130) still serve the review record path (line 134) and the `advisor.json` fallback (line 138). `af=.stratum/advisor.json` (line 137) is already read relative to the folder the script runs in, so risk follows the same rule (G3). The Python reader already maps a missing file or key to an empty risk, and the shell prints `risk not set: normal` (line 163).
- Alternatives considered: a fallback to the main checkout for risk (rejected in G3).

## R3. Tests that pin the old risk rule

- Decision: rewrite `tests/test_phase_hook.py` `test_risk_goes_to_main_checkout` (:486-507), `test_risk_to_main_when_worktree_has_no_state` (:531-536) and the sub-test "linked worktree writes the main checkout only" of `test_risk_prompt` (:604-609). Flip case (m) of `tests/test_advisor_matrix.sh` (:241-248) and add one sub-case.
- Rationale: `make_worktree` (:132-144) gives a main checkout and a linked worktree, each with a state file at `risk: normal`. The matrix case runs the script inside a real `git worktree` of `$proj`, so the main and worktree files differ. At base the matrix case gives `advisors: both (plan, risk high)`. With the new rule, `plan-low` maps to `aset=none` (line 167), so the line is `advisors: none (plan, risk low)`.
- Other readers checked: `tests/test_advisor.sh`, `tests/test_advisor_config.sh` and `tests/test_advisor_waive.sh` run the script in a main checkout only, so they stay green. No other script, hook or statusline file reads `risk` (`statusline/st-statusline.sh:57` uses the common dir for the autonomous folder only).

## R4. Stack data in st-ui-ux

- Decision: keep `flutter` only. In `core.py`: `STACK_CONFIG` (:98-121), `STACK_CURRENT_VERSIONS` (:145-156), `STACK_CURRENT_APPLICABILITY` (:158-181) and `_STACK_QUERY_NAMES` (:183-202) keep their `flutter` entry only. Remove `WEB_STACK_CURRENT_MAJORS` and `WEB_STACKS` (:132-143), `LEGACY_ONLY_STACKS` (:157), the legacy check (:911-912), the `threejs` branch (:926-929), the `shadcn` base filter (:965-982, up to the `return matches_base, ...` line, so `_stack_row_filter` ends with `return status_filter, variant`; `_exact_stack_identifier` at :985-995 stays) and `_legacy_successor_guidance` (:998-1010). Its call at :1026-1027 becomes `exact = _exact_stack_identifier(rows, query, row_filter)`.
- Rationale: `flutter.csv` has 52 rows, all `active`. The Flutter entries of `STACK_CURRENT_VERSIONS` and `_STACK_QUERY_NAMES` are live: a query such as "flutter 2" sets `legacy-unavailable` (:956-957). `STACK_CURRENT_APPLICABILITY` has no reader; G5 keeps Flutter in each stack table, so it keeps one row. `WEB_STACKS` has no reader. No file outside `core.py` names these tables.
- `react` is also a domain (`react-performance.csv`) and stays: `core.py:73`, `:214`, `:238`, `:599`, `:638`, `search.py:10`, `SKILL.md:154`. So no task greps for the bare word `react` or `nextjs`.
- Refusal: `search.py:111` builds `--stack` choices from `AVAILABLE_STACKS`, so argparse refuses a removed stack with `invalid choice` and exit 2. `search_stack` returns `{"error": "Unknown stack: ..."}` for an import caller (:1015-1016). No new error code (G4).
- Check query: `python3 -B skills/st-ui-ux/scripts/search.py "const widget rebuild" --stack flutter --json` gives count 3 today. `--stack react` exits 0 today, so the refusal check is red at base and the Flutter check is a guard. Run with `-B`, so no `__pycache__` folder appears. `-I` also works: `search.py` adds its own folder to `sys.path`, so `from core import` still loads. The script keeps its caches in memory only (`core.py:359-364`), so it writes no file.

## R5. Text and pins of st-pr

- Decision: replace step 4 of "1. Scope" (`skills/st-pr/SKILL.md:18-21`) and the `new` line of step 6 (:89) with the text of E1 and E2 in plan.md. `tests/test_pr_skill.sh` gets one heredoc row per new pin.
- Rationale: `tests/test_pin_unique.sh` rules for a prose pin in `skills/`: at most 5 words, on exactly one line of the file, logged by one test file only. Each new pin is free today (`grep -c` gives 0 for each). `tests/test_test_scope.sh` fails on any skill line with `full suite` or `full test suite` other than the allowed ones, so the new text uses neither. `tests/test_on_demand.sh:61` fails on a `` `st-x` (`stratum: `` form, so the new text has none. `workflows/pr.js` has no step 4 logic (G8).
- Readers of `skills/st-pr/SKILL.md`: `tests/test_pr_skill.sh`, `tests/test_test_scope.sh`, `tests/test_on_demand.sh`, and the glob readers `tests/test_lane_steps.sh` and `tests/test_triage_rules.sh`.

## R6. Removals

- Decision: delete `docs/lessons.md`, the folder `specs/003-session-mods/spikes/` (it holds the 10 tracked files and no other file), and `DESIGN.md:334-338` (the blank line before `## 7. Project Pool move` and the section). The file then ends with the D25 line.
- Rationale: no test, script, skill or harness model file reads them. `tests/test_inspect.sh:172` is a negative grep and stays green. `DESIGN.md:7` stays.
