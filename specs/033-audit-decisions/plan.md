# Implementation Plan: Audit decisions of issue 143

**Branch**: `stratum-143` | **Date**: 2026-12-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/033-audit-decisions/spec.md`

## Summary

Four user decisions, one behavior change. D164: the phase hook saves `risk` in its own checkout's `.stratum/state.json`, and `st-advisor.sh` reads it from there (G1 to G3). D166: st-pr step 4 counts only PRs of this repository and the asked base, names the others, and opens a new PR after a merged one with no question, or stops when the branch has nothing new after that PR (G7, G8). D162: st-ui-ux keeps only the Flutter stack and loses the dead code of the other 21 (G4 to G6). D161: `docs/lessons.md`, the 10 spike files and DESIGN.md section 7 go. Round 3, after the #153 merge, adds D159 (README front door and `docs/commands.md`), D167 (Linux only), the D164 harness label and W9 (the push as a Bash command of its own). Facts and line numbers are in [research.md](research.md).

## Technical Context

**Language/Version**: Python 3 (hook, st-ui-ux scripts, unittest), Bash (advisor script, shell tests), Markdown (skills, DESIGN.md)

**Primary Dependencies**: none new. `git` for the worktree tests, `gh` named in st-pr text only.

**Storage**: `.stratum/state.json` per checkout (key `risk`, values `high`, `normal`, `low`, `none`). No shape change.

**Testing**: `python3 tests/test_phase_hook.py`, `bash tests/<name>.sh`, `tests/test_pin_unique.sh` for prose pins

**Target Platform**: Linux shells that run the Claude Code plugin (D167: tested on Linux only)

**Project Type**: Claude Code plugin (skills, hooks, scripts)

**Performance Goals**: N/A

**Constraints**: change only the files of the brief's Owns list and `specs/033-audit-decisions/`. No new file under `scripts/`, `hooks/`, `skills/`, `agents/`, `procedures/` or `statusline/`. No change to `.claude-plugin/plugin.json`. No push. No Bash command holds the two git words of a push.

**Scale/Scope**: 43 files, the Owns list of the brief: 4 code files, 4 test files, 3 skill and doc files, 32 deleted files (21 stack files, 10 spike files, `docs/lessons.md`)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- No `.stratum/constitution.md` exists in this repo, so no constitution gate applies. The brief's rules R1 to R6 act as the gates.
- `spec.md` has no `Program:` line, so no program file was read.
- R1 (Owns list only): every task below touches only Owns files. Two stale labels outside the list go to the Open line of `result.md` (finding F1 of the plan report).
- R2 (no version change), R3 (no push), R6 (no new file under the code folders): no task adds a file or touches `plugin.json`.
- Test first: FR-001 to FR-004, FR-006, FR-007 and FR-008 each have a test task that is red at base before the task that builds it. FR-005 and FR-009 change only doc text and delete files. No test file in the Owns list covers DESIGN.md or deleted files, so the check is the `Test:` line of their task. It is red at base too. FR-010 is the final task.
- Post-design re-check: pass.

## Design

### US1. Risk per checkout (FR-001 to FR-005)

- `hooks/st-phase.py`: keep lines 119-121 (`found`, `said`, `risk = [...]`: later code reads all three). Replace lines 122-141, from `if risk:` to `save(top, other)`, with:
  ```python
      if risk and state is not None:
          state["risk"] = risk[-1].lower()
  ```
  Delete `import subprocess` (line 5). Line 98 `cwd = d = data.get("cwd") or os.getcwd()` becomes `d = data.get("cwd") or os.getcwd()`.
- `scripts/st-advisor.sh:140`: `sf=$main/.stratum/state.json` becomes `sf=$(project_root)/.stratum/state.json` (fix 7ed7742; first built relative to the folder, which missed the risk from a subfolder). Round 4 (G14): one `top=$(project_root)` gives both `$top/.stratum/advisor.json` (else the main checkout's file) and `$top/.stratum/state.json`.
- `DESIGN.md` (E3). Swap words only, with no reflow, because other tests pin DESIGN.md lines:
  - line 210: `` `st-advisor.sh` reads `risk` from the main checkout's file. `` becomes `` `st-advisor.sh` reads `risk` from the same checkout's file. `` The row keeps the `| ... | own | ... |` form that `tests/test_local_files.sh:5` reads.
  - line 285: `` It writes `risk` to the main checkout's file from a `` becomes `` It writes `risk` to its own checkout's file from a ``.

### US2. st-pr existing PRs (FR-006)

E1. Step 4 of "1. Scope" in `skills/st-pr/SKILL.md` (lines 18-25 as fix 790234b built them). The `gh pr list` call adds `headRefOid` to its JSON fields and returns the newest first. The rules:
- Only a PR whose `baseRefName` is the asked base counts for the questions below. Each other PR gets one line: number, base, state. st-pr leaves it alone.
- An open PR of the base: ask the user: update it in place (recommended) or close it and open a new one.
- No open PR, and the newest PR of the base is closed: ask the user: reopen it and rewrite its body (keeps review threads) or open a new one.
- No open PR, and the newest PR of the base is merged: when HEAD is that PR's `headRefOid`, stop and tell the user the branch has nothing new after the merge. Otherwise open a new PR without asking about the merged one.
- No PR of the base: open a new PR.

E2. Step 6 of `skills/st-pr/SKILL.md` (lines 93 and 96 as fix 790234b built them). The `new` line also covers the case after a merged PR, with the same `gh pr create` command. A `close and new` line runs `gh pr close <n>`, then the new command. No command of the other lines changes.

New pins in `tests/test_pr_skill.sh`: the `033-FR-006` rows and the gone checks. The phrases live only in that file, so this plan lists their names. Each phrase is at most 5 words and is on exactly one line of the skill after E1 and E2.
- Rows of the first build (ten): newest first, base only, other bases, other line, left alone, closed, merged, merged no ask, none, step 6 new.
- Rows added by fix 790234b: count list, squash head, squash stop, close cmd.
- Gone checks: old step 4 gone, old closed line gone.

The new text holds no `full suite` and no `full test suite` (`tests/test_test_scope.sh`), and no `` `st-x` (`stratum: `` form (`tests/test_on_demand.sh:61`). `workflows/pr.js` does not change.

