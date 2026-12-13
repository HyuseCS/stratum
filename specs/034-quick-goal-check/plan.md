# Implementation Plan: Quick goal check

**Branch**: `stratum-160` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/034-quick-goal-check/spec.md`

## Summary

A new script, `scripts/st-goal-check.sh`, prints a receipt line `QUICK PASS <run> <sha>` only for one proven Quick commit. It runs the pinned check through `scripts/st-verify.sh` on a temporary local clone checked out at the exact commit SHA, so files that are not in the commit cannot make it pass. It has four forms: `goal` (prints the goal line), `pass` (the receipt), `ready` (the checks before the edit and before the commit) and `needs-user` (the honest exit). `scripts/st-verify.sh` gets an optional `ST_VERIFY_BASE` so its comment-line rule (D4) runs on the committed change. A new skill file `skills/st-quick/goal.md` holds goal mode, and `skills/st-quick/SKILL.md` gets one pointer line. The harness model and atlas list the new script. A live probe (Goals 1 to 4 of [quickstart.md](quickstart.md)) proves how the `/goal` judge reads the receipt. Facts and probes are in [research.md](research.md). The exact interfaces are in [contracts/](contracts/).

## Technical Context

**Language/Version**: Bash 5.3 (scripts and shell tests), Python 3.14 (`tests/test_phase_hook.py`), Markdown (skill files), LikeC4 DSL and an ES module (harness model and atlas)

**Primary Dependencies**: git 2.56.1 (`clone --no-checkout`, `diff --no-renames`, `check-ref-format`, `merge-base --is-ancestor`, `--end-of-options`), coreutils `mktemp`, `realpath`, `od`, util-linux `setsid` (test only). No new package. For the harness rebuild: `npx -y likec4@1.60.0`, node 24.14.1, and the system-atlas assets at `~/.claude/skills/system-atlas/assets/` (present).

**Storage**: none. The checker writes only its temporary clone under `$TMPDIR` and removes it. `ready` changes no work-tree file, staged entry or ref (like `git status`, git may refresh the stat data in `.git/index`).

**Testing**: `bash tests/test_goal_check.sh` (new), `bash tests/test_verify.sh`, `python3 tests/test_phase_hook.py`, `bash tests/test_harness_model.sh`, and `uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning <file>` (the CI version; shellcheck is not installed on this machine, R10)

**Target Platform**: Linux shells that run the Claude Code plugin

**Project Type**: Claude Code plugin (skills, agents, hooks, scripts)

**Performance Goals**: N/A. One `pass` run costs one local clone plus the check.

**Constraints**: Plain Quick does not change (FR-010). `skills/st-quick/SKILL.md` keeps exactly one `Phase: done` line (`tests/test_phase_hook.py:328-341`). No worktree add, remove or prune (FR-003). The checker exports nothing to the check (FR-009). No `.stratum/` name other than `state.json` in harness code (`c_data`, `tests/test_harness_model.sh:236`). Make hand edits to files only with the Write or Edit tool. The T005 rebuild commands (the `META.buildCmd` line and `npx -y likec4@1.60.0 export markdown docs/harness`) are allowed to write their output files.

**Scale/Scope**: 3 new files (`scripts/st-goal-check.sh`, `tests/test_goal_check.sh`, `skills/st-quick/goal.md`), 4 changed code and test files (`scripts/st-verify.sh`, `tests/test_verify.sh`, `skills/st-quick/SKILL.md`, `tests/test_phase_hook.py`), `README.md` (one line in its "## Tests" block, which `tests/test_inspect.sh:140-143` needs for every `tests/test_*` file), 6 harness files

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- No `.stratum/constitution.md` exists in this repo, so no constitution gate applies. No `apps/*/ORDINANCE.md` exists.
- `spec.md` has no `Program:` line, so no program file was read.
- No task makes a new page or view, so no task is `[screen]`.
- Test first: every FR has a test task that is red at base, placed before its build task (FR map in [tasks.md](tasks.md)). FR-017 uses the existing `tests/test_harness_model.sh`, which turns red as soon as the script exists. T005 checks that red state before it builds.
- Decisions D1 (commit stays `ask`), D3 (a checker-made needs-user line meets the goal), D4 (keep the comment rule) and D5 (Claude Code only) of `docs/audit/synthesis.md` are followed. G1 to G13 of [decisions.md](decisions.md) are followed.
- Post-design re-check: pass.

## Design

### Part 1. `scripts/st-goal-check.sh` (FR-001 to FR-008, FR-011)

The full interface is [contracts/st-goal-check.md](contracts/st-goal-check.md): argument order, every printed line, step names, exit codes and the test anchors. In short:

- `goal <path> <check> <edit>` prints the goal line of [contracts/goal-line.md](contracts/goal-line.md). It pins the caller's top level, branch, base (HEAD), and a new run id.
- `pass <root> <run> <base> <branch> <check> <path>` runs the steps `root`, `branch`, `base`, `commits`, `paths`, `tree`, `copy`, `check`, `copy-head`, `copy-tree`, `copy-removed`, `after-head`, `after-branch`, `after-tree`, stops at the first failed step, and ends with `QUICK PASS <run> <sha>` or `QUICK FAIL <run> <step>`.
- `ready <edit|commit> <root> <base> <branch> <path>` prints `ready <stage>` (exit 0) or `not ready <stage>: <check>` (exit 1). In both stages HEAD must still be the pinned base.
- `needs-user <root> <run> <question>` prints `QUICK NEEDS USER <run> head <sha>: <question>` with the SHA from `git -C <root>`, from any folder.
- Bad input in every form: exit 2, one `refused: <reason>` line, no receipt.

Implementation rules the tests rely on:
- The copy is `copy=$(mktemp -d)` (it honors `TMPDIR`), filled by `git clone -q --no-checkout "$root" "$copy"` and `git -C "$copy" checkout -q --detach "$sha"`, with `$sha` read in pass step 2 (the HEAD read). A `cleanup` function removes it. It runs before the last line, and through `trap cleanup EXIT` plus `trap 'drop_copy; exit 130' INT TERM HUP` on fail and interrupt (R5).
- The check runs as `(CDPATH= cd "$copy" && env -u ST_ROOT ST_VERIFY_BASE="$base" bash "$here/st-verify.sh" "$check" "$path")`. The script uses no `export`. Its own git calls that take a path use `git --literal-pathspecs`, never an exported `GIT_LITERAL_PATHSPECS` (R7).
- Each step check is one line that ends in `|| fail <step>`. `fail` removes the copy, prints `QUICK FAIL $run <step>` and exits 1. The four negative controls of SC-001 edit these exact lines (contract "Test anchors").
- T004 writes the argument validators and the shared checks (symlink path, `realpath` root, branch, clean tree) as functions that return a status and print nothing. Each form keeps its own output and exit decisions (`refused:` and exit 2, `fail <step>`, `not ready <stage>: <check>` and exit 1). T008 reuses these functions for `goal`, `ready` and `needs-user`.

### Part 2. `scripts/st-verify.sh` (FR-009)

[contracts/st-verify-base.md](contracts/st-verify-base.md). Before the check run (line 9): when `ST_VERIFY_BASE` is set, keep its value in a local and `unset ST_VERIFY_BASE`, then resolve it with `git rev-parse -q --verify --end-of-options "<value>^{commit}"`. A failure prints `FAIL bad ST_VERIFY_BASE: <value>` and exits 2, with no `ok` line. The resolved SHA becomes `base` (line 16 keeps its old rule when the variable is not set). The comment scan in `scripts/st-verify.sh` checks the exit of each diff: a tracked `git diff` that does not exit 0, or a `--no-index` diff that exits above 1, prints `FAIL git diff failed: <file>` and exits 1. `export GIT_LITERAL_PATHSPECS=1` stays after the check run (line 15), so a check keeps git patterns (`tests/test_verify.sh:120`).

### Part 3. Goal mode skill (FR-010, FR-012 to FR-016)

- New file `skills/st-quick/goal.md` with exactly the text of [contracts/goal-skill.md](contracts/goal-skill.md). It runs `ready edit` before the agent, the verifier and the shell-write check after it, `ready commit` in the same command as the `stratum:st-git` commit, on every attempt, then the exact `pass` command. `Phase: done` appears on one line only, after a `QUICK PASS` line.
- `skills/st-quick/SKILL.md`: one new line between line 8 (`Plugin root is ...`) and step 1, with a blank line on each side: `` `goal <edit>` or `goal-run`: follow `goal.md` in this folder. `` Steps 1 to 6 do not change. The line holds no `Phase: done`, `st-verify.sh`, `commits the one file`, `st-advisor` or `full suite` text, so the pins of `tests/test_phase_hook.py:328-341`, `tests/test_on_demand.sh:222-223,367` and `tests/test_test_scope.sh:25` keep their counts.

### Part 4. Harness model and atlas (FR-017)

- `docs/harness/model/scripts.c4`: element `st-goal-check-sh = script 'st-goal-check.sh'` with one summary (at most 200 characters, at most 2 sentences) and `path 'scripts/st-goal-check.sh'`, and the relations `scripts.st-goal-check-sh -[runs]-> scripts.st-verify-sh 'pinned check and path in a clone at the commit, with the base'` and `scripts.st-goal-check-sh -[reads]-> stratum.state-json 'allowed as the only unstaged change'`.
- `docs/harness/model/skills-core.c4`: `skills.st-quick -[runs]-> scripts.st-goal-check-sh 'goal, ready, pass and needs-user forms in goal mode'`.
- `docs/harness/atlas/data.mjs`: add `<code>scripts.st-goal-check-sh</code>` to the `how` of the one structure that names `scripts.st-verify-sh` (it reads `scripts/st-verify.sh prints one PASS or FAIL line`), and the counts: `Plugin files mapped` and `the N skill, agent` 111 to 112, `statusline files, N scripts,` and `N shell scripts` 16 to 17.
- Rebuild `docs/harness/atlas/atlas.html` and `docs/harness/atlas/SYSTEM.md` with `META.buildCmd` (`README.md:175`), and `docs/harness/README.md` with `npx -y likec4@1.60.0 export markdown docs/harness`.

### Part 5. Live probe (US3, operator gate)

[quickstart.md](quickstart.md) Goals 1 to 4, run once by the user in a sibling worktree of this repo. Goal 1 is one goal run: its start step is the exact probe text, which lists fakes A to D, then the real `pass` (E); the verdict of each step is read from its `goal_status` record, and no user turn sits between the steps. Goal 2 is the real flow. Goal 3 switches the branch before the paste. Goal 4 pauses with one AskUserQuestion after the verify step, so the user can switch the branch before `ready commit` (R11). Operator gate: Goals 1 to 4 of quickstart.md pass, run once by the user, before the first release (the merge of the stratum-160 PR into main).

## Security note

- Contracts: two command interfaces are new or changed. `st-goal-check.sh` is new ([contracts/st-goal-check.md](contracts/st-goal-check.md)). `st-verify.sh` reads one new variable, and with no variable set its base is as today, while its comment scan changes (no external diff, textconv or color, untracked folders refused, NUL-byte files skipped) and a failing `git diff` now fails the run (fail closed). Tasks T001, T002, T003, T004, T006 and T008 touch these contracts.
- The receipt is a proof line. Every argument is checked for form before any git call that uses it. Paths go to git with `--literal-pathspecs` and after `--`. Revisions go after `--end-of-options` or are 40-hex checked. A path that is or sits under a symlink is refused, so the check cannot be pointed outside the checkout.
- The check is code the user chose. It runs with the user's rights, in the clone, with `ST_ROOT` cleared, and `ST_VERIFY_BASE` goes only to the verifier, which unsets it before the check runs. The user sees it in the goal line before typing `/goal ` and pasting the line. Accepted limits (spec Edge Cases, G11): a SKIP that exits 0 passes, and another outside path in the environment can still reach the checkout. A check can also write to the checkout by an absolute path: `after-head`, `after-branch` and `after-tree` catch a commit, a branch switch or a tracked change, not an untracked file.
- `rm -rf` runs only on the `mktemp -d` path the script made, held in `copy`, and only when it is not empty. Nothing in `<root>` is removed. No worktree is added, removed or pruned. The clone copies no hook from `<root>`. A global `core.hooksPath` of the user still applies to the clone's checkout; the plan does not turn it off. The guard reads only Claude's Bash command text, so the script could do it, but the plan keeps hooks on to respect the guard's policy that hooks must run (`hooks/st-git-guard.py:339-341`, `README.md:247`, R1).
- No secrets, personal data, minors' data, sign-in, access rules or external service. The live probe uses only the local repo.

## Project Structure

### Documentation (this feature)

```text
specs/034-quick-goal-check/
├── spec.md
├── decisions.md
├── advisor.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── st-goal-check.md
│   ├── goal-line.md
│   ├── st-verify-base.md
│   └── goal-skill.md
├── tasks.md
└── checklists/
```

### Source Code (repository root)

```text
scripts/st-goal-check.sh            (new)
scripts/st-verify.sh
skills/st-quick/goal.md             (new)
skills/st-quick/SKILL.md
tests/test_goal_check.sh            (new)
tests/test_verify.sh
tests/test_phase_hook.py
README.md                           (one line in "## Tests")
docs/harness/model/scripts.c4
docs/harness/model/skills-core.c4
docs/harness/atlas/data.mjs
docs/harness/atlas/atlas.html       (rebuilt)
docs/harness/atlas/SYSTEM.md        (rebuilt)
docs/harness/README.md              (rebuilt)
```

**Structure Decision**: plugin repo at the root, no new folder.

## Complexity Tracking

None.

## Validate

Date: 2026-12-12. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | git 2.56.1, bash 5.3.20, Python 3.14.10, node v24.14.1, npx, setsid, od, realpath present. `uvx --offline --from shellcheck-py==0.11.0.1 shellcheck --version` gives 0.11.0 (CI pin, `.github/workflows/ci.yml:45`). likec4 1.60.0 is cached: `bash tests/test_harness_model.sh` is green at base with no SKIP. The atlas build line at base gives byte-equal `atlas.html` and `SYSTEM.md`. |
| 2. Test coverage per requirement | CONCERN | F1, F2, F3, F4 |
| 3. Breaking changes | PASS | `scripts/st-verify.sh` callers: `skills/st`, `st-build`, `st-fast`, `st-quick`, `st-close`, `st-debug`. None breaks: a tracked diff by relative, subfolder or absolute path exits 0, an untracked folder by `--no-index` exits 1 (probed). No stored data, no migration. A dry run with stub new files ran the 16 tests that read a changed folder: only `tests/test_inspect.sh` (README tests) and `tests/test_harness_model.sh` (coverage-scripts, atlas) turn red, both fixed by T004 and T005. `tests/test_pin_unique.sh` pins only name `skills/st-quick/SKILL.md` phrases the new line does not hold. The other 31 test files were not run with the stubs. |
| 4. Security and privacy | PASS | No secrets, sign-in, personal data or external service. Every argument is checked for form before use (probed: `check-ref-format` refuses `HEAD`, `-bad`, `a..b`; `rev-parse -q --verify --end-of-options` refuses `nothex` and empty). `rm -rf` only on the script's own `mktemp -d` path. The check is user code, shown in the goal line before the user types `/goal ` and pastes it. |

F1. tasks.md:44 (T002, case I1) The case never asserts that `<tmp>/mark` appeared before the kill. At base the script is missing (rc 127), so I1 is green, and it stays green if the check never starts. The interrupt cleanup of FR-003 then has no test that can fail. -> st-plan: add `[ -e "$tmp/mark" ]` (after the 10 s wait, before the kill) to the I1 assertions.

F2. tasks.md:44, tasks.md:72 (T002, T006 argument tables) The loop form of `tests/test_verify.sh:50-58` uses `IFS='|' read -r ... <<<"$case"`, which stops at the first newline (probed: `$'x|true\n'` gives `true`). The rows `$'true\n'` and `$'exit 0\n'` then test the `true` and `exit 0` rule, not the newline rule. The rows for a path with a newline (T002), an edit with a newline and a two-line question (T006) are cut to a valid value, so they stay red after a correct build, and T004 and T008 do not own the test file to fix it. -> st-plan: build rows as bash array elements, not `read`, and add one check row whose only defect is the newline, such as `$'grep -q x f.py\ntrue'`, for `pass` and `goal`.

F3. tasks.md:42, tasks.md:44, tasks.md:72 (T001, T002, T006 `Test:`) `! bash <file>` passes when a guard case breaks or the file crashes. For autonomous workers the `Test:` is the only gate. -> st-plan: assert the red set, as T007 does. T001: the `^FAIL` lines are exactly the V1 to V4 labels. T006: no `^FAIL` line has a T002 label.

F4. spec.md:100-103 (FR-012 to FR-015), tasks.md:74 (T007) The goal-run outcomes "no real check: no line", move-up, refused edit and "no" at the commit prompt (US2 scenarios 1 and 3) are proven only by phrase pins in `goal.md`. A pin proves the text is there, not that the run follows it. No script test and no quickstart goal runs them. -> user decision: accept this as a limit of the attended pilot, or add a live goal to quickstart.md (for example "no" at the commit prompt gives a real needs-user line).
