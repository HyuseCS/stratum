# Implementation Plan: Approve-hook test allow list (issue #161 P3, L5)

**Branch**: `stratum-161_p3` | **Date**: 2026-12-22 | **Spec**: [spec.md](spec.md)

**Input**: `specs/038-approve-test-list/spec.md`, `decisions.md` (D1 to D18; D10 and D11 changed by D12), `.stratum/161-plan.md` section P3 inputs 2 to 5 (input 1 overruled by D12).

## Summary

Three gaps let a non-test command get an approval in autonomous build mode. This plan closes each with the smallest change in the code that exists:

1. US1. `hooks/st-approve.py` `request()` sends a non-commit Bash request only when the command is the stored test command, word for word or in the fixed test lock form (C1, C2). `scripts/st-worker.sh` stores `--test` in `<worktree>/.stratum/approve/test` at `start`, `adopt` and `followup`, and `goal` checks it (C5, C6). Lock 2 already keeps the worker out of that file for a path in one word; it also gets the split-name rule of D14 and D17, the real-path check of D16 and the `$'` rule of D18 (C3b). New pins prove it, and a mutation test proves that the pins go red without lock 2 (FR-006, D12 condition).
2. US2. `commit_check()` drops a commit request when a segment does not start with `git` (C3).
3. US3. `st-worker.sh answer` refuses a one-time yes on a permission dialog of an autonomous worker (C6).

Docs, the worker skill, the monitor agent and the harness model change to "only the worker's test command" (C8 to C12).

## Technical Context

**Language/Version**: Python 3 (hook, stdlib only; 3.14.10 here), Bash (`scripts/st-worker.sh`), Markdown, LikeC4 DSL.

**Primary Dependencies**: none new. `re`, `os.path` and `fnmatch` (stdlib, already imported by the hook). likec4 1.60.0 through `npx` only to rebuild `docs/harness/README.md`, as `tests/test_harness_model.sh` does.

**Storage**: one new file per worker, `<worktree>/.stratum/approve/test` (data-model.md E1). The `dropped` line gets two new rules (E2).

**Testing**: `python3 tests/test_approve_hook.py` (unittest), `bash tests/test_st_worker.sh` (fake herdr, ssh and git), `bash tests/test_worker_rules.sh` and `bash tests/test_on_demand.sh` (text pins), `bash tests/test_pin_unique.sh`, `bash tests/test_harness_model.sh`, plus `tests/test_lane_steps.sh`, `tests/test_lock_rules.sh` and `tests/test_state.sh` because they grep `skills/st-worker/SKILL.md`, and `python3 tests/test_git_guard.py` and `python3 tests/test_phase_hook.py` as hook regression checks (T001, T014, quickstart Q1).

**Target Platform**: Linux and macOS shells that run Claude Code and herdr (PC and laptop).

**Project Type**: Claude Code plugin (hooks, scripts, skills, agents).

**Performance Goals**: none. The hook adds one small file read and one text compare per Bash permission request, and one more word scan plus one `realpath` per word for each worker-session Bash call in lock 2.

**Constraints**: the hook must never answer `deny` on a PermissionRequest (FR-008). No guard of today is removed (FR-013). README edits stay in the autonomous build mode bullet (a parallel branch edits README.md lines 90-91 and 259).

**Scale/Scope**: 2 code files, 9 doc and model files (8 edited, `docs/harness/README.md` rebuilt), 4 test files. No NEEDS CLARIFICATION left (research.md R1 to R13).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- This project has no `.stratum/constitution.md` and no `apps/*/ORDINANCE.md`. No constitution gate applies. Pass.
- spec.md has no `Program:` line, so no program decisions apply.
- Decisions followed: D1 to D9 and D12 to D18. D10 and D11 are history (changed by D12): no runner list and no shape check.
- Re-check after Phase 1: the design adds no runner list, no new option other than `adopt --test` (D1), and no deny answer. Pass.

## Security notes

The feature touches access rules (the approve channel, lock 2 and the dialog answer path). It touches no sign-in, no secrets, no personal or minors' data and no external service.