### US3. Flutter stack only (FR-007, FR-008)

- Delete the 21 files `skills/st-ui-ux/data/stacks/{angular,astro,avalonia,html-tailwind,javafx,jetpack-compose,laravel,nextjs,nuxtjs,nuxt-ui,react,react-native,shadcn,svelte,swiftui,threejs,uno,uwp,vue,winui,wpf}.csv`. Keep `flutter.csv`.
- `core.py`: as research R4. The four stack tables keep only `"flutter"`. Remove `WEB_STACK_CURRENT_MAJORS`, `WEB_STACKS`, `LEGACY_ONLY_STACKS`, the two `LEGACY_ONLY_STACKS` lines in `_stack_query_requests_legacy`, the `if stack == "threejs":` branch, the `shadcn` part of `_stack_row_filter` (it ends with `return status_filter, variant`) and `_legacy_successor_guidance`. Its call becomes `exact = _exact_stack_identifier(rows, query, row_filter)`. Do not touch the `react` domain.
- `search.py`: docstring lines 11-12 become one line, `Stacks: flutter`. Line 111 does not change.
- `SKILL.md` (E5):
  - :3 and :8 `and 22 stacks.` / `and 22 technology stacks.` become `and the Flutter stack.` Keep `Deprecated: kept only for Flutter` (pin U1).
  - :55 `3. **Known implementation stack** → use `--stack`;` becomes `3. **Flutter project** → use `--stack flutter`;`. The rest of the line stays.
  - :61 the example `"chip badge overflow nowrap" --stack html-tailwind` becomes `"row overflow expanded" --stack flutter` (as commit 90bed50 built it; count 3 today).
  - :73 the bullet becomes `- **Stack**: only Flutter has stack data. Use `--stack flutter` when the project has `pubspec.yaml`. For any other project, skip the stack search.`
  - :163 `--stack <stack>` becomes `--stack flutter`.
  - :166 becomes `**Available stacks:** `flutter`. Use it only for a Flutter project (Step 1).`
  - :179 `(stack detected as Next.js from `package.json`)` becomes `(Flutter project, from `pubspec.yaml`)`.
  - :189 `"suspense streaming bundle" --stack nextjs` becomes `"const widget rebuild" --stack flutter`.
  - :203 becomes `- Pass `--stack flutter` in a Flutter project for implementation-specific guidance`.
  - :173 and :201 say "domain/stack" with no stack name: no change.
  - :154 names the `react` domain, which stays: no change.
  - :217 says `references/pro-rules.md` is scoped to "iOS/Android/React Native/Flutter". It describes that reference file, which does not change, not the stack search: no change.
