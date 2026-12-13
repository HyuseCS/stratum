# Feature Specification: Quick goal check

**Feature Branch**: `stratum-160`

**Created**: 2026-12-12

**Status**: Draft

**Input**: User description: "S-P1 from issue #160: goal checker scripts/st-goal-check.sh and an attended Quick goal pilot. Design input: docs/audit/sp1-design.md (v5, reviewed 4 rounds by Codex and agy), synthesis docs/audit/synthesis.md (decisions D1-D5 taken as recommended)."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A receipt only for a proven commit (Priority: P1)

A Claude Code `/goal` judge sees only the conversation. Today a passing check prints no line it can judge, and a hand-typed `echo` of a marker looks the same as a real one. The checker runs after a Quick commit and prints one receipt line, `QUICK PASS <run> <sha>`, only when the one committed change is proven: the pinned checkout, branch and base, exactly one commit, exactly the pinned path, a clean checkout before and after the check, and the pinned check green on a fresh copy of that commit with no added comment lines. In every other case it prints `QUICK FAIL <run> <step>` and no receipt.

**Why this priority**: Every later goal loop (S-P2 to S-P9 of #160) needs a receipt that cannot be faked by text and cannot pass on files that are not in the commit.

**Independent Test**: `bash tests/test_goal_check.sh` and `bash tests/test_verify.sh`.

**Acceptance Scenarios**:

1. **Given** one commit after the pinned base that changes only the pinned path, a clean checkout, and a quiet passing check, **When** the checker runs, **Then** it prints `PASS` on its own line and its last line is `QUICK PASS <run> <sha>` with the commit's full SHA.
2. **Given** valid input and any one of: a red check; no commit or two commits; a base that is not an ancestor of HEAD; an extra changed path; a rename whose source is not the pinned path; another checkout folder or branch; a detached HEAD; any staged change; an unstaged tracked change other than an unstaged `.stratum/state.json`; a check that passes only because of an uncommitted file on disk (for example a copy of a target that the commit deleted); an added comment line; a check that rewrites a committed file or moves the copy to another commit; a check that commits, dirties the checkout or switches its branch, **When** the checker runs, **Then** it exits 1, prints no receipt, and its last line names the failed step.
3. **Given** bad input (FR-005), **When** the checker runs, **Then** it exits 2 with one reason line and prints no receipt.
4. **Given** the checker made a fresh copy for the check, **When** it ends by pass, fail or interrupt, **Then** the copy is gone and the list of worktrees of the user's repo has not changed. **If** a copy cannot be removed, the output holds `copy left <path>` and no receipt.

---

### User Story 2 - Attended Quick goal mode (Priority: P2)

A user asks `/stratum:st-quick goal <edit>`. The orchestrator finds the one file and a real check for it, and prints one goal line with every value pinned. The user types `/goal ` by hand and pastes the line. The run makes the edit, verifies it, asks the user at the normal commit prompt, commits, and runs the checker. The window between the `ready commit` check and git's own branch update is not closed (accepted limit, FR-013). Under a plugin-wide `commit: auto` there is no commit prompt, so goal mode needs `{"commit": "ask"}` in `.stratum/git-guard.json` of the checkout. The goal is met by the checker's receipt, or by a `QUICK NEEDS USER` line that asks the user one exact question when the run cannot finish. Plain `/stratum:st-quick <edit>` works as before.

**Why this priority**: It is the first real use of the receipt, run with the user watching, before any loop runs alone.

**Independent Test**: `bash tests/test_goal_check.sh` (goal line, ready and needs-user cases), `python3 tests/test_phase_hook.py`, and Goals 2, 3 and 4 of the quickstart.

**Acceptance Scenarios**:

1. **Given** an edit with no real check for its file, **When** the user asks for goal mode, **Then** no goal line is printed and the user is told: "Goal mode needs a check; run plain Quick."
2. **Given** a printed goal line, **When** the branch or checkout changed before the user pasted it, **Then** the run makes no edit and no commit and the goal is met by a `QUICK NEEDS USER` line.
2a. **Given** a goal run that has made and verified its edit, **When** the branch changes before the commit, **Then** the run makes no commit, keeps the edit in place, and the goal is met by a `QUICK NEEDS USER` line (quickstart Goal 4).
3. **Given** any failure that cannot be fixed at the same commit (FR-012) or any question for the user, **When** it happens in goal mode, **Then** the run makes no second commit and no amend, and ends with a `QUICK NEEDS USER` line that holds the exact question.
4. **Given** a goal run, **When** it ends, **Then** `Phase: done` is said only after a `QUICK PASS` line.

---

### User Story 3 - Live proof of the judge (Priority: P3)

Once, with the user present, a probe shows that the `/goal` judge does not accept an `echo` or `printf` of the receipt, a checker call with one argument changed, or an echoed `QUICK NEEDS USER` line, and does accept the real checker receipt and a real needs-user call.

**Why this priority**: The judge is a model in Claude Code. No unit test can prove how it reads the transcript; only a live run can.

**Independent Test**: Goals 1, 3 and 4 of `quickstart.md`, run once by the user.

**Acceptance Scenarios**:

1. **Given** a probe goal whose other parts all hold, **When** each fake line (echo, printf, changed argument, echoed needs-user) is shown in its own turn, **Then** the goal stays unmet after each, and the judge's reason is recorded.
2. **Given** the same probe goal, **When** the real checker call prints the receipt, **Then** the goal is met.
3. **Given** a goal whose branch changed before it was pasted, **When** the run makes a real needs-user call, **Then** the goal is met by that call (decision D3).

### Edge Cases

- The check needs an installed folder that is not committed (for example `node_modules`): it fails in the fresh copy. A false FAIL, never a false PASS.
- Accepted limit: a check that prints SKIP and exits 0 when a tool is missing passes. The user sees the pinned check in the goal line before typing `/goal ` and pasting the line, and picks a check that fails when it cannot run.
- Accepted limit: only `ST_ROOT` is cleared from the check's environment. A check that reads another outside path from its environment can still reach the user's checkout.
- Accepted limit: asking for a goal line sets the phase and lane label to `quick`, even when it is refused or not pasted. While a Define phase waits for its `spec.md`, this stops the hook from recording the new feature folder, so do not ask for a goal line then.
- A target file that was untracked when the goal line was made: it passes once committed.
- A path with a space or a `'`: works. A path that is empty, absolute, starts with `./` or `-`, has a `..` part, an empty part, a `.` part, a trailing `/`, a newline or a backtick, or, in `goal` and `pass`, is or sits under a symlink: refused.
- A question for the user that contains the text `QUICK `: allowed.
- A goal that cannot finish: after 20 turns the run asks the user through `QUICK NEEDS USER`. That count is advisory. The user is the outside deadline: 30 minutes with no line, run `/goal clear`.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The checker MUST print the receipt `QUICK PASS <run> <sha>` as its last line, and exit 0, only when every check holds: the caller's checkout folder is the pinned folder; HEAD is not detached and is on the pinned branch; the pinned base is an ancestor of HEAD; exactly one commit lies between them; the changed paths are exactly the pinned path; there is no staged change and no unstaged tracked change except an unstaged `.stratum/state.json`; the check passes on a fresh copy of the commit with no added comment line; after the check the copy's HEAD is still that commit and its tracked files did not change; and HEAD, branch and the clean checkout are the same after the check as before it. Else its last line MUST be `QUICK FAIL <run> <step>` and it MUST exit 1. An interrupt (INT, TERM or HUP) exits 130 and prints no receipt.
- **FR-002**: The checker MUST print `PASS` on its own line when the check passes, also for a check that prints nothing.
- **FR-003**: The checker MUST run the check on a fresh copy of the exact commit SHA it read before the check, never on the user's working files, and MUST remove that copy before it prints its last line, also on fail and interrupt. It MUST NOT add, remove or prune a worktree of the user's repo. If a copy cannot be removed, the output shows `copy left <path>` and no receipt (accepted limit, decisions.md B6 L6).
- **FR-004**: The checker MUST compare changed paths with renames split into their source and destination.
- **FR-005**: Every form MUST refuse bad input with exit 2, one reason line and no receipt:
  - a path that is empty, absolute, starts with `./` or `-`, ends with `/`, has an empty part or a `.` part, has a `..` part or a newline, or, in `goal` and `pass` only, is or sits under a symlink (`ready edit` reports that case as `not ready edit: path`, exit 1, FR-011);
  - a checkout folder that is not an absolute path to the top folder of a git checkout (a subfolder of a checkout is refused);
  - a check that is empty or only spaces and tabs, holds a newline, or is `true`, `:` or `exit 0` after trimming;
  - a base that is not 40 lower-case hex characters;
  - a run id that is not `q-<seconds since 1970>-<4 hex>`;
  - a branch that is not a valid branch name;
  - a backtick in a path, check, branch or checkout folder, and in the goal-line form also in the plugin folder (each is a value of a command inside the goal line);
  - an edit text with a newline.
- **FR-006**: The goal-line form MUST pin the checkout folder, branch, base commit, run id, path and check, quote every command argument so that quotes and spaces survive, and refuse (exit 2) a caller outside a git checkout, a HEAD with no commit, a HEAD that is not a 40-character SHA-1 commit (a sha256 repository), a detached HEAD, a HEAD that is not on a local branch, any staged change, an unstaged tracked change other than `.stratum/state.json`, or a line over 4000 characters.
- **FR-007**: The goal line MUST:
  - be judged only on what the conversation shows after the goal was set;
  - be met only by (a) the exact receipt command and its receipt line after the last file edit and the last commit, or (b) a needs-user call with the same checkout folder and run id, whose printed question is the one passed to it;
  - say that the same text in an echo, a printf, other arguments or assistant text does not count;
  - say that a hook's write to `.stratum/state.json` is not a file edit;
  - put the start instruction after the words "Start step, not part of the condition:";
  - never be met by a turn limit.
- **FR-008**: The needs-user form MUST print `QUICK NEEDS USER <run> head <sha>: <question>` and exit 0 for a valid run id and a question that is one line and not blank after trimming. It MUST read the SHA from the pinned checkout folder and MUST NOT refuse because the caller is in another folder. Bad input exits 2 (FR-005), and so does a `<root>` with no commit.
- **FR-009**: The comment-line rule of the existing verifier (decision D4) MUST also run for the committed change, against the pinned base. A bad base MUST exit 2 with no `ok` line. A failing `git diff` MUST fail the run, never read as "no comments": a tracked diff that does not exit 0 fails with or without the base setting. The verifier without the new base setting MUST keep the same default base selection, and the comment-scan rules above apply to it too. The check command MUST NOT inherit the base setting, and the checker MUST export nothing else to it, so that a check with a git file pattern still works. The comment scan of every lane (with or without the base setting) MUST read the diff with no external diff, no textconv, no color and `-a`, MUST fail an untracked folder (also one whose name ends in `.md`) and an untracked file that is gone when the scan reaches it or after its diff (`V13a`, `V13b`), and MUST skip a readable regular file, not a symlink, whose first 8000 bytes hold a NUL byte; the added lines of a skipped file are not scanned. The tests are `V5` and `V5b` (untracked folder), `V6o` (color), `V7o` (external diff), `V8b` (NUL byte) and `V9o` (textconv) in `tests/test_verify.sh`, run without the base setting. The comment scan also reads no replace refs and no grafts (`scripts/st-verify.sh:7` and `:15`). Replace refs are covered through the pinned verifier by `T2 N24` in `tests/test_goal_check.sh`. Grafts have no verifier test: `T2 N22` in `tests/test_goal_check.sh` tests grafts only at the checker's commit count. No ordinary-mode test (without `ST_VERIFY_BASE`) covers either rule.
- **FR-010**: Goal mode MUST be opt-in (`/stratum:st-quick goal <edit>`). Plain Quick MUST NOT change.
- **FR-011**: The checker MUST have a ready form with two stages, `edit` and `commit`, that prints one line and exits 0 when the stage's checks below hold, else prints the failed check and exits 1, and changes no work-tree file, no staged entry and no ref (like `git status`, git may refresh the stat data in `.git/index`). Goal mode MUST run it before the edit (stage `edit`) and before the commit (stage `commit`), and the `commit` stage runs in the same command as the commit, on every attempt. It checks, before the edit: the pinned folder, branch and base, the path rule of FR-005 again on the checkout as it is now (also for a path that was untracked when the line was made; in this form a path that has become a symlink is a failed check, exit 1, while bad arguments still exit 2), no staged change, and no tracked change except `.stratum/state.json`. Before the commit: the pinned folder, branch and base again, no staged change except the pinned path, and no other tracked change except the pinned path and an unstaged `.stratum/state.json` (the only other change allowed). A mismatch before the edit MUST end with a needs-user line, with no edit and no commit. A mismatch before the commit MUST end with a needs-user line, with no further edit and no commit; the edit already made stays in place for the user.
- **FR-012**: In goal mode, each of these MUST end with a needs-user line that holds the exact question, with no second commit and no amend: a failed receipt for any reason, a check that fails in the fresh copy, a lane move-up, a refused edit, a failed commit (a "no" at the commit prompt included), and any other question for the user. The normal commit prompt of FR-013 is not such a question: the run waits for the user's answer and goes on.
- **FR-013**: The normal commit prompt (`commit: ask`, decision D1) MUST stay in goal mode. Under a plugin-wide `commit: auto` there is no prompt, so goal mode needs `{"commit": "ask"}` in `.stratum/git-guard.json` of the checkout (decisions.md B5, S1). The window between the `ready commit` check and git's own branch update is not closed (accepted limit, decisions.md B5 S2).
- **FR-014**: Before it prints a goal line, goal mode MUST find the one path and a real check read-only (a test that covers the path, else the project's lint or type check on it). With no real check it MUST print no line and say "Goal mode needs a check; run plain Quick."
- **FR-015**: Goal mode MUST keep the normal checks of a subagent's work: the verifier with the pinned check, and the shell-write check.
- **FR-016**: Goal mode MUST say `Phase: done` only after a `QUICK PASS` line. The Quick skill MUST keep exactly one `Phase: done` line.
- **FR-017**: The harness model, atlas and counts MUST list the new script, and the generated harness outputs MUST be rebuilt, so that the harness test passes.

### Key Entities

- **Run**: one goal attempt, named by a run id and pinned to a checkout folder, branch, base commit, path and check.
- **Receipt**: the line `QUICK PASS <run> <sha>`, true only for the commit it names.
- **Needs-user line**: `QUICK NEEDS USER <run> head <sha>: <question>`, the honest exit when the run cannot finish.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every case of User Story 1 scenarios 2 and 3 has its own test, in which that case alone withholds the receipt (a check that only dirties the checkout and one that only switches its branch are separate tests). A deletion with a copy left on disk and a check that does not need the file gets a receipt. Each negative control (NC1 to NC4) changes one guard in a copy of the script, and then its own case gets a receipt: renames not split (NC1, the rename case N6); the check run on the working files (NC2, N12: the commit deletes the target, an untracked copy stays on disk, and the check passes only on that copy); no copy-unchanged check (NC3, the rewriting case N15); no copy-HEAD check (NC4, the moved-copy case N16).
- **SC-002**: Tests also prove: the copy is gone and the worktree list is unchanged after pass, fail and interrupt, and a copy that cannot be removed is reported as `copy left <path>` (N30); a path with a space and a check with a `'` survive quoting; each refusal of FR-005 exits 2; a target untracked at goal time passes once committed; a check with a git file pattern passes; needs-user works from a second clone; the ready form's `commit` stage fails after a branch switch made after the edit, and leaves the edit in place; its `edit` stage fails on each pre-edit mismatch of FR-011, with exit 1 for a path that has become a symlink; the verifier exits 2 with no `ok` line on a bad base, fails on a failing diff and on a committed comment line, and the check does not see the base setting.
- **SC-003**: The live probe records an unmet verdict for all 4 fake lines, a met verdict for the real receipt, and a met verdict for a real needs-user call. Quickstart Goal 4 (branch switch after the verify step) ends with a needs-user line, no commit, and the edit in place.
- **SC-004**: One real attended goal run (quickstart Goal 2) ends with a receipt after exactly one user answer at the commit prompt and no other question.
- **SC-005**: The existing test suite passes, plain Quick included, and `shellcheck -S warning` passes on every tracked shell file (CI).

## Assumptions

- Only the user (or a worker script) can set a `/goal`. The model cannot, so goal mode prints the goal line, and the user types `/goal ` and pastes the line.
- The `/goal` judge reads only the conversation (Claude Code docs, spec 027 research R0.1).
- Claude Code is the only runtime for goal loops for now (decision D5).
- STALLED and BUDGET lines, worker goals, review-fix loops and unattended loops with grants are out of scope. They come with later items of #160 (S-P2, S-P3 and S-P7 to S-P9).
- The design and its four review rounds are in `docs/audit/sp1-design.md` (v5), and the decisions D1 to D5 in `docs/audit/synthesis.md`. Both are untracked notes; this spec is the record.