- S1. Access rule narrowed (FR-005, FR-007, FR-008). Fail closed: no stored test, an empty one or a two-line one gives no request. The never list and the path check still run first, so a stored test can never approve a never-list action (US1 scenario 9). The hook only stays silent; it never denies (the prompt goes to the user).
- S2. Integrity of the stored test (FR-006, D12, D13, D14, D16, D17, D18, D19, D20). The worker must not write `.stratum/approve/test`. Lock 2 does this by text match today. D14 and D17 widen it to names split across words or parts, and glob and brace parts; D16 adds a real-path check of each word from the hook's cwd (a `cd` or a symlink from an earlier call); D18 denies any command that names `.stratum` and holds `$'`, which closes the ANSI-C escape forms that spell `approve` after a plain `.stratum` (C3b). New pins TL8 cover Edit, Write, MultiEdit, NotebookEdit, Bash writes (redirect, `tee`, `cp`, `mv`, `sed -i`, `rm`), the four D14 forms, the two D16 path forms, the three `$'` forms (D18) and `ls .stratum/*` (D17). TL9 runs the same pins against a copy of the hook whose `lock2` returns `False` and expects no deny, so a removed guard turns the suite red. TL10 pins seven commands that must stay allowed. TL11 pins that the grant lock still denies `echo x > .stratum/*/test`. Known over-match (D17, D18): a commit message that names `.stratum` and `approve`, `autonomous` or `worker` is denied, and so is any command that names `.stratum` and holds `$'`. Known limit (D19, D20, written in README): lock 2 is a text check, not a wall. Shell tricks get past it, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall. The real-path check adds one `realpath` call per word of a worker-session Bash command.
- S2b. Lock form quoting (D15). The lock form is a text compare with the inner part in single quotes, so the outer shell cannot expand `$` or backticks before the inner `bash -c` runs the stored text.
- S3. Commit path narrowed (FR-009). Each segment must start with `git` as its first word. This closes `make x && git commit`, `env git commit` and a worker-made `./git` script (research.md R4).
- S4. Dialog path closed (FR-010). `answer` refuses a one-time yes when the worktree has `.stratum/approve`, local and remote. The check fails closed: no worker found, or a remote check that does not run, gives no key. "No" and the rerun text are unchanged.
- S5. Assumption (D8): the allow list limits the command line, not the code it runs. A worker can edit its own test file and then run the allowed test. The review checks that.
- S6. FR-013: no guard is removed. Edit requests, the never list, lock 2 and the commit checks of today stay. Only FR-009 makes the commit check stricter.
- S7. Version skew (Inspect F4). The new hook reads a store that only the new `st-worker.sh` writes. A worker started or adopted before the update has no `.stratum/approve/test`, so each of its test requests goes to the user (fail closed, FR-007); a `followup --test` or a new `adopt --autonomous --task --test` writes the store. A remote machine that runs an older plugin keeps the old rule (any non-never command is sent) until that machine updates; `start` and `adopt` do not check the remote plugin version. There is no rollback step: to go back, install the older plugin version; a stray `.stratum/approve/test` file does nothing under the old hook.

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
hooks/st-approve.py                              US1 C1 C2 C3b, US2 C3
scripts/st-worker.sh                             US1 C5 C6 C7, US3 C6
tests/test_approve_hook.py                       US1 TL1-TL6, TL8-TL11, US2 segment rows
tests/test_st_worker.sh                          US1 TW1, TW2, TW4-TW13, US3 TW14-TW17
tests/test_worker_rules.sh                       US1 W15, W3b, TD1-TD5, TD7-TD10; US3 K15, TD11-TD13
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

- Smallest change. Reuse `bash_ok()`, `drop()`, `LOCK`, `GLOB`, `find_worker`, `rx`, `stop`, `fail`, and `shell_tokens()` where `commit_check()` already uses it.
- No explanatory comments in code. Match the style around the change.
- A known shortcut gets `# ponytail: <limit>, <when to upgrade>` (Python) or the same after `#` in Bash.
- No `Test:` line and no command a builder runs may name `.stratum/approve`, `.stratum/autonomous`, `.stratum/worker`, or `st-worker.sh` with a control word: lock 2 denies those in a worker session. Tests write those paths from inside the test file.
- Do not mix a heredoc and `git ... commit` in one Bash command: the git guard denies it.

## Complexity Tracking

None.

## Validate

Date: 2026-12-22. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none. Python 3.14.10, bash, jq, node v24.14.1, likec4 1.60.0 in the npx cache, herdr 0.9.5, Claude Code 2.1.353. All 9 T001 test files exit 0 on the base (3bf6ee8). |
| 2. Test coverage per requirement | CONCERN | F5, F6 |
| 3. Breaking changes | CONCERN | F4 |
| 4. Security and privacy | CONCERN | F1, F3 |

F1. spec.md:116, contracts/interfaces.md:103 (C8), data-model.md:17, tasks.md:63 (TL8). Lock 2 also lets through plain commands that build no path at run time. The probe gives `lock2() == False` for `cd .stratum && echo x > approve/test`, `echo x > .stratum/appr*/test` and `echo x > .stratum/{approve,x}/test`. A symlink (`ln -s .stratum s && echo x > s/approve/test`) gets through the same way. The stated limit (D13) names only "a path built at run time", and no TL8 pin covers these forms. This is the D12 condition, but the monitor still checks a request against the test command in its brief. -> User decision: O1, widen lock 2 for the stored test (for example, deny a Bash command that has both a `.stratum` word and an `approve` word), with TL8 and TL9 rows for these forms. O2, keep the code and widen the limit text in spec, README (C8) and data-model to name `cd`, symlink, glob and brace forms.

F3. contracts/interfaces.md:59-60 (C2), tasks.md:58 (TL2). The double-quoted lock form `bash -c "<test>"` matches on the shlex word, but the outer shell expands `$` and backticks before the inner bash parses the result as code. The probe shows `bash -c "pytest $X"` tokenizes to `pytest $X`. `--test` refuses only a line break and `(` `)` (scripts/st-worker.sh:114). The risk exists only when a stored test holds `$`, a backtick or `\`. -> st-plan: accept only the single-quoted form when the test holds one of these characters, or refuse them in an autonomous `--test`.

F4. plan.md:46-55. Version skew is not named. A worker started before the update has no stored test, so after the update every test request goes to the user (fail closed). A remote machine with an older installed plugin keeps today's behavior, so it sends any command, and nothing tells the orchestrator. The plan needs no rollback step (there is no migration, and the old hook ignores the file). -> st-plan: add one line to Security notes and to the README bullet.

F5. tasks.md:164 (T014), quickstart.md:9-19 (Q1). tests/test_git_guard.py and tests/test_phase_hook.py load hooks/st-approve.py (hooks/st-git-guard.py:56-61, hooks/st-phase.py:46-50) but are not run. The names they import do not change. -> st-plan: add both files to T014 and Q1.

F6. spec.md:92 (FR-010), tasks.md:136-139. No pin checks the "rerun text" part of FR-010 for an autonomous worker. TW15 covers only the No key. -> st-plan: add a TW row that sends `--text` to an autonomous worker, or reword FR-010 to the No key only.
