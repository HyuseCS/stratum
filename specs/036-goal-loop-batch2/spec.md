# Feature Specification: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Feature Branch**: `stratum-160`

**Created**: 2026-12-15

**Status**: Draft

**Input**: User description: "Issue #160, batch 2: S-P3 stall and budget stop for pane workers, S-P7 review-fix goal with a REVIEW PASS receipt, the owns() parse fix, and a scratch-repo allow rule in the git guard." Decisions: `decisions.md` G1 to G22.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A stuck or overlong pane worker stops its monitor round (Priority: P1)

The orchestrator runs pane workers with monitors. A worker whose pane and worktree do not change for 3 bounds in a row, or that runs past the run deadline, ends the monitor round with `stalled` or `budget`. The worker keeps running; the orchestrator shows the user the pane.

**Why this priority**: F2: a pane worker's goal run has no total limit and no progress check.

**Independent Test**: `tests/test_st_worker.sh` runs `wait` with fake herdr and pane stubs and a fake `date`.

**Acceptance Scenarios**:

1. **Given** a working worker whose pane and worktree do not change, **When** `wait --beat <file>` reaches its bound 3 times in a row, **Then** the third call prints `state stalled` and the pane text, exits 8, and makes no further herdr wait.
2. **Given** a still pane but a new commit in the worktree between bounds, **When** `wait` reaches the bound, **Then** it prints `state working` (exit 3) and the count starts again.
3. **Given** a pane whose only change is a spinner timer or a token count, **When** `wait` reaches the bound, **Then** the digest is the same as before.
4. **Given** `--deadline` at or before the fake clock's time and a live, working worker, **When** `wait` runs, **Then** it prints `state budget` and the pane text and exits 9 before any herdr wait.
5. **Given** a deadline 60 s away, **When** `wait` runs on a worker that keeps working, **Then** it stops at the deadline with `state budget`, not after 540 s.
6. **Given** a monitor, **When** `wait` prints `state stalled` or `state budget`, **Then** it ends with `stalled` or `budget`, sends nothing to the worker, and the orchestrator does not stop or close the worker.

---

### User Story 2 - A review-fix goal ends on a checked REVIEW PASS receipt (Priority: P1)

The orchestrator runs a review and its fixes as a `/goal`. The goal is met only when the checker prints `REVIEW PASS <run> <sha>`: a review record matches the current head and no HIGH or CRITICAL finding is open.

**Why this priority**: A review loop needs proof that a goal judge can see, not model text.

**Independent Test**: `tests/test_goal_check.sh` builds fixture repos and review records; no Codex call.

**Acceptance Scenarios**:

1. **Given** a newest review record of the current `base..HEAD` diff with verdict `APPROVED`, **When** `review` runs, **Then** its last line is `REVIEW PASS <run> <head sha>` and it exits 0.
2. **Given** a `REVISE` record with only MEDIUM and LOW findings at the current head, **When** `review` runs, **Then** it prints the receipt.
3. **Given** a record of an earlier head, **When** `review` runs, **Then** it prints `REVIEW FAIL <run> stale` and exits 1.
4. **Given** a record at the current head with a `[HIGH]` or `[CRITICAL]` finding, **When** `review` runs, **Then** it prints `REVIEW FAIL <run> open-high`.
5. **Given** a passing record, then a fix commit, **When** `review` runs, **Then** the receipt is withheld (stale).
6. **Given** no record, a `BLOCKED` record, or a dirty tree, **When** `review` runs, **Then** no receipt prints.
7. **Given** `review-goal <base>`, **When** it runs, **Then** it prints one `/goal` condition line with the exact `review` and `needs-user` commands, the rounds rule, and a run id `r-<seconds>-<4 hex>`.

---

### User Story 3 - Only a real Owns line starts the Owns list (Priority: P1)

A task file with the word `Owns:` in prose above the real Owns line gives the paths of the real line.

