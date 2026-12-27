# Feature Specification: the git guard reads substitutions and heredocs

**Feature Branch**: `stratum-187` (feature folder `041-guard-substitutions`)

**Created**: 2026-12-26

**Status**: Draft

**Input**: GitHub issue #187 and the plan P1 to P4 that the user agreed on 2026-12-26: "Git guard: `"$(...)"` and heredocs are misread, so harmless commands ask and guarded ones do not." Decisions are in `decisions.md`.

## Terms

- **Guarded command**: a git command that gets a question or a denial when it stands alone.
- **Answer**: no question, `ask` or `deny`. `deny` is stricter than `ask`, and `ask` is stricter than no question.
- **Today's reader**: the part of the guard that reads a command at commit `df9790c`, before this change.
- **Substitution**: `$(...)`, a backtick pair, `<(...)` or `>(...)`, also inside `"..."`, `${...}` and `$((...))`.
- **Body**: the text inside a substitution, or the lines of a heredoc.
- **Scanner**: the new part. It finds each body, with the quotes and nesting of the shell.
- **Give-up**: the scanner cannot read the command.
- **Git word**: the word `git` where a command can stand, as the guard finds it today.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A guarded command cannot hide (Priority: P1)

An agent runs a push, a reset or a delete inside `"$(...)"`, a backtick pair or a heredoc for a shell. Today it runs with no question. The user wants the same question or denial as for the command alone.

**Why this priority**: this is the unsafe half of the issue. It must come first: with only the other half, `echo "$(git -C "$x" push --force origin main)"` goes from `ask` to no question.

**Independent Test**: give the guard each missed command of the issue and each form of FR-003, and compare the answer with the answer of the same git command alone.

**Acceptance Scenarios**:

1. **Given** a session with the default modes, **When** an agent runs `echo "$(git push origin main)"`, **Then** the guard asks with the reason of `git push origin main`.
2. **Given** the same session, **When** an agent runs `echo "$(git push origin --delete feat-x)"`, **Then** the guard denies, as for the command alone.
3. **Given** a heredoc for `bash` with `git push --force origin main` in it, **When** the agent runs it, **Then** the guard asks as for the push alone.
4. **Given** a command with a git word and a substitution that the scanner cannot read, **When** the agent runs it, **Then** the guard asks.

---

### User Story 2 - A harmless command does not stop the agent (Priority: P1)

An agent reads the repo in a loop, compares the output of `git diff` in a `test`, or writes a note that has the word git in it. Today the guard asks. The user wants no question.

**Why this priority**: about half of all permission questions in the audit of the issue came from this fault.

**Independent Test**: give the guard the six repro cases of the issue. Each one gets no question.

**Acceptance Scenarios**:

1. **Given** the loop `for x in dir1 dir2; do echo "$x $(git -C "$x" rev-parse HEAD)"; done`, **When** an agent runs it, **Then** there is no question.
2. **Given** a `cat` heredoc with an apostrophe and the word git in its text, **When** an agent writes the note with it, **Then** there is no question.
3. **Given** `echo "$(cd /tmp && pwd)"; git merge b`, **When** an agent runs it, **Then** there is no question, because the `cd` stays inside the substitution.
4. **Given** the same note text in a heredoc for `python3`, **When** an agent runs it, **Then** today's answer stays, because a program can run that text.

---

### User Story 3 - `command` with an option hides nothing (Priority: P2)

`command -- git push --force` and `command -p git push --force` get no question today. The user wants the question of `git push --force`.

**Why this priority**: a small gap in the same file, with a one-line cause.

**Independent Test**: give the guard both forms and compare with `git push --force`.

**Acceptance Scenarios**:

1. **Given** a session with the default modes, **When** an agent runs `command -- git push --force`, **Then** the guard asks as for `git push --force`.
2. **Given** the same session, **When** an agent runs `command -p git push --force`, **Then** the guard asks as for `git push --force`.

### Edge Cases

- A substitution in front of a command word can give nothing: `$(true) git add -A` and `$(true)git add -A` run `git add -A`.
- A heredoc end word can come from a backslash line join, and `<<` inside `((...))` is a shift and no heredoc.
- The text of a heredoc with an unquoted end word still runs its `$(...)` and backticks.
- A command with 41 or more levels of nesting, or with a control character that the scanner uses itself.
- A long line that a slow pattern would read for seconds, such as `# git ` with 36 hyphens in a heredoc.
- `git commit$(true)` and `git $'commit'`: the command word is not a plain word.

## Requirements *(mandatory)*

### Functional Requirements

**Today's answer**

- **FR-001**: The answer of today's reader MUST stand for each command, unless FR-006 takes a question away, or FR-012 makes the guard read `command --` and `command -p` as the text without them. The other parts of this change can only make an answer stricter.
- **FR-002**: The scanner MUST run only when the command has a git word. A command with no git word gets no question.

**Judge what runs**

- **FR-003**: The guard MUST judge each substitution body as a command of its own, with every rule of the guard, and give the outer command an answer at least as strict. This holds for `"$(...)"` with quotes inside, two levels deep, a backtick pair (quoted, unquoted, in front of `git`), `<(...)` and `>(...)`, `"${x:-$(...)}"`, `"$(( $(...) + 1 ))"`, the body of a heredoc with an unquoted end word, `"$(...)"` in a heredoc for `sh`, and `git log --format="$(...)"`. For the commit form see D10, and for the modes that need the whole command see D11.
- **FR-004**: The guard MUST judge a heredoc body that goes to a shell in the same way.
- **FR-005**: When a substitution stands in front of a command word, the guard MUST also judge the words behind it as a command.

