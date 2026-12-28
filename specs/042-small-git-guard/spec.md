# Feature Specification: a small git guard with Claude Code's own permission rules

**Feature Branch**: `stratum-187_small` (feature folder `042-small-git-guard`)

**Created**: 2026-12-28

**Status**: Draft

**Input**: User description: "Issue #187, option O3: retire the shell parser of the git guard. Claude Code's own permission rules (ask and deny) stop the risky git commands. A small hook keeps only what those rules cannot do: the commit setting, the commit message check, commits of subagents, and the worker's branch. No question only because the text is hard to read." Decisions are in `decisions.md`, facts in `research/guard-need.md`.

## Terms

- **Rule**: one entry in `permissions.deny` or `permissions.ask` of a Claude Code settings file. Claude Code itself reads it. A **deny** rule stops the command and the agent gets an error. An **ask** rule shows the user a question, also in auto mode.
- **The short list**: the rules of FR-001 and FR-002.
- **Guard hook**: the Stratum hook that runs before a Bash command. After this feature it looks only at commits.
- **Commit setting**: `commit` with the value `auto`, `ask` or `deny`, from `.stratum/git-guard.json`, else from the plugin option.
- **Old settings**: `worktree_remove`, `worktree_prune`, `branch_delete`, `reset_hard`, `clean`, `discard`, `force_push` and `push`.
- **Stricter value**: an old setting in `.stratum/git-guard.json` that stops more than the short list: `ask` or `deny` for `worktree_remove`, `worktree_prune`, `branch_delete`, `reset_hard`, `clean` or `discard`, and `deny` for `force_push`.
- **Feature branch**: a branch that is not the default branch of the project's `origin` and whose name does not end in `main`, `master` or the name of the default branch, is not the name of another remote, does not start with `v` and have a dot, does not start with `@` or `tags/`, and does not have `refs/tags/` in it. So `add-domain`, `v2.1-fix`, `@team/feature` and `prefs/tags/editor` are none: a push of them asks (S9, S24, S53).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Harmless commands run without a question (Priority: P1)

An agent runs an everyday command that holds `"$(...)"`, a loop, a heredoc or a comment, and a git command that changes nothing, or only text about git. The command runs. The user gets no question and the agent gets no refusal.

**Why this priority**: This is issue #187. Of 29,136 real commands, the guard could not read 648 and stopped each of them only for that reason.

**Independent Test**: Run the harmless commands of SC-002 in a live session with the plugin in auto mode. Each one runs.

**Acceptance Scenarios**:

1. **Given** a project with the short list, **When** an agent runs `for f in a.txt; do echo "$(basename "$f")"; git log -1 --oneline; done`, **Then** it runs with no question.
2. **Given** the same project, **When** a command has a heredoc whose text names `git push --force`, **Then** it runs with no question from Stratum.
3. **Given** a command that the guard hook cannot read, **When** no commit is in it, **Then** the hook says nothing.

---

### User Story 2 - Claude Code's own rules stop the risky commands (Priority: P1)

The project has the short list in its settings. An agent that stages everything, skips the git hooks or deletes a remote branch gets a refusal. A force push, a push to `main` or `master` and a push that names no branch ask the user. A push that names a feature branch runs.

**Why this priority**: Without it the change only removes protection.

**Independent Test**: Run each command of the two tables in "Functional Requirements" in a live session with the rules, and again without them. With the rules each one is refused or asks. Without them it runs.

**Acceptance Scenarios**:

1. **Given** the short list, **When** an agent runs `git add -A`, also as `git -C . add -A` or in a chain, **Then** it is refused.
2. **Given** the short list, **When** an agent runs `git push origin main`, also after `ls &&`, in `$(...)`, in a loop or on line 3, **Then** the user is asked.
3. **Given** the short list, **When** an agent runs `git push -u origin my-feature`, **Then** no Stratum rule and no Stratum hook asks.
4. **Given** the short list, **When** an agent runs `git reset --hard`, **Then** no Stratum rule and no Stratum hook asks: auto mode judges it.

---

### User Story 3 - The commit rules stay (Priority: P1)