**Why this priority**: The Owns list is what the approve hook lets an autonomous worker commit.

**Independent Test**: `tests/test_st_worker.sh` row with prose above the real line.

**Acceptance Scenarios**:

1. **Given** a prose line `Note: a task Owns: line lists \`docs/prose.md\`` above `Owns: \`src/a.py\``, **When** `start --autonomous` runs, **Then** `.stratum/approve/owns` holds `src/a.py` only.
2. **Given** `  Owns: \`a.sh\`` with leading spaces, **When** it is parsed, **Then** it starts the list.
3. **Given** only a tasks.md-style line `- [ ] T1 [P] ... Owns: \`a.sh\`. Test: x`, **When** `start --autonomous` runs, **Then** it stops with "The task has no Owns: paths."

---

### User Story 4 - Git in the session's own scratchpad does not ask (Priority: P2)

A session that makes a scratch repo in its own scratchpad to probe git can commit, reset and checkout there with no prompt. Nothing outside that folder, and nothing that reaches a remote, changes.

**Why this priority**: Probes in scratch repos stop on prompts that guard nothing of the user's.

**Independent Test**: `tests/test_git_guard.py` with a fake temp root and a fixed session id.

**Acceptance Scenarios**:

1. **Given** a repo under the session's scratchpad, **When** `git -C <repo> commit -m x` runs under `commit: ask`, **Then** the guard gives no decision.
2. **Given** the same repo, **When** a one-line command the guard cannot parse runs `git commit` there from the scratchpad cwd, **Then** it still asks: a line the guard cannot parse is never lifted (G18).
3. **Given** a repo outside the scratchpad, **When** the same commit runs, **Then** it asks.
4. **Given** a symlink in the scratchpad that points to a repo outside, **When** a commit runs through it, **Then** it asks.
5. **Given** a repo in the scratchpad, **When** `git push` runs there, **Then** it asks.
6. **Given** a worktree of an outside repo placed in the scratchpad, or a repo in another session's scratchpad, **When** a commit runs there, **Then** it asks.
7. **Given** a scratch repo, **When** a commit with an AI attribution line or `--no-verify` runs, **Then** it is still denied.
8. **Given** a scratch repo, **When** any of these holds, **Then** it keeps the normal decision (G21, G22):
   - the whole text is not one command `git -C <p> <subcommand>` followed by plain or single-quoted words, separated by single spaces (so two commands, `&&`, `;`, a pipe, a parenthesis, `$`, `{`, `~`, a glob, a backslash, a double quote or a newline fails, and a single-quoted word may hold only letters, digits, a space and `._/=:@,+%-`);
   - the subcommand is not one of `add`, `commit`, `reset`, `checkout`, `switch`, `restore`, `clean`, `branch`, `tag`, `stash`, `rm` or `mv` (so `rebase`, `merge`, `cherry-pick`, `revert` and `am` ask);
   - `<p>` is not an absolute path with no `.`, `..` or `//` part that is exactly its own realpath and its repo's top folder;
   - a target does not resolve;
   - the repo's git folder is not a real `<p>/.git` folder with no symlink under it;
   - the hook input has no `cwd`;
   - an environment variable whose name starts with `GIT_` is set;
   - `hooks/st-approve.py` did not load.

### Edge Cases

