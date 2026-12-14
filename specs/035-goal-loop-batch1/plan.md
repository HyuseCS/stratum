# Implementation Plan: Goal loop batch 1 (issue #160 S-P2, S-P4, S-P5, S-P6)

**Branch**: `stratum-160` | **Date**: 2026-12-14 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/035-goal-loop-batch1/spec.md`, decisions G1 to G14 in [decisions.md](decisions.md)

## Summary

Four small parts, each test first.

- S-P2: the headless `/goal` prompt takes the pane-goal form. The condition needs a Bash call of the exact test command that exits 0 with output ending in a line `PASS`. The start step comes after it, labelled as not part of the condition.
- S-P4: `chkowns` accepts a path in a new folder and refuses the five protected names and a parent that is a symlink in the base commit. A new `chklinks` refuses a parent that is a symlink in the worktree (`adopt`, `followup`). `start --autonomous` refuses a path that another live roster worker owns, and finds that worker's worktree by its branch.
- S-P5: `hooks/st-models.py` denies only on bad JSON, a non-object top level, or a bad entry for the called agent. A bad entry for another key becomes a `systemMessage` warning. `skills/st-model/SKILL.md` and `skills/st-status/SKILL.md`, which run the hook as a file check, show that warning too.
- S-P6: Close step 6 shows a routine shortcut row (`ponytail: <limit>, <when to upgrade>`) as one report line. Other rows keep the fix now or keep question.

Exact strings: [contracts/interfaces.md](contracts/interfaces.md). Research: [research.md](research.md).

## Technical Context

**Language/Version**: Bash 5 (`scripts/st-worker.sh`), Python 3 (`hooks/st-models.py`), Markdown (skills, README)

**Primary Dependencies**: git 2.56.1, jq, Claude Code 2.1.337 (hook `systemMessage` field checked in the installed binary, research R5)

**Storage**: files: `.stratum/approve/owns`, `.stratum/models.json`, roster file

**Testing**: `bash tests/test_st_worker.sh`, `python3 tests/test_model_hook.py`, `bash tests/test_shortcuts.sh`, `bash tests/test_worker_rules.sh` (stubs for herdr, ssh, claude, timeout)

**Target Platform**: Linux and macOS shells that run the plugin (PC and laptop)

**Project Type**: Claude Code plugin (scripts, hooks, skills)

**Performance Goals**: N/A. Headless keeps the 540 s bound and the 30-turn cap.

**Constraints**: no new dependency, no new host, no `.env` edit. The worker changes only the brief's Owns files plus this spec folder.

**Scale/Scope**: about 40 changed lines of product code over 5 files, plus tests

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- `.stratum/constitution.md` does not exist in this repo (base repo, no constitution). No `apps/` folder, so no `ORDINANCE.md`. `spec.md` has no `Program:` line, so no program file is read.
- No project templates (`.stratum/templates/` is missing): the plugin templates are used. `scripts/check-prerequisites.sh` was not run, because `.stratum/state.json` names `specs/009-design-lane`; the feature dir given by the orchestrator is used.
- Gates kept from the brief: test first per part, no full-suite run except the final task T011 (the orchestrator asked for it), no live `/goal` probe by the worker, no file write through a Bash redirect.
- No `[screen]` task: the feature makes no page or view.
- Result: pass. Re-check after Phase 1: pass, no violation, no Complexity Tracking row.

## Design

### S-P2 headless goal (US1, FR-001 to FR-003)

- `scripts/st-worker.sh` `headless`: set `HP` to contract C1. Add the brief fact line C2 to the `printf '%s\n' "- Test command: ..."` list, after `- Run the test command exactly as written, as one Bash call.`. `bound=540` and `turns=30` stay.
- `tests/test_st_worker.sh`: the `claude` stub's `sed` gets a brief path pattern that matches the old and the new prompt (research R6). `h1()` builds `hp` as C1 and checks the C2 fact line.
- `skills/st-worker/SKILL.md` Headless paragraph: the C6 sentences, which say how to print the line and that `<cmd> && echo PASS` is not proven against the allow rule (G11). Pin W50 in `tests/test_worker_rules.sh`. quickstart 4.1 probe B tries that form live.

### S-P4 Owns paths (US2, FR-004 to FR-008)

- `chkowns` in `scripts/st-worker.sh`: keep the glob/absolute/`~`/`./`/`..` test. Remove the `git cat-file -e "$sha:$d"` line. Add, in this order: the deny-list test on `/$p/` for the five names, without letter case (C3, G13), then the commit symlink test (research R1). `chkowns` does not look at the worktree.
- New small function `chklinks` (G9, research R2): over the `O` that `chkowns` parsed, it refuses a parent that is a symlink under `$WT`. It quotes with `printf %q` into locals and never calls `quote()`.
- `adopt`: `[ -z "$auto" ] || chklinks` right after `rx "$L" || fail "$(head -1 "$e")"` (research R3). `followup`: `chklinks` right after its `chkowns`.
- `start`: the overlap loop over `R` after `path=` and before `autoentry` (research R4, G10), only with `--autonomous`. It uses `O` from the `chkowns` call above it. It finds each other row's worktree by branch in `git worktree list --porcelain` and reads that worktree's `.stratum/approve/owns`. Third-machine rows skip with `# ponytail: rows on a third machine are not checked, read them over that machine's ssh if two machines share Owns paths`.
- `skills/st-worker/SKILL.md`: the `--autonomous` stop paragraph becomes C6. Pins W51 to W53.