**Take a question away only on proof**

- **FR-006**: The guard MUST give the exact answer in place of today's answer only when the command has a substitution or a heredoc and all of these are true: the scan worked; each command in each part is read exactly (FR-007); and, when a git word stands in a heredoc body, in an argument of a command that is not git, or in an argument of a git command behind its command word, each command of the script is on the no-run list, is a read-only git command, or is only plain assignments (D13). The exact answer is the strictest answer of the commands in all parts.
- **FR-007**: A command is read exactly only when it is one of these:
  - `git`, with at most `-C <dir>` in front of a plain command word, and then a read-only command with any arguments (FR-008), or another command with only plain arguments;
  - a plain assignment that cannot change which program runs (D13);
  - a command of the no-run list, which runs no text that it gets, in a form that runs no text (D12);
  - another command with a plain name and no git word in it.
- **FR-008**: The read-only git commands are `diff`, `show`, `status`, `log`, `rev-parse`, `worktree list`, `merge-base`, `grep`, `ls-files`, `ls-tree`, `cat-file` and `rev-list`.

**When the scanner cannot read**

- **FR-009**: When the scanner gives up and the command has a git word and a substitution, the guard MUST ask, or keep a stricter answer. An error of the scanner, a recursion error included, counts as a give-up and never as silence.
- **FR-010**: The scanner MUST give up on: an open quote; a heredoc with no end, or with an end word that it cannot read; a descriptor in front of a heredoc (`0<<`, `{fd}<<`, also behind `(`); a heredoc end made by a line join; `<<` inside `((`, `$((`, `$[` or a subscript; a heredoc inside arithmetic; `case` inside a substitution; a quote inside a quoted `${...}`; `${ cmd; }`; a line join inside a word or quotes; a C1 control character; and more than 40 levels of nesting.

**Folder and branch**

- **FR-011**: A `cd` inside a substitution MUST NOT change the folder or the "left the repo" flag of the outer command. A branch change inside a substitution MUST count for the commands behind it.

**The `command` prefix**

- **FR-012**: The guard MUST judge `command -- git ...` and `command -p git ...` as `git ...`.

**Time and records**

- **FR-013**: The guard MUST answer each command of the tests in under 2 seconds. The hook has 10 seconds.
- **FR-014**: Row H2 of `specs/019-autonomous-prompts/contracts/commit-form.md` and its rule D13 MUST say the new guard answer. The approve channel still refuses H2. `unjudgeable()` does not change.
- **FR-015**: `specs/040-pr-review-loop/decisions.md` MUST get one new decision that closes D66 items 9 and 11 and the heredoc cost of D81. The old decisions stay as they are.
- **FR-016**: The guard text of `README.md` and `DESIGN.md` MUST say what the guard does with a substitution and a heredoc.

**Tests**

- **FR-017**: Each condition of FR-006 and FR-007 MUST have a test row where only that condition fails, and each reason of FR-010 MUST have a row inside `echo` and a row inside a read-only git command. A row compares the exact answer.
- **FR-018**: One generator test MUST run nested commands in real `bash`, and in `zsh` when it is installed, with a fake `git`, in a temporary folder and with a `PATH` that holds only harmless tools. It has a fixed seed and takes a few seconds. It fails when a guarded command ran and the guard gives a weaker answer than with the proof switched off (D14), or no question.
- **FR-019**: The 252 tests of `tests/test_git_guard.py` MUST stay as they are, except the 5 rows of H2 (deny to no question) and three `test_ng52` rows (a more exact reason text).

### The rows that are never weaker than today

`git --no-pager add -A` in a heredoc for `bash`; `git 0<<'EOF' push --force`; `$(true) git add -A` and `$(true)git add -A`; `git log --format="$(case x in x) git add -A;; esac)"` with and without the quotes; an unquoted heredoc with an end word from a line join; `((n=1 << wait))`, then `git add -A`, then `wait`; `git -c user.name='A B' commit` and `git -C 'my repo' push --force` in a heredoc for `bash`; `"$`, a line join, `(git commit -m x)"`; a `# git ` comment with 36 hyphens in a python heredoc; `git commit$(true)`; `git add "$(dirname README.md)"`; `git $'commit'`; a python `subprocess.run` list over two lines; `PATH+=:/tmp/x` in front of a `cat` heredoc.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: All six repro cases of the issue give no question (today: 0 of 6).
- **SC-002**: All four missed commands of the issue, and each form of FR-003 to FR-005, give the answer of the guarded command alone (the commit form as D10 says).
- **SC-003**: On 29,136 real commands of past sessions, the guard gives at least 400 fewer questions and denials than today (2,751), and at most 15 commands get a stricter answer. Each of those is looked at and is right or is a give-up.
- **SC-004**: In a run of 10 minutes of the generator, no guarded command runs with a weaker answer than FR-018 allows.
- **SC-005**: `python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py` passes, and no test outside FR-019 changed its expected answer.
- **SC-006**: The guard file grows by less than the test build did (293 lines).

## Assumptions

- The guard protects against mistakes, not against a person or an agent that hides a command on purpose. D15 names what it still does not see, and D17 and D24 name the four forms that stay weaker than today (K3, K9, K10 and K12 of `research.md`).
- The Bash tool runs the command in the user's shell, `bash` or `zsh`. A form that only one of them reads as a command counts as a command.
- The hook files that worker 165 owns do not need a change: `skills/st-handoff/`, `hooks/st-session-start.sh` and `docs/harness/`.
- The version bump comes after the merge, from the orchestrator.