- `wait` without `--beat` keeps no count and never prints `state stalled`.
- A bad `--deadline` (not digits) is a usage error.
- A stall count file that is a symlink or holds junk counts as no count.
- A review record file that is a symlink gives no receipt.
- `review-goal` with a base that has no diff to HEAD (equal to HEAD, or reverted back to it) is refused (`base is HEAD: nothing to review`).
- No `session_id` in the hook input, or no scratchpad folder: the scratch rule does not apply.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `wait` MUST print `progress <digest>` when it stops at the bound; the digest covers the normalized pane text and the worktree HEAD, status, diff and the content of each untracked file (G3).
- **FR-002**: With `--beat`, `wait` MUST print `state stalled` and exit 8 after 3 unchanged bounds in a row, and reset the count (G4).
- **FR-003**: `wait --deadline <epoch>` MUST print `state budget` and exit 9 when the clock is at or past it, before any herdr wait, and MUST end a bound at the deadline (G5).
- **FR-004**: `agents/st-monitor.md` MUST map `state stalled` and `state budget` to the ends `stalled` and `budget`, and pass `--deadline` on every `wait`.
- **FR-005**: `skills/st-worker/SKILL.md` MUST give each monitor a run deadline and say that a `stalled` or `budget` end goes to the user and never stops or closes the worker (G6).
- **FR-006**: `st-goal-check.sh review` MUST print `REVIEW PASS <run> <sha>` only under the G9 rule, and `REVIEW FAIL <run> <reason>` with exit 1 otherwise.
- **FR-007**: `st-goal-check.sh review-goal` MUST print one goal line with the rounds rule, the exact `review` command and the `needs-user` command (G10).
- **FR-008**: `skills/st-build/SKILL.md` MUST hold the review-fix goal steps (G11).
- **FR-009**: `owns()` MUST start the list only on a line that starts with `Owns:` after optional white space (G1).
- **FR-010**: The git guard MUST give no ask for a git command whose every target repo is in the calling session's scratchpad by G12, G13, G14, G21 and G22, and MUST keep every deny. Only one form is lifted: one command `git -C <absolute repo top folder> <subcommand> <args...>`, where the subcommand is one of `add`, `commit`, `reset`, `checkout`, `switch`, `restore`, `clean`, `branch`, `tag`, `stash`, `rm` or `mv`, and each argument is a plain word or a single-quoted word with no punctuation beyond `._/=:@,+%-`. A command the guard cannot parse is not lifted (G18).
- **FR-011**: The scratch rule MUST NOT cover a repo outside the scratchpad, a symlink out of it, a worktree of an outside repo, another session's scratchpad, or a command that reaches a remote.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The brief's full test command prints `PASS`: `f=0; for t in tests/*.sh; do bash "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; for t in tests/*.py; do python3 "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; for t in tests/*.mjs; do node "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; [ $f = 0 ] && echo PASS`.
- **SC-002**: Each part has a test that was red before its fix.
- **SC-003**: Every existing row of `tests/test_st_worker.sh`, `tests/test_goal_check.sh` and `tests/test_git_guard.py` still passes.

## Assumptions

- The live D3 probe (T012: an echoed `STALLED` or `BUDGET` line does not end a `/goal`) needs a live session. It is deferred to the orchestrator (G7). Close does not run it, and it gates the first release.
- `scripts/st-advisor.sh` and `hooks/st-approve.py` are not changed. The monitor's `wait --deadline` call passes the current monitor command rule of `hooks/st-approve.py` as is.
- Known limit: the review receipt proves the record file, not that Codex ran; a session can edit the file by hand (G9).
- Known limit: the scratchpad name follows Claude Code 2.1.337. A later naming only turns the rule off (G12).
- Known limit: the scratch rule does not judge a crafted repo, meaning the repo's own config and hooks: `core.hooksPath`, the hooks folder, and repo-config aliases or filters (G20). `rebase` is not lifted (G22). It also does not judge a partial-clone fetch, or a parallel Bash call that swaps a folder between the hook and git (G21). Each needs a deliberate act. The rule reads the hook's environment, not the Bash shell's, so a `GIT_DIR` or `GIT_WORK_TREE` set only in the shell (a profile export or a SessionStart env file) is not seen. The guard is a guard against mistakes, and `bash -c "..."` already gets no decision today (G17 C).
- Known limit: a false stall (a worker that waits on its own subagent with a still pane) costs one report to the user (G6).
- Known limit: the digest reads the content of every untracked file at each bound, so a very large untracked tree makes a bound slow and can lengthen a `wait` past its bound (research R5).