### S-P5 models hook (US3, FR-009, FR-010)

- `hooks/st-models.py` `main()`: deny when the top level is not an object (as today), else run `problems()` on `{called key: entry}` and on the other keys. Own problems: `deny()`, with the other keys' problems as a `systemMessage` in the same JSON object when there are any (G14). Other problems: `systemMessage` as C4, next to `hookSpecificOutput` when the entry applies, alone otherwise. Keep the 10-line cap for both texts. Keep the `cannot be checked` deny on an exception.
- `README.md` Model overrides: the C6 sentence, pinned in `test_docs_cover_feature`.
- Hook callers (G12, research R8): `skills/st-model/SKILL.md` step 6 and `skills/st-status/SKILL.md` step 7 run the hook as `stratum:st-inspect` and read only a deny. They get the C7 text, so they show a `systemMessage` warning too. Pins go first in `tests/test_model_files.sh`. Both skill files are outside the brief's Owns: the orchestrator approves that commit (T008).

### S-P6 Close shortcuts (US4, FR-011)

- `skills/st-close/SKILL.md` step 6: contract C5. `agents/st-close.md` step 4, `scripts/st-shortcuts.sh` and `skills/st-fast/SKILL.md` stay (research R7). Lesson L10 check: the skills that start the st-close agent are `skills/st-close/SKILL.md` and `skills/st-fast/SKILL.md`. The agent's steps do not change, and st-fast step 8 points at the st-close Shortcuts step.
- `tests/test_shortcuts.sh`: pins scoped to the step 6 range (lesson L3), one line each (lesson L17).

## Security notes

