# Feature Specification: Approve-hook test allow list (issue #161 P3, L5)

**Feature Branch**: `stratum-161_p3`

**Created**: 2026-12-22

**Status**: Draft

**Input**: User description: "Issue #161 part P3 (L5): approve-hook test allow list." Brief: `.stratum/brief-161-p3.md` (untracked). Decisions: `decisions.md` D1 to D18 (D10 and D11 are changed by D12).

## Context

In autonomous build mode a worker's permission prompt goes through `hooks/st-approve.py`. For a Bash command that is not a commit, the hook checks only a never list and paths outside the worktree (`bash_ok`, :204-217), so `python3 -c ...`, `node build.js` or `make anything` reach the orchestrator or monitor as a request. The rule "approve only a test or a lint" is prompt text only (README.md:275). Two more paths go around the hook: a commit request skips non-git command segments and the words before `git` (:314-316), and when the hook stays silent the worker pane shows a dialog that `st-worker.sh answer` can still answer with a one-time yes.

This feature closes those three gaps. Widening autonomous mode to more cases (the second half of L5) is out of scope (D9): a subagent build in the main session has no approval channel (`specs/014-prompt-answers/research.md` facts 2, 7 and 8).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Only the round's test command reaches the orchestrator (Priority: P1)

The orchestrator starts an autonomous worker with `--test <cmd>`. When the worker asks to run a non-commit Bash command, the hook sends a request to the orchestrator only when the command is that exact test command, or the same command in the fixed test-lock form. The worker cannot write or replace the stored test command. Any other command gets no request and no answer, so Claude Code shows the prompt and it goes to the user.

**Why this priority**: It is the gap L5 names; until it is closed, the test-or-lint limit is a promise in prompt text.

**Independent Test**: `tests/test_approve_hook.py` feeds PermissionRequest payloads for a worktree with a stored test command; `tests/test_st_worker.sh` checks the store on start, adopt, followup and goal.

**Acceptance Scenarios**:

1. **Given** an autonomous worker whose stored test is `bash tests/test_x.sh`, **When** it runs `bash tests/test_x.sh`, **Then** the hook writes a request.
2. **Given** the same worker, **When** it runs `bash <plugin>/scripts/st-lock.sh -- bash -c 'bash tests/test_x.sh'`, **Then** the hook writes a request.
3. **Given** the same worker, **When** it runs `python3 -c 'print(1)'`, `node build.js`, `bash tests/test_y.sh`, `cd x && bash tests/test_x.sh`, `bash tests/test_x.sh | tail` or the lock form with `--timeout` or `--name`, **Then** the hook writes no request, prints nothing, and writes a `dropped` line with rule `not-test`.
4. **Given** a worktree with no stored test, an empty one, or one of two lines, **When** any non-commit command runs, **Then** no request.
5. **Given** a worker session, **When** the worker tries to write, replace or remove `.stratum/approve/test` with Edit, Write, MultiEdit, NotebookEdit or a Bash command that names the path (redirect, `tee`, `cp`, `mv`, `sed -i`, `rm`), **Then** the hook denies it before it runs. With the lock-2 check removed from the hook, these pins go red.
6. **Given** `start --autonomous`, `adopt --autonomous` or `followup` of an autonomous worker with a `--test` that holds a line break, **Then** the command stops before it changes anything and says why.
7. **Given** a `followup` with a new `--test`, **Then** the stored test is the new one only; the old one no longer gets a request.
8. **Given** an autonomous worker, **When** `goal --test` names a command other than the stored one, **Then** `goal` stops and sends nothing.
9. **Given** the never list or the path check rejects the command, **Then** no request, even when it equals the stored test.

---

### User Story 2 - A commit request holds only git add and git commit (Priority: P1)

A commit request reaches the orchestrator only when every command segment starts with `git add` or `git commit`, with `git` as the first word.

**Why this priority**: Without it, any command chained before a commit (`python3 -c ... && git commit -m x`) goes around the allow list of US1.

**Independent Test**: `tests/test_approve_hook.py` refused-commit cases.

**Acceptance Scenarios**:

1. **Given** an autonomous worker, **When** it runs `git add src/a.py && git commit -m x` for owned files, **Then** a request is written (as today).
2. **When** it runs `make build && git commit -m x`, `bash tests/test_x.sh && git commit -m x`, `env git commit -m x` or `FOO=1 git commit -m x`, **Then** no request and a `dropped` line with rule `segment`.

---

### User Story 3 - A silent hook really means the user answers (Priority: P1)

When the hook sends no request, the worker pane shows a Claude Code permission dialog. For a worker in autonomous mode, `st-worker.sh answer` refuses a one-time yes on any permission dialog, so neither the monitor nor the orchestrator can approve it. The "No" option and the rerun text still work.

**Why this priority**: Without it, a monitor following the normal-mode allow list could approve in the pane what the hook kept out of the channel.

**Independent Test**: `tests/test_st_worker.sh` with a fake pane that shows a permission dialog, with and without `.stratum/approve` in the worktree.

**Acceptance Scenarios**:

1. **Given** a worker whose worktree has `.stratum/approve`, **When** `answer --screen <hash> --keys <yes key>` targets a permission dialog, **Then** it sends nothing and says the user answers it.
2. **Given** the same worker, **When** the key is a plain "No", **Then** it is sent (as today).
3. **Given** a worker with no `.stratum/approve` (normal mode), **When** the key is the one-time yes of an allow-list action, **Then** it is sent (as today).

