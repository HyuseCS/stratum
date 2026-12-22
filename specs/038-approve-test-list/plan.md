# Implementation Plan: Approve-hook test allow list (issue #161 P3, L5)

**Branch**: `stratum-161_p3` | **Date**: 2026-12-22 | **Spec**: [spec.md](spec.md)

**Input**: `specs/038-approve-test-list/spec.md`, `decisions.md` (D1 to D13; D10 and D11 changed by D12), `.stratum/161-plan.md` section P3 inputs 2 to 5 (input 1 overruled by D12).

## Summary

Three gaps let a non-test command get an approval in autonomous build mode. This plan closes each with the smallest change in the code that exists:

1. US1. `hooks/st-approve.py` `request()` sends a non-commit Bash request only when the command is the stored test command, word for word or in the fixed test lock form (C1, C2). `scripts/st-worker.sh` stores `--test` in `<worktree>/.stratum/approve/test` at `start`, `adopt` and `followup`, and `goal` checks it (C5, C6). Lock 2 already keeps the worker out of that file. New pins prove it, and a mutation test proves that the pins go red without lock 2 (FR-006, D12 condition).
2. US2. `commit_check()` drops a commit request when a segment does not start with `git` (C3).
3. US3. `st-worker.sh answer` refuses a one-time yes on a permission dialog of an autonomous worker (C6).

Docs, the worker skill, the monitor agent and the harness model change to "only the worker's test command" (C8 to C12).

## Technical Context

**Language/Version**: Python 3 (hook, stdlib only; 3.14.10 here), Bash (`scripts/st-worker.sh`), Markdown, LikeC4 DSL.

**Primary Dependencies**: none new. `shlex` (stdlib) through the existing `shell_tokens()`. likec4 1.60.0 through `npx` only to rebuild `docs/harness/README.md`, as `tests/test_harness_model.sh` does.

**Storage**: one new file per worker, `<worktree>/.stratum/approve/test` (data-model.md E1). The `dropped` line gets two new rules (E2).

**Testing**: `python3 tests/test_approve_hook.py` (unittest), `bash tests/test_st_worker.sh` (fake herdr, ssh and git), `bash tests/test_worker_rules.sh` and `bash tests/test_on_demand.sh` (text pins), `bash tests/test_pin_unique.sh`, `bash tests/test_harness_model.sh`, plus `tests/test_lane_steps.sh`, `tests/test_lock_rules.sh` and `tests/test_state.sh` because they grep `skills/st-worker/SKILL.md`.

**Target Platform**: Linux and macOS shells that run Claude Code and herdr (PC and laptop).

**Project Type**: Claude Code plugin (hooks, scripts, skills, agents).

**Performance Goals**: none. The hook adds one small file read and one `shlex` pass per Bash permission request.

**Constraints**: the hook must never answer `deny` on a PermissionRequest (FR-008). No guard of today is removed (FR-013). README edits stay in the autonomous build mode bullet (a parallel branch edits README.md lines 90-91 and 259).

**Scale/Scope**: 2 code files, 7 doc and model files, 4 test files. No NEEDS CLARIFICATION left (research.md R1 to R12).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- This project has no `.stratum/constitution.md` and no `apps/*/ORDINANCE.md`. No constitution gate applies. Pass.
- spec.md has no `Program:` line, so no program decisions apply.
- Decisions followed: D1 to D9, D12 and D13. D10 and D11 are history (changed by D12): no runner list and no shape check.
- Re-check after Phase 1: the design adds no runner list, no new option other than `adopt --test` (D1), and no deny answer. Pass.

## Security notes

The feature touches access rules (the approve channel, lock 2 and the dialog answer path). It touches no sign-in, no secrets, no personal or minors' data and no external service.

- S1. Access rule narrowed (FR-005, FR-007, FR-008). Fail closed: no stored test, an empty one or a two-line one gives no request. The never list and the path check still run first, so a stored test can never approve a never-list action (US1 scenario 9). The hook only stays silent; it never denies (the prompt goes to the user).
- S2. Integrity of the stored test (FR-006, D12, D13). The worker must not write `.stratum/approve/test`. Lock 2 does this by text match today. New pins TL8 cover Edit, Write, MultiEdit, NotebookEdit and Bash writes (redirect, `tee`, `cp`, `mv`, `sed -i`, `rm`). TL9 runs the same pins against a copy of the hook whose `lock2` returns `False` and expects no deny, so a removed guard turns the suite red. Known limit (D13, written in README): a path built at run time gets past lock 2.
- S3. Commit path narrowed (FR-009). Each segment must start with `git` as its first word. This closes `make x && git commit`, `env git commit` and a worker-made `./git` script (research.md R4).
- S4. Dialog path closed (FR-010). `answer` refuses a one-time yes when the worktree has `.stratum/approve`, local and remote. The check fails closed: no worker found, or a remote check that does not run, gives no key. "No" and the rerun text are unchanged.
- S5. Assumption (D8): the allow list limits the command line, not the code it runs. A worker can edit its own test file and then run the allowed test. The review checks that.
- S6. FR-013: no guard is removed. Edit requests, the never list, lock 2 and the commit checks of today stay. Only FR-009 makes the commit check stricter.

## Project Structure

### Documentation (this feature)

```text
specs/038-approve-test-list/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/interfaces.md
├── decisions.md
├── checklists/
└── tasks.md
```

### Source Code (repository root)

```text
hooks/st-approve.py                              US1 C1 C2, US2 C3
scripts/st-worker.sh                             US1 C5 C6 C7, US3 C6
tests/test_approve_hook.py                       US1 TL1-TL9, US2 segment rows
tests/test_st_worker.sh                          US1 TW1-TW13, US3 TW14-TW16
tests/test_worker_rules.sh                       US1 W15, W3b, TD1-TD10; US3 K15, TD11-TD13
tests/test_on_demand.sh                          US1 #153 adopt usage pin
README.md                                        C8 (autonomous build mode bullet only)
skills/st-worker/SKILL.md                        C9
agents/st-monitor.md                             C10
specs/022-worker-monitors/contracts/monitor-agent.md   C10 (same text, pin D1)
specs/010-workflow-overhaul/spec.md              C11
docs/harness/model/data.c4, hooks.c4, scripts.c4 C12
docs/harness/README.md                           rebuilt by likec4 export
```

**Structure Decision**: three file lanes. Hook lane: `hooks/st-approve.py`, `tests/test_approve_hook.py`. Worker lane: `scripts/st-worker.sh`, `tests/test_st_worker.sh`. Docs lane: every other file above. US1 touches all three lanes; US2 only the hook lane; US3 the worker and docs lanes. So US2 and US3 run at the same time after US1.

## Code rules for builders

- Smallest change. Reuse `shell_tokens()`, `bash_ok()`, `drop()`, `LOCK`, `find_worker`, `rx`, `stop`, `fail`.
- No explanatory comments in code. Match the style around the change.
- A known shortcut gets `# ponytail: <limit>, <when to upgrade>` (Python) or the same after `#` in Bash.
- No `Test:` line and no command a builder runs may name `.stratum/approve`, `.stratum/autonomous`, `.stratum/worker`, or `st-worker.sh` with a control word: lock 2 denies those in a worker session. Tests write those paths from inside the test file.
- Do not mix a heredoc and `git ... commit` in one Bash command: the git guard denies it.

## Complexity Tracking

None.
