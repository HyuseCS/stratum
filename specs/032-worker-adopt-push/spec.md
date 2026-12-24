# Feature Specification: Worker adopt, autonomous text and no-key push

**Feature Branch**: `stratum-153`

**Created**: 2026-12-11

**Status**: Draft

**Input**: User description: "#153 P1 (`st-worker.sh adopt`), P3 (the `/stratum:st-autonomous on` reply) and the no-key push of D151 with the design of D156, from the worker brief of run 030 (`specs/030-three-issue-run/workers/153.md`). P2, every item of #143 and `docs/harness/atlas/data.mjs` are out of scope." Grill answers: `decisions.md` D180 to D194.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Put a hand-started or resumed session on the roster (Priority: P1)

The user, or the orchestrator for the user, starts or resumes a Claude session in a herdr pane by hand, in a linked worktree. The orchestrator runs `st-worker.sh adopt <id> --pane <pane id> --roster <file>`. From then on `answer`, `wait`, `approve`, `pass`, `result`, `close` and a monitor work for that pane with all their checks, as for a worker that `start` made. `adopt` starts no agent and sends no prompt or key.

**Why this priority**: Today a prompt in such a pane can be answered only with a raw `herdr pane send-keys`, which skips every check (#153).

**Independent Test**: With the fake herdr of the test suite, adopt a pane, then run `answer` and `wait` for it: they find the same pane and worktree. Each refusal case leaves no file and no rename.

**Acceptance Scenarios**:

1. **Given** a Claude agent in a pane of a linked worktree on the roster row's branch, **When** the orchestrator runs `adopt`, **Then** the agent and the tab are named `worker-<id>`, the worktree has `.stratum/worker` and `.stratum/git-guard.json`, the `worker` line is printed, and no agent start, prompt or key is sent.
2. **Given** autonomous build mode is on and `--autonomous --task <file>` is passed, **When** `adopt` runs, **Then** `.stratum/approve/owns` holds the task's `Owns:` paths and `.stratum/approve/session` holds this session's id, and `approve` works for the pane.
3. **Given** the pane is the orchestrator's own, is in the main checkout, has no Claude agent, belongs to another worker, or its worktree is on another branch, **When** `adopt` runs, **Then** it refuses and changes nothing.
4. **Given** a worker session, **When** it runs `st-worker.sh adopt`, **Then** the hook denies it, and the script refuses a run from a worker worktree.

---

### User Story 2 - The autonomous-on reply says what the mode covers (Priority: P2)

The user runs `/stratum:st-autonomous on`. The reply says the mode covers only the roster workers of this session, and that it does not change the Claude Code classifier.

**Why this priority**: The user thought the mode would let the orchestrator answer any pane (#153 step 4).

**Independent Test**: The text checks of `tests/test_worker_rules.sh` find the new words in the skill and the README.

**Acceptance Scenarios**:

1. **Given** the skill file, **When** the user turns the mode on, **Then** the reply holds both statements, and the AU1 to AU10 checks still pass.

---

### User Story 3 - A worker started with `--autonomous --push` pushes its own branch with no guard question (Priority: P3)

`start --autonomous --push` writes a push mode in the worker's guard file. The git guard then gives no question for `git push origin <own branch>`, `git push -u origin <own branch>` or `git push origin <commit>:refs/heads/<own branch>` (the last one since 040, D91), but only while the session's autonomous entry is live, the branch is the worker's own HEAD branch and not a default branch, the worker cannot write its guard file, and the push comes from the worker's own worktree with no push target change in git config.

**Why this priority**: The user wants worker PRs to open with no key while autonomous build mode is on (D151).

**Independent Test**: Guard runs with a fake worktree, a fake main checkout and a fake autonomous entry. Each condition, when it fails, brings the question back.

**Acceptance Scenarios**:

1. **Given** all three conditions hold, **When** the worker runs either allowed form, **Then** the guard gives no question.
2. **Given** autonomous build mode is turned off, **When** the worker pushes, **Then** the guard asks.
3. **Given** another branch, another refspec, another remote, a force, delete, mirror or prune push, a default branch, a HEAD on another branch, a session that is not such a worker, or a changed remote URL, **When** the worker pushes, **Then** the rule of today holds (ask or deny).
4. **Given** a worker session, **When** it writes `.stratum/git-guard.json` with an edit tool or a Bash write, **Then** the hook denies it; a read passes.
5. **Given** a worker started with `--autonomous` and no `--push`, **When** it runs `git push origin <own branch>`, **Then** the guard asks.

### Edge Cases

- A pane whose agent has a name that is not a `worker-` name: `adopt` replaces it.
- An adopted session's push still asks: `adopt` writes no push mode (D183).
- A saved machine: `adopt` writes over ssh, and with `--autonomous` needs the repo path in the roster row (D186).
- `adopt` without `--autonomous` on a worktree with a `.stratum/approve/` from an earlier run removes it (D182).
- The lookups after `adopt` do not land on the adopted pane: `adopt` undoes its work and fails (D185).
- The guard cannot load `hooks/st-approve.py` or read a branch: the push asks.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `st-worker.sh adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file>]` MUST register a running pane session as worker `worker-<id>` by writing only what the other commands look up (D181, D182). It MUST NOT start an agent, split a pane, write `brief.md` or send a prompt or key.
- **FR-002**: `adopt` MUST refuse every case of D184, D198, D199, D200, D209, D215 and D221 before it changes anything, and MUST undo its renames and files when the lookups after it do not give the adopted pane and worktree (D185).
- **FR-003**: `adopt` MUST work on a saved machine (D186).
- **FR-004**: `adopt` MUST be in the hook's `RISKY` set and in the never lists of the st-worker skill and the README, and MUST NOT be a monitor command (D187).
- **FR-005**: The st-worker skill MUST say when and how to run `adopt` and that the monitor step follows.
- **FR-006**: The `/stratum:st-autonomous on` reply MUST say the mode covers only the roster workers of this session and does not change the Claude Code classifier (D192).
- **FR-007**: `start --autonomous --push` MUST write `"push": "auto"` and the worker's pane id as `"pane"` in the worker's guard file. When the origin lookup works, it MUST also write the push destination digest as `"url"`. With no `url` key, the guard asks. `start` without `--push` MUST NOT leave a `push`, `pane` or `url` key. `start --push` without `--autonomous` MUST be refused before anything is made (D188, D213, D223, D233).
- **FR-008**: With that key, the guard MUST give no question for a push only in the two forms of D189 or in the commit form of 040 (D91), only when the push is the whole command text (D197, D219), only when conditions (a), (b) and (c) of D156 hold, only when the guard file's `pane` equals `HERDR_PANE_ID` (D213) and its `url` equals the digest of the push destination at push time (D223), and only when the git toplevel is `CLAUDE_PROJECT_DIR`, the git dir is outside the toplevel and git config has no push target change and no submodule push (D203 to D205, D210, D212). Each condition MUST have a test that shows the push asks when it fails.
- **FR-009**: These cases MUST keep the rule of today, each with a test: a session that is not such a worker (also another session in the worker's worktree, D213), another branch or refspec, another remote or another push destination (a changed origin URL, a pushurl, a pushInsteadOf or insteadOf, a second url, `remote.origin.receivepack` or `core.sshCommand`, D223), a force push, a delete, a mirror push and a prune push.
- **FR-010**: A `git remote` write MUST ask in a worker session (`worker_session` of `hooks/st-approve.py`), and while the push mode is set in the guard file of the hook's folder or of `CLAUDE_PROJECT_DIR` (D190, D211, D233).
- **FR-011**: In a worker session, a write to `.stratum/git-guard.json` MUST be denied, and a read MUST pass (D191).
- **FR-012**: The approve channel and the push entries of the never lists MUST NOT change: no agent approves a push.
- **FR-013**: The README and the harness model MUST no longer say that every push asks (D194).

### Key Entities

- **Worker guard file** (`.stratum/git-guard.json` in a worker worktree): `commit`, `branch`, and the new `push` mode.
- **Autonomous entry** (`<main checkout>/.stratum/autonomous/<session id>`): live while autonomous build mode is on for that session.
- **Worker session file** (`.stratum/approve/session`): the orchestrator session id the worker belongs to.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After `adopt`, `answer`, `wait`, `approve` and `close` find the adopted pane in 100% of the fake-herdr test cases, with zero agent starts, prompts or keys sent by `adopt`.
- **SC-002**: Each `adopt` refusal case of D184, D198, D199, D200 and D209 has a test that shows nothing changed.
- **SC-003**: The two allowed push forms pass with no question, and each of the three conditions and each kept case of FR-009 has a test that shows the question (or the deny) back.
- **SC-004**: The full test command exits 0.

## Assumptions

- The fakes stand for herdr, git remotes and the classifier: no real herdr, remote or push is used (brief item 4). A live push check (W4) and a live `adopt` check wait for the user.
- The changes are not live in this worker's own pane (brief item 5).
- The guard's write lock is a text match like the rest of lock 2: a run-time path, a glob or ANSI-C quoting (`$'...'`, D207) gets past it. A script that names the file, written with the Write tool and then run, also gets past it (D201). The lock matches the file name in lower case. The same text lock covers the autonomous entry and the session file. Through the same hole a worker could write them too. The entry is outside the worktree, where Claude Code's own permission check also judges a write. So the rule that a push asks while autonomous build mode is off holds only while the text lock and that check both hold.
- Known limits of the push rule, not fixed: the rule needs `CLAUDE_PROJECT_DIR` and `HERDR_PANE_ID` in the hook env, which only the live check W4 confirms. A fake git dir that the worker writes outside its worktree passes the local checks (D210). A pushurl, pushInsteadOf or insteadOf is no longer a limit: the push destination is pinned (D223).
- An ssh drop (exit 255) during `adopt`'s write or undo on a saved machine ends the run with the `stopped:` line, with no undo of the rest, and can leave the worker files.
- A new Claude session in the same pane and worktree passes the push rule while the autonomous entry is live. It can send only the same branch from the same worktree to the same pinned destination. This is an exception to the wording of FR-009 (D230).
- The approve channel is one per worktree, for `start` and for `adopt`. A second session in the same worktree can put a request in the queue; the request still gets each check, and the approval is tied to the input hash (FR-012, D230).
- One adopt at a time per worktree. A request that arrives during an adopt can be lost and then falls back to the normal prompt after 300 s. Two adopts at the same time can remove each other's files. The gap can cross ssh (D230).
- The content of `result.md` is worker text and is never trusted. A hard link or a swap can show another file that the same user can read (D230).
- The lock also denies a command that only names a file `git-guard.json` in another folder (D191, fail closed, D230).
- On a saved machine, an autonomous `adopt` and `followup` check the Owns folders against the local commit, not the remote one (D230).
- The rollback test needs a runner that is not root (D230).
- `autonomous-off` fails with a clear line on a remote roster row with four fields. The fifth field is necessary for a saved machine (D230).
- The saved push destination is in the guard file, so it is as strong as the text lock (D201, D230).
- A commit command with a shell comment line now goes to the normal prompt in place of the auto-mode commit rule (fail closed after D222). The st-git agent commits with `git commit -m '...' -m '...'` and no comment line (D232).
- The guard does not see a git command inside a shell function (`f() { git "$@"; }; f ...`) or inside `bash -c '...'`. This is older than this branch and the same on main; only Claude Code's own permission check judges such a command (D232).