### Edge Cases

- A test command with quotes: the lock form must hold the stored text in single quotes, with each `'` written as `'\''` (D15). A double-quoted lock form gets no request, because the outer shell would expand `$` and backticks in it.
- A worker that wraps the test (`cd`, a pipe, `2>&1`, `| tail`): no request; the brief tells the worker to run the command word for word (D6).
- A test command that itself hits the never list (for example names `.stratum`): never approved; the user answers.
- A remote worker (`--machine`): the store is written on that machine's worktree, like `owns` and `session` today.
- An adopted session with no brief.md: `adopt --autonomous --test` writes the store; it takes no follow-up round (as today).
- A request that times out (300 s): the dialog shows and US3 keeps it with the user.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: In autonomous mode the worker's test command MUST be stored in `<worktree>/.stratum/approve/test` as one line equal to the `--test` given. `start --autonomous` (local and remote) and `adopt --autonomous` MUST write it; `adopt --autonomous` MUST require `--test`. It is never read from task text (D1).
- **FR-002**: `followup` of an autonomous worker MUST replace the stored test with its `--test`, never append (D1).
- **FR-003**: `goal` of an autonomous worker MUST stop with no prompt sent when `--test` differs from the stored test (D1).
- **FR-004**: `start --autonomous`, `adopt --autonomous` and an autonomous `followup` MUST refuse, before any change, a `--test` with a line break (D1).
- **FR-005**: For a non-commit Bash command, the hook MUST write a request only when the never list and path check pass, and the command equals the stored test exactly, or it is exactly `bash <plugin st-lock.sh> -- bash -c '<stored test>'` with each `'` of the stored test written as `'\''` (D2, D3, D12, D15). There is no runner list.
- **FR-006**: In a worker session the hook MUST deny every Edit, Write, MultiEdit and NotebookEdit of `.stratum/approve/test` and every Bash command that names that path, in one word or with `.stratum` and `approve` in separate words or by a glob or brace part (D14, D17), or by a path that reaches it through a symlink or from the current folder (D16), and every Bash command that names `.stratum` and holds `$'` (D18), and pins MUST show this goes red when the lock-2 check is removed (D12, D13). Known limit (D19, D20): lock 2 is a text check, not a wall. Shell tricks get past it, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall.
- **FR-007**: A missing, empty or multi-line stored test MUST give no request (fail closed) (D1).
- **FR-008**: A non-commit command that FR-005 keeps out MUST get no request and no answer, and the hook MUST write a `dropped` line with rule `not-test`. It MUST never answer "deny" (D2).
- **FR-009**: A commit request MUST be written only when every command segment starts with `git add` or `git commit` with `git` as its first word; else no request and a `dropped` line with rule `segment` (D4).
- **FR-010**: `st-worker.sh answer` MUST refuse a one-time yes on a permission dialog of a worker whose worktree has `.stratum/approve`, and keep sending a plain "No" and the rerun text (D5).
- **FR-011**: The autonomous worker brief MUST tell the worker to run the test command word for word, with no `cd`, pipe or redirect added (D6).
- **FR-012**: README.md (autonomous build mode), `skills/st-worker/SKILL.md`, `agents/st-monitor.md`, `specs/022-worker-monitors/contracts/monitor-agent.md`, `specs/010-workflow-overhaul/spec.md` FR-019 and the harness model files MUST describe the new rule: only the round's test command, not "a test, a lint" (D7). README MUST state the lock-2 limit of D19 for the stored test.
- **FR-013**: No change removes a guard against data loss, a security hole, push or history rewrite, `.env` edits or an outside audience. Edit requests and the commit checks of today stay as they are, except FR-009 makes them stricter.

### Key Entities

- **Stored test**: `<worktree>/.stratum/approve/test`, one line, written only by `st-worker.sh` (the worker cannot write `.stratum/approve/`: lock 2).
- **`dropped` line**: the existing one-line record in `.stratum/approve/dropped` (rule, detail, command) that `wait` prints; new rules `not-test` and `segment`.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every new pin is red on main before the change and green after it (negative control).
- **SC-002**: Of the US1 scenario 3 commands, 0 produce a request; the exact test and its lock form each produce 1.
- **SC-003**: Live traces in a `claude --plugin-dir` session with autonomous mode on: the worker's test command reaches the monitor and runs; a non-test command shows the dialog and the monitor sends no yes. Recorded in the PR body.
- **SC-004**: `tests/test_pin_unique.sh`, `tests/test_harness_model.sh` and every touched test file pass.

## Assumptions

- The allow list limits the command line, not the code it runs: a worker can edit a test file in its worktree and then run the allowed test. That is the task's own work and is checked at the review (D8).
- Lint is approved only when it is part of `--test` (D7).
- Workers run as the same OS user as the orchestrator; the hook is a guard against mistakes and simple prompt injection, not a wall (as README says today).
- Lock 2 is a text check, not a wall (D13, D14, D16, D17, D18, D19, D20): it denies a Bash command that names `.stratum` and `approve` in one word, in separate words, or by a glob or brace part, one that names `.stratum` and holds `$'`, and one whose words lead to `.stratum/approve/` through a symlink or from the current folder. Shell tricks get past it, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). Such a command is not the stored test, so it reaches the user, unless Claude Code runs it with no prompt (an allow rule or the worker's own classifier). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall. The `owns` file has the same limit today.
- The live traces need autonomous mode on, which only the user's `/stratum:st-autonomous on` turns on.
