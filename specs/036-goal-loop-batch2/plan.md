# Implementation Plan: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Branch**: `stratum-160` | **Date**: 2026-12-15 | **Spec**: [spec.md](spec.md) | **Decisions**: [decisions.md](decisions.md) G1 to G16

## Summary

Four small parts, each test first:

1. S-P3 (US1): `st-worker.sh wait` prints a `progress` digest at its bound, keeps a stall count beside the monitor's beat file, and ends with `state stalled` (exit 8) or `state budget` (exit 9, `--deadline`). The monitor maps them to two new ends; the orchestrator shows the user and never stops the worker.
2. S-P7 (US2): `st-goal-check.sh review-goal` prints a `/goal` line; `review` prints `REVIEW PASS <run> <sha>` only when the newest `st-advisor.sh review` record matches the current `base..HEAD` diff and has no open HIGH or CRITICAL. `st-build` gets a short "Review-fix goal" section.
3. Owns fix (US3): `owns()` starts the list only on a line that starts with `Owns:`.
4. Scratch rule (US4): the git guard lifts an `ask` for local git in the session's own scratchpad repo. Every deny stays.

Exact strings: [contracts/interfaces.md](contracts/interfaces.md). Files and rules: [data-model.md](data-model.md). Readings of the decisions: [research.md](research.md).

## Technical Context

**Language/Version**: bash 5 (`scripts/`), Python 3 stdlib (`hooks/st-git-guard.py`), git 2.56.1 (checked).

**Primary Dependencies**: herdr (stubbed in tests), jq, git. No new dependency.

**Storage**: files only. `<beat file>.progress` (monitor folder), the review record that `scripts/st-advisor.sh` writes (read only).

**Testing**: `bash tests/test_st_worker.sh`, `bash tests/test_worker_rules.sh`, `bash tests/test_goal_check.sh`, `python3 tests/test_git_guard.py`, plus the text tests that grep each edited skill or doc.

**Target Platform**: Linux and macOS shells, local and saved herdr machines.

**Project Type**: Claude Code plugin (scripts, hooks, skills, agents).

**Performance Goals**: no new wait. `wait` adds one pane read and one worktree read per bound (9 minutes), and one more at the start with `--beat` when no count is kept.

**Constraints**: `scripts/st-advisor.sh` and `hooks/st-approve.py` do not change. The monitor's `wait ... --beat <f> --deadline <n>` call passes `monitor_folder_of` as is (`hooks/st-approve.py`, flags in pairs, `MONITOR_CHARS` allows digits). No code comments except a `ponytail:` marker.

**Scale/Scope**: 4 parts, 12 owned files.

## Constitution Check

There is no `.stratum/constitution.md` and no app `ORDINANCE.md` in this project. The spec has no `Program:` line, so no program decisions file was read. Gates: the spec's FRs and decisions G1 to G16. The plan follows each of them, and none is broken. Post-design check: still no violation.

## Security notes

- **Owns list (access rule, US3)**: `.stratum/approve/owns` is what the approve hook lets an autonomous worker commit. The fix narrows the parse: a prose line can no longer add paths. A task file whose Owns paths sit only inside a tasks.md task line now fails closed with the existing line `The task has no Owns: paths. Autonomous mode needs them.` (G1).
- **Git guard scratch rule (access rule, US4)**: it lifts only `ask`, never a deny, and only for the closed local subcommand list of G14 when the target's top folder and git common folder both resolve (realpath) inside the calling session's scratchpad (G13). The scratchpad is computed from the hook's `session_id` (G12). It must be a real folder owned by the user, with no symlink in its path, else the rule is off. A line the guard cannot parse is lifted only under G15. A push, fetch, clone, remote, submodule or worktree command, `-c alias.*`, `--git-dir`, `--work-tree`, `env -C` or a `GIT_*=` word keeps the normal decision. Known limit: the folder naming follows Claude Code 2.1.337 (checked live: session `1d683a19-7e48-4e95-9275-8618e1bdaf4b` gives `/tmp/claude-1000/s/227096066002/scratchpad`). A later naming only turns the rule off (`ponytail:` marker).
- **Review receipt (US2)**: the receipt proves the record file, not that Codex ran. A session can edit the record by hand (G9, known limit). A record that is a symlink, or sits under a symlinked `.stratum/advisor` folder, gives no receipt. No Codex call in tests.
- **Stall count file (US1)**: it lives beside the beat file in the monitor's folder, outside the worker's worktree (G4). A symlink or junk at that path counts as no count and is replaced, never followed.
- No secrets, personal data or minors' data. No external service is added. The worktree read for the digest uses `git --no-optional-locks`, so it never takes the worker's index lock.

## Project Structure

### Documentation (this feature)

```text
specs/036-goal-loop-batch2/
├── spec.md, decisions.md   (Define)
├── plan.md                 (this file)
├── research.md
├── data-model.md
├── contracts/interfaces.md
├── quickstart.md
└── tasks.md
```

### Source Code (repository root)

```text
scripts/st-worker.sh          US1 wait, US3 owns()
scripts/st-goal-check.sh      US2 review, review-goal, needs-user r- runs
hooks/st-git-guard.py         US4 scratch rule
agents/st-monitor.md          US1 ends stalled and budget, --deadline
skills/st-worker/SKILL.md     US1 run deadline and the two ends, US3 Owns line rule
skills/st-build/SKILL.md      US2 Review-fix goal section
README.md                     US4 one line in the Git guard paragraph (G16)
tests/test_st_worker.sh       US1, US3 rows
tests/test_worker_rules.sh    US1, US3 pins
tests/test_goal_check.sh      US2 rows and st-build pins
tests/test_git_guard.py       US4 rows
```

**Structure Decision**: edit the files in place. No new source file. `docs/commands.md` gets no change (research R9).

## Complexity Tracking

None.