A commit in a project still follows the project's commit setting. A message with an AI line is refused. A Stratum subagent does not commit, except `st-git`. A worker commits only on its own branch.

**Why this priority**: Permission rules cannot check a message, an agent or a branch, so this part would be lost.

**Independent Test**: The tests of the guard hook: each check has one commit that it stops and one that it lets pass.

**Acceptance Scenarios**:

1. **Given** the commit setting `ask`, **When** the agent commits, **Then** the user is asked and sees the staged files.
2. **Given** the commit setting `auto`, **When** the agent commits with a good message, **Then** it runs with no question.
3. **Given** any setting, **When** the message has a `Co-Authored-By:` or "Generated with" line, **Then** the commit is refused and the agent is told what to remove.
4. **Given** a commit call with a heredoc, a backtick or `$(...)`, **When** the agent runs it, **Then** it is refused with the form to use, and the user gets no question.
5. **Given** a worker whose branch is `x`, **When** it commits while another branch is checked out, **Then** the user is asked.

---

### User Story 4 - A project gets the rules, and nobody loses protection without a word (Priority: P1)

The user updates the plugin. At the next session start, a line says that the project has no git rules yet and names the command to run. `/stratum:st-update` shows what it will write, asks, and writes it. A project with stricter old settings is asked if it wants to keep them. A new project gets the rules from `/stratum:st-init`.

**Why this priority**: The old guard goes away with the plugin update. Until the rules are in place, only auto mode protects the project.

**Independent Test**: In a throwaway project with an old `.stratum/git-guard.json`, start a session (the line shows), run the update steps with each answer, and start again (the line is gone).

**Acceptance Scenarios**:

1. **Given** a project without the complete short list, **When** a session starts, **Then** the user is told that the git rules are missing and which command adds them.
2. **Given** the same project, **When** the user says yes in `/stratum:st-update`, **Then** the missing rules are added, each other entry of the file stays, and a second run changes nothing.
3. **Given** a guard file with `"reset_hard": "ask"`, **When** the user answers "keep", **Then** rules that ask for `git reset --hard` are added too. **When** the user answers "short list", **Then** they are not. In both cases the old settings leave the guard file and `commit` stays.
4. **Given** no answer yet, **When** `/stratum:st-update` stops, **Then** no file has changed.
5. **Given** a team project, **When** the user picks "only this machine", **Then** the rules go to the settings file that git ignores, and they hold in each worktree of the project too.

---

### User Story 5 - A push runs when it should, and only then (Priority: P2)

A session or a worker opens its PR and pushes its review fixes without a key from the user, because the Approve at the gate of `/stratum:st-pr` was the user's word. An agent does not push at any other time unless the user asks.

**Why this priority**: It closes the cause of issue #192, where the user's yes did not reach the guard.

**Independent Test**: A live worker-like session with the plugin runs `git push -u origin <its branch>`: no Stratum question. The texts for agents name the three cases.

**Acceptance Scenarios**:

1. **Given** an Approve at the `/stratum:st-pr` gate in a worker, **When** the worker pushes its branch, **Then** no Stratum question shows.
2. **Given** finished work and no Approve and no word of the user, **When** an agent reads its instructions, **Then** they say not to push.

### Edge Cases

- A settings file that is not valid JSON: nothing is written, and the user gets the file name.
- A project whose default branch is not `main` or `master`: a push to it asks too.
- A linked worktree whose branch does not have the shared settings file yet: the session start line shows there.
- A session with the plugin in a git repo that has no `.stratum/` folder: the session start line shows and names `/stratum:st-init`.
- A user who has the rules in the user settings file: they count, and no line shows.
- A plain `git commit` whose message names a risky command, such as 'the push to main asks': it commits. Two exceptions, both a wrong stop: a message with ` --no-verify`, ` -n ` or ` -c core.hooksPath`, or with ` -n` at the end (S14, S36), and a commit with `git -C` or `git -c` in front.
- A guard file or plugin option that still holds old settings: they have no effect and cause no error, and the session start line says so for stricter values in the guard file. For plugin options, `/stratum:st-update` and README say so (S26).
- Two commits in one command: each message is checked.
- A commit with quotes that cannot be read: it is refused with the form to use. The user gets no question.