- `tests/test_screen_rules.sh`, before `exit $fail`, two checks (G6). Use `python3 -B`, so no `__pycache__` folder appears:
  - "D162 flutter stack search finds rows": `python3 -B "$root/skills/st-ui-ux/scripts/search.py" "const widget rebuild" --stack flutter --json` exits 0 and gives JSON with `count` above 0. A search error, a JSON error or count 0 is FAIL. Guard: green at base.
  - "D162 removed stack refused": the same query with `--stack react` exits non-zero, its stderr and stdout hold `invalid choice` and no `Traceback`. Red at base (exit 0 today).

### US4. Removals (FR-009)

- `rm docs/lessons.md` and `rm -r specs/003-session-mods/spikes` (the folder holds the 10 tracked files and nothing else). No `git rm`: the commit stages the deletions by exact path.
- `DESIGN.md`: delete lines 334-338 (the blank line, `## 7. Project Pool move`, the blank line and the two text lines). The file ends with the D25 line and one newline. Line 7 stays.

### Round 3. Front door, Linux line, harness label, push alone (FR-011 to FR-014)

- `README.md`: install, `st-init`, the first task and a next-step line come first. The requirements (with the Linux line) and the by-hand update move to `## Requirements and updates` after `## Use`. `### Commands` holds the one link to `docs/commands.md` (G11b).
- `docs/commands.md`: the Skills and Agents tables, word for word, except the ponytail row, which names each skill in full.
- Tests that read a moved row now read `docs/commands.md`: `tests/test_inspect.sh`, `tests/test_no_frontend_design.sh`, `tests/test_model_files.sh`, `tests/test_research.sh`, `tests/test_advisor_config.sh` and `tests/test_screen_rules.sh`. The negative checks in `tests/test_inspect.sh`, `tests/test_screen_rules.sh` and `tests/test_triage_rules.sh` read both files. New checks in `tests/test_inspect.sh` cover the skill and agent names, the one link, the order and the Linux line.
- `docs/harness/model/scripts.c4:121` names its own checkout, and `docs/harness/README.md` is exported again. `tests/test_harness_model.sh` has a `risklabel` check.
- `skills/st-pr/SKILL.md` step 6.1 runs the push alone, and `tests/test_pr_skill.sh` pins it.

## Security note

- US1 changes where the value that picks the reviewers is read. Before, a worktree's risk line overwrote the main checkout's risk, so a worker could lower the reviewers of the main session. After, each checkout writes and reads only its own file. A worktree can still set its own risk, as before. The JSON parse, its error path and the allowed values (`high`, `normal`, `low`, `none`) do not change. The advisor mode file and review records keep their main-checkout paths.
- US2 is text about `gh`, an external service. It adds one write: the step 6 `close and new` line runs `gh pr close <n>` on a PR of this repository and the asked base. That line runs only after the step 5 gate is approved, and only when the user chose "close it and open a new one" in step 4. No other call or write is new: `gh pr list` already ran, and it now also reads `headRefOid`. US2 narrows what st-pr acts on to PRs of this repository and the asked base. A merged PR with no commit after it stops the run before any post.
- No secrets, personal data or access rules change.