- S-P4 (T003, T004) changes an access rule. The `Owns:` list is what `hooks/st-approve.py` lets an autonomous worker commit with no person. Accepting a new folder widens what a worker may own. The deny list (the five names of `edit_ok`, matched without letter case, G13) and the symlink-parent refusal stop the two ways that widening reaches a protected or outside path. The overlap check stops two live workers from owning one path. It fails closed when the worktree list or an owns file cannot be read. It matches the roster's branch field, which the parser does not check, with an exact string compare in bash, and reads a path from `git worktree list`, so every path is quoted with `printf %q` before it reaches `rx` (rows B11 to B16 use a worktree folder with a space and a literal `$` in its name) (a shell string, run over ssh on a saved machine). Known limits (also in spec.md Assumptions): rows on a third machine are not checked (G5); `adopt` and `followup` add Owns paths with no overlap check, because FR-007 names `start` only; a row's worktree is the one on its branch, so a worker whose worktree is on another branch is not seen.
- S-P5 (T005 to T008) changes a permission decision. The hook still denies when the called agent's own entry is bad, so a bad model or effort never reaches that agent's call. A bad entry for another agent is not applied to this call (only the called agent's entry is read), so letting the call go on applies nothing from the bad entry. The warning text is cut as the deny text is (80-character names, 10 lines).
- S-P2 (T001, T002) changes the prompt of the `claude -p` call, an external service. Argv, allowed tools, bound and turn cap stay. No new data leaves the machine: the prompt holds the test command and a local temp path, as today.
- No secrets, sign-in, personal data or minors' data are touched.

## Project Structure

### Documentation (this feature)

```text
specs/035-goal-loop-batch1/
├── spec.md
├── decisions.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/interfaces.md
└── tasks.md
```

### Source Code (repository root)

```text
scripts/st-worker.sh          # S-P2 HP and fact line, S-P4 chkowns, adopt, start overlap
hooks/st-models.py            # S-P5
skills/st-worker/SKILL.md     # S-P2, S-P4 doc lines
skills/st-close/SKILL.md      # S-P6 step 6
README.md                     # S-P5 doc line
skills/st-model/SKILL.md      # S-P5 caller, step 6 (outside the brief's Owns)
skills/st-status/SKILL.md     # S-P5 caller, step 7 (outside the brief's Owns)
tests/test_st_worker.sh       # S-P2, S-P4
tests/test_worker_rules.sh    # skill pins W50 to W53
tests/test_model_hook.py      # S-P5
tests/test_model_files.sh     # S-P5 caller pins
tests/test_shortcuts.sh       # S-P6
```

**Structure Decision**: single plugin repo, existing files only. `agents/st-close.md` and `docs/commands.md` are in the brief's Owns but need no change (`docs/commands.md` says only that `.stratum/models.json` changes the model). `skills/st-model/SKILL.md` and `skills/st-status/SKILL.md` are outside the brief's Owns: the orchestrator approves the T008 commit (G12).

## Out of scope (G8)

Not edited, for the Open line of `result.md`: `DESIGN.md:163`, `DESIGN.md:278`, `DESIGN.md:333`, `skills/st-fast/SKILL.md:34` (it points at the st-close Shortcuts step, so it may need no change, research R7), `docs/harness/model/hooks.c4:194` (the hook edge says only "model and effort for the Agent call, or a deny with the file errors"; after S-P5 the hook also warns), and `hooks/st-approve.py` `edit_ok` (stays exact-case while `chkowns` is case-blind, G13).

## Breaking changes

- S-P2: a headless test command whose output does not end in a line `PASS` can no longer meet its goal. The run uses its turns and ends without success. Users of `headless` must give a test command or script that prints `PASS` last on success (contract C6, G11). This project's own full test command cannot run headless anyway, because it has `*`.
- S-P4: an `Owns:` path with a protected part in any letter case (for example `.Claude/x`) is now refused, where today a path in an existing folder passed (G13).
- S-P5: a bad entry for another agent no longer blocks a start. A script that relied on the deny as a whole-file check must read the `systemMessage` too (G12 fixes the two skills that do this).

## Complexity Tracking

None.

## Validate

Date: 2026-12-14. Verdict: BLOCKED

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none: git 2.56.1 (`--literal-pathspecs ls-tree` prints `120000` for a symlink parent, `worktree list --porcelain` prints a path with a space and `$` raw), jq 1.8.2, Python 3.14.10, bash 5.3.20, node 24.14.1, Claude Code 2.1.337 (`Warning message shown to the user` is in `/opt/claude-code/bin/claude`); no new dependency |
| 2. Test coverage per requirement | FAIL | F1 |
| 3. Breaking changes | PASS | none: the Breaking changes section covers S-P2, S-P4 and S-P5, the two hook callers are fixed in T008 (G12), and the doc drift is on the G8 list |
| 4. Security and privacy | CONCERN | F2 |

F1. tasks.md:38 The T001 red set is wrong. `tests/test_st_worker.sh:1445` runs `nc NC6 h1`, and `nc` (tests/test_st_worker.sh:1005-1015) runs `h1` on the real script and checks "NC6 real script is green". With the T001 test edits and the base script, the file prints `FAIL H1 claude argv ...`, `FAIL H1 brief facts` and `FAIL NC6 real script is green` (run on a scratch copy). The pipeline gives `H1 NC6`, so `grep -qx 'H1'` fails and the worker stops by the tasks' own rule. The T002 build on the same copy makes all 1183 rows green, NC6 included. -> Change the set to `grep -qx 'H1 NC6'` and name NC6 in "Red at base". st-plan.

F2. tasks.md:81 The overlap match says `grep -qxF` with no `--`. `chkowns` does not refuse a path that starts with `-`, and `grep -qxF "-x.py"` exits 2 (probe), so the match fails and the overlap is missed: the check fails open for that path. -> Write `grep -qxF -- "$p"` in T004. st-plan.