## Requirements *(mandatory)*

### Functional Requirements

The rules and the hook stop the mistakes of an agent that writes a command in a usual way. A rare spelling that gets past them is a known gap (S23), not a fault to fix with one more condition: such conditions are what made the old parser fail (issue #187). Rare means that none of the 29,136 saved commands has it, and `plan.md` then names it. A form that one of them has and that gets past is a fault, except a command behind another program, such as `bash -c`, `xargs` or a script: no rule can see that.

**The rules (D29, D31, D32)**

- **FR-001**: The short list MUST refuse these commands:

  | Refused | Also in these forms |
  |---|---|
  | `git add -A` | `--all`, `git add .` |
  | `--no-verify` on any git command | `git commit -n`, `-nm`, `-anm`, `git -c core.hooksPath=...` |
  | delete of a remote branch | `--delete`, `-d`, `git push origin :branch`, `--mirror`, `--prune` |

- **FR-002**: The short list MUST ask the user for these commands:

  | Asks | Also in these forms |
  |---|---|
  | force push | `--force`, `-f`, `--force-with-lease`, `+branch` |
  | push to `main` or `master` | `HEAD:main`, `HEAD:refs/heads/main`, `-u origin main`, with more words behind it |
  | push that names no branch | `git push`, `git push origin`, `git push origin HEAD`, `git push origin HEAD feature`, the same with `-q`, `--quiet`, `-v`, `-u`, each push with `--follow-tags`, `git push origin @`, `--all`, `--tags`, another remote alone, a name that comes from a variable or `$(...)`, a tag such as `v1.0.0` (S24) |

- **FR-003**: The rules of FR-001 and FR-002 MUST also hold with `git -C <folder>` and `git -c <key>=<value>` in front, in a chain, in `$(...)`, in a subshell, in a loop, on a later line, and after `VAR=x` or `timeout`.
- **FR-004**: A push that names a feature branch in plain text, with its options in front of the remote and none of the options of FR-001 and FR-002 (such as `--tags` and `--follow-tags`), MUST run with no question from Stratum, in the main session, in a subagent and in a worker.
- **FR-005**: Stratum MUST have no rule for `reset --hard`, `clean`, discard, branch delete, worktree remove and prune, `rebase`, `git config` and `git remote`, except in a project that keeps its stricter values (FR-010).
- **FR-006**: The guard hook MUST NOT stop or ask for any command that has no commit in it (see Known gaps in plan.md).

**Setup and update (D30, D34)**

- **FR-007**: `/stratum:st-init` MUST show the short list and write it into the project's settings after the user's OK.
- **FR-008**: `/stratum:st-update` MUST list the missing rules of each checkout and add them after the user's OK. It keeps each other entry of the file, and a rule that is there is not added again.
- **FR-009**: Both MUST ask where the rules go: `.claude/settings.json` (the whole team, through git) or `.claude/settings.local.json` of the main checkout (only this machine, all worktrees).
- **FR-010**: For a guard file with stricter values, `/stratum:st-update` MUST show them and ask: keep them as built-in rules, or take the short list. Before the answer nothing changes. After it, the old settings are removed from the guard file, with "keep" only when the kept rules are written in each checkout (S19). The kept rules go into the local file of this machine in both cases of FR-009, because the old values held there on each branch and in each subfolder.
- **FR-011**: At session start Stratum MUST say in one line that rules of the short list are missing, or that the guard file holds stricter values that have no effect, and name the command that solves it. It says nothing when the rules are complete in the project, local or user settings.
- **FR-012**: Stratum MUST write no settings file without the user's OK, and never the user settings file for these rules.

**Commits (D35, S1, S2, S3)**

- **FR-013**: The commit setting of the project where the session runs MUST decide for each commit of that session: `auto` runs, `ask` asks and shows the staged files, `deny` refuses. The commit grant of a run keeps its present effect: it does not count on the default branch, nor for a call that can go to another folder or branch (FR-017).
- **FR-014**: A commit message with a `Co-Authored-By:` line or a "Generated with/by Claude or Anthropic" line MUST be refused, also as `--trailer`. The text of a `-F <file>` message is not read, as today. In a project with `.stratum/commit-standard`, a subject that is not in the standard form MUST be refused.
- **FR-015**: A commit call with a heredoc, a backtick, `$(...)`, `<(...)`, a backslash line break or quotes that cannot be read MUST be refused with the form to use. It MUST NOT ask the user.
- **FR-016**: A commit by a Stratum subagent other than `st-git` MUST be refused.
- **FR-017**: In a worker, a commit while another branch than the worker's own is checked out in the folder of the call, or from a folder outside the worker's own checkout, MUST ask. So MUST one whose call can go to another folder or branch: it has a `cd` or `pushd` to another folder, the word `checkout`, `GIT_DIR=` or `GIT_WORK_TREE=`, an option in front of the git command, or a git command other than `add`, `commit`, `diff`, `log`, `mv`, `push`, `restore`, `rev-parse`, `rm`, `show` and `status` (S31, S35).
- **FR-018**: `git commit --amend` MUST follow the same checks as each other commit, and no extra question.

**Settings and workers (S5, D32, D33)**

- **FR-019**: The old settings MUST be gone from the plugin options, from what `/stratum:st-init` writes and from what `/stratum:st-status` shows. A leftover value MUST cause no error.
- **FR-020**: The worker start option for a push with no key (`--push`) and its data in the worker's guard file MUST be gone, because each worker can now push its own branch.
- **FR-021**: The instructions MUST say that an agent pushes only in three cases: to open the PR after the Approve of `/stratum:st-pr`, for fixes of that open PR, and when the user asks.
- **FR-022**: `README.md`, `DESIGN.md` and the harness docs MUST describe the new guard, its known gaps, and what auto mode judges.

### Key Entities

- **Short list**: one file in the plugin that holds the rules, and the extra rules for each old setting. Setup, update, the session start line and the tests read the same file.
- **Guard file** (`.stratum/git-guard.json`): `commit`, and in a worker `branch`. Per machine, ignored by git.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In live sessions with the plugin and the short list, each command form of FR-001 is refused and each one of FR-002 asks, 100% of the tested forms. The same commands run when the rules are taken out.
- **SC-002**: In the same live sessions, each of these runs with no Stratum question: the six repro cases of issue #187 (1, 2, 3, 4a, 4b, 4c), a heredoc that only names a push, `git log` with quotes in `$(...)`, `git add ./file`, a plain `git commit` whose message names a push to main, and `git push origin <feature branch>`.
- **SC-003**: On the 29,136 saved real commands, the guard hook finds a commit in exactly the commands in which a real Bash parser (tree-sitter-bash) finds one, so it stops or asks for no command without a commit. Measured on 2026-12-28: 2,338 commands with a commit, 0 different. The old guard stopped 2,535 with the user's settings.
- **SC-004**: The guard hook file has fewer than 300 lines (763 before the build, 231 after it) and no code that looks for a risky command in shell text.
- **SC-005**: A project that updates the plugin and does nothing else sees the session start line each time a session starts, resumes, or goes on after `/clear` or a compaction, until the rules are in place. A forked session and one that already runs at the update do not show it.
- **SC-006**: `/stratum:st-update` run two times in a row changes files only the first time.

## Assumptions

- Auto mode is the main judge for all commands outside the short list, and it can miss one. Its makers measured a miss rate (17% of the bad actions in their test). The user accepted this with D29 and D31.
- The rules are no security wall. Claude Code's docs say that a rule matches the text of a command, so `/usr/bin/git push`, `bash -c '...'` and rare spellings (S23) get past it. The old guard had the same gap for `bash -c`.
- Rules can match text by mistake in rare cases: 5 of 60,339 git commands (4 `git -C ... stash push` and 1 `git -C ... commit`, for words in their message) would ask.
- Out of scope: other agents such as Codex, the approve channel of autonomous build mode, server rules on GitHub, a version bump, and changes in other projects or in the user's own settings.
- `/stratum:st-update` asks in each project one time. The user's projects get the question of FR-010 when the user runs it there.