## Project Structure

### Documentation (this feature)

```text
specs/033-audit-decisions/
├── spec.md
├── advisor.md
├── decisions.md
├── plan.md
├── research.md
├── quickstart.md
├── tasks.md
└── checklists/
```

No `data-model.md`: the only data is the `risk` key of `.stratum/state.json`, and its shape does not change. No `contracts/`: the interfaces that change are two output lines and one CLI option list, fixed above (advisor first line, `--stack` choices) and checked in [quickstart.md](quickstart.md).

### Source Code (repository root)

```text
hooks/st-phase.py
scripts/st-advisor.sh
skills/st-pr/SKILL.md
skills/st-ui-ux/SKILL.md
skills/st-ui-ux/scripts/core.py
skills/st-ui-ux/scripts/search.py
skills/st-ui-ux/data/stacks/flutter.csv   (kept; 21 others deleted)
DESIGN.md
docs/lessons.md                           (deleted)
specs/003-session-mods/spikes/            (deleted, 10 files)
tests/test_phase_hook.py
tests/test_advisor_matrix.sh
tests/test_pr_skill.sh
tests/test_screen_rules.sh
```

**Structure Decision**: plugin repo at the root, no new folder.

## Complexity Tracking

None.

## Validate

Date: 2026-12-11. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | No new tool or package. Python 3.14.10, git 2.56.1, bash 5.3.20, node 24.14.1 with npx, gh 2.106.1 (named in text only). The full test command exits 0 on a clean clone of HEAD. |
| 2. Test coverage per requirement | CONCERN | F2. In a scratch clone, T001, T002, T006 and T008 fail at base exactly as tasks.md says and pass after T003, T004, T007 and T009. The Flutter guard gives count 0 for `zzzz qqqq`, so it can fail. |
| 3. Breaking changes | PASS | F4, F5. With all of T001 to T010 applied in a scratch clone, the full test command exits 0. No test outside the Owns list pins the old risk rule, a removed stack, DESIGN.md section 7, `docs/lessons.md` or a spike file. |
| 4. Security and privacy | PASS | None. A worktree can no longer lower the main checkout's reviewers. No new `gh` call, no secret, no personal data. |

F2. tasks.md:59 (T006) The 10 new pins prove that the new st-pr text exists, but no check proves that the old step 4 lines are gone (`skills/st-pr/SKILL.md:18` `If a PR exists,` and `:21` `- closed PR: reopen it`). So the FR-006 rule "only a PR of the asked base counts" has no check that can fail. Proved in a scratch clone: E1 plus the 4 old lines passes all 5 tests of T007 and `test_pin_unique.sh`. -> Add one gone check to `tests/test_pr_skill.sh`, in the form of its `create without --draft` check at :68: `! grep -qF 'If a PR exists,'`. It is red with the old lines and green after E1. Goes to st-plan, no user decision.

F4. spec.md:107 names one stale label, tasks.md:141 names three (`docs/harness/model/scripts.c4:121`, `docs/harness/README.md:782` and `:1104`). All three are outside the Owns list, and no test checks the label text against the code. -> Name all three on the Open line of result.md. Optional: make spec.md:107 name all three. Goes to st-plan, no user decision.

F5. Transition. A session that said its `Lane:` line before this change has its risk in the main checkout's file only. After the change, that worktree's advisor prints `risk not set: normal`, and the main checkout keeps the worktree's old level until a main session says its `Lane:` line again. No migration. Rollback: revert the commits. -> No change. Say the `Lane:` line again after the update. No user decision.
