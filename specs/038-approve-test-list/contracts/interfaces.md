# Contracts: Approve-hook test allow list (038)

Tests and code use these strings word for word. `<LOCK>` is the hook's `LOCK` (the real path of `<plugin root>/scripts/st-lock.sh`). `$N` is `worker-<id in lower case>`.

## C1. Stored test reader (`hooks/st-approve.py`)

`stored_test(root)` reads all of `<root>/.stratum/approve/test` as UTF-8 (errors replaced). It removes one final `\n`. It returns the rest only when the rest is not empty, is not only white space, and holds no `\n`. Else, or on any `OSError` or `ValueError`, it returns no test. Do not use `first_line()`.

## C2. Bash request rule (`hooks/st-approve.py` `request()`, FR-005, FR-007, FR-008)

For a Bash command that is not a commit (the existing `commit` test):

1. When `bash_ok()` fails on the command or on its joined form (as today), or
2. when there is no stored test (C1), or
3. when the command is not the stored test,

the hook writes `drop(root, "not-test", "", command)`, writes nothing to stdout and returns. It never writes a deny.

"The command is the stored test" means one of:

- `command == test`, or
- `shell_tokens(command)` is exactly `["bash", W, "--", "bash", "-c", test]` and `os.path.realpath(os.path.join(cwd, os.path.expanduser(W))) == LOCK`. A `ValueError` from `shell_tokens` means no match.

A commit that `bash_ok()` stops still writes `never-list` (as today). Edit tools are unchanged.

## C3. Commit segment rule (`hooks/st-approve.py` `commit_check()`, FR-009)

After the existing `for words, heredoc in commands:` loop and before the branch read: for the first segment `words` with `words[0] != "git"`, return `drop(root, "segment", words[0], command)`. The loop and its rules stay as they are, so `commit-never`, `unjudgeable`, `git-word` and `flag` keep firing first.

## C4. `dropped` line

As today: `<rule>\t<detail>\t<command>`. New rows: `not-test\t\t<command>`, `segment\t<first word>\t<command>`.

## C5. `scripts/st-worker.sh` interface

- Usage line, adopt part, word for word: `adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file> --test <cmd>]`
- Option `case`: `"adopt --test"` sets `test`, like `"start --test"`.
- `adopt` check: `--autonomous` needs both `--task` and `--test`; `--task` or `--test` without `--autonomous` is a usage error (exit 2), as ADP62 to ADP65 pin.
- One-line check: also for `adopt` with `--autonomous`, with its message as today: `Test command must be one line with no ( or ).` (exit 1, before any herdr call or file write).
- Store writes (E1): `printf '%s\n' "$test"` to `$WT/.stratum/approve/test` (local `start`), and ` && printf '%s\n' $(printf %q "$test") > $Q/.stratum/approve/test` added to the remote `start` and the `adopt` write strings, after the `session` write.
- `followup`, worker with `.stratum/approve`: after the Owns append, `printf '%s\n' "$test" | rx "[ ! -L $Q/.stratum/approve/test ] && cat >$Q/.stratum/approve/test"`, else `stop "cannot write the test command in $WT"`.
- "Autonomous worker" for `goal` and `answer`: `rx "[ ! -e $Q/.stratum/approve ] && [ ! -L $Q/.stratum/approve ]"` exits non-zero.

## C6. `scripts/st-worker.sh` messages

- `goal`, autonomous worker, `--test` not equal to `$(rx "cat -- $Q/.stratum/approve/test")` (a missing file included), right after `find_worker`, exit 1, no prompt sent:
  `Test command differs from the one stored for $N. Goal refused.`
- `answer`, permission dialog, the key is a one-time yes (`y` set), autonomous worker (after `find_worker`), exit 1, nothing sent. This check runs before the never check:
  `Worker $N is in autonomous build mode: only the user answers its permission prompt. Nothing sent. Tell the user the workspace, the tab and the prompt.`
- `followup` store write failure: `stopped: cannot write the test command in $WT` (through `stop`).

## C7. Brief line (FR-011)

Only with `--autonomous`, in `## Facts`, printed right after the `- Result file:` line:

```text
- Test command rule: in autonomous build mode the orchestrator gets only the test command of the round, the one in the /goal condition, word for word or in the test lock form above. Run it as it is, as one Bash call: add no `cd`, pipe, redirect, `2>&1` or `| tail`. Any other command waits for the user.
```

## C8. README.md, the autonomous build mode bullet (FR-012, W15)

Replace only the bullet that starts `- **Autonomous build mode.**`. New text:

```text
- **Autonomous build mode.** In autonomous build mode a worker's permission prompt goes to the orchestrator, which approves only the worker's test command, an edit inside the worker's worktree, or a commit of the task's own files on the worker's own branch with no `--amend` and no `--no-verify`, one time. A lint is approved only as a part of the test command. Never put `st-worker.sh` on a permission allow list: each `approve` call names the full command it approves, and your permission check must see it. The hook acts only while autonomous build mode is on for the orchestrator's session (the main checkout's `.stratum/autonomous/` folder holds an entry named with the session id in the worker's session file). It sends a Bash command that is not a commit only when the command is the worker's test command word for word, or that command in the test lock form `bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'`. The test command is the `--test` of `st-worker.sh start`, `adopt` or the latest `followup`, stored in the worker's `.stratum/approve/test`. The hook gives no answer to any other command, so its prompt goes to you, and `st-worker.sh answer` sends no one-time yes on a permission dialog of a worker in autonomous build mode. For a commit it checks that each part of the command starts with `git add` or `git commit`, the branch is the worker's, every staged file is one the task owns, and there is no `--amend`, no `--no-verify` and no option it does not know. A commit on the worker's own branch runs with no prompt (`commit: auto`), so it is checked at the review, not here. In a worker session, a check before every Bash command, Edit, Write, Read, Grep and Glob blocks any that touches `.stratum/approve/`, `.stratum/autonomous` or `.stratum/worker`, and any Bash command that runs `st-worker.sh` with `approve`, `pass`, `autonomous-on`, `autonomous-off`, `wait`, `start`, `resend`, `followup`, `watch` or `adopt`. It also blocks an Edit, Write, MultiEdit or NotebookEdit of `.stratum/git-guard.json`, and a Bash command that names that file unless each of its commands is a read (`cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat` or `diff`) with no redirect other than to `/dev/null`. Workers run as the same OS user as you, so this is a guard against mistakes and simple prompt injection, not a wall: a worker that works around it on purpose, for example by building that path at run time, is not stopped. The stored test command has the same limit: a Bash command that builds the path `.stratum/approve/test` at run time can change it. That command is not the test command, so its prompt goes to you, unless Claude Code runs it with no prompt (an allow rule or the worker's own classifier). A write outside the worker's worktree still prompts and goes to the user.
```

W15 pins the text after `- **Autonomous build mode.** `.

## C9. `skills/st-worker/SKILL.md`

US1 (T007):

- a. In the `approval` item, replace `(a test, a lint, an edit inside the worker's own worktree, or a commit as the next line says)` with `(the worker's test command, word for word or in the test lock form, an edit inside the worker's own worktree, or a commit as the next line says)`.
- b. In the `blocked` item, replace ``A `dropped` line names the rule that kept the commit out of the approve channel:`` with ``A `dropped` line names the rule that kept the command out of the approve channel (`not-test`: not the worker's test command; `segment`: a commit with a part that does not start with `git add` or `git commit`):``.
- c. In step 13, replace ``[--autonomous --task <file>]`. Pass `--autonomous --task <file>` only while autonomous build mode is on, with the task's `Owns:` line in that file;`` with ``[--autonomous --task <file> --test <cmd>]`. Pass `--autonomous --task <file> --test <cmd>` only while autonomous build mode is on, with the task's `Owns:` line in that file and the task's test command;``.

US3 (T013):

- d. In the K15 sentence, replace `(it stays the user's even when they say yes), or the user's typed answer` with `(it stays the user's even when they say yes), it is a permission dialog of a worker in autonomous build mode, or the user's typed answer`.
- e. In the normal-mode dialog paragraph, right after ``Normal mode has no request id, so `approve` and `pass` are not used.``, add: ``A permission dialog of a worker in autonomous build mode (its worktree has `.stratum/approve`) gets no one-time yes: `answer` refuses it and sends only its No or the rerun text, so tell the user the worker's workspace, the tab and the exact dialog text.``

## C10. `agents/st-monitor.md` and the fenced block of `specs/022-worker-monitors/contracts/monitor-agent.md` (same edits in both, pin D1)

- f. Step 1: replace `(a dialog on the never list stays the user's, also after a yes)` with `(a dialog on the never list stays the user's, also after a yes, and so does a permission dialog of a worker in autonomous build mode)`.
- g. `## What you settle`, the item that starts `- A permission dialog that shows the whole command or path`: append at the end of that line `` A worker in autonomous build mode gets no yes: `answer` refuses it, so end with `needs you`.``

## C11. `specs/010-workflow-overhaul/spec.md`

- Line 148: `(a test, a lint,` becomes `(its test command,`.
- FR-019, line 322 ends `prompts (the` and line 323 becomes `  worker's test command word for word (feature 038), an edit in the worker's own worktree, or a commit in the worker's own worktree,`.

## C12. Harness model (then rebuild `docs/harness/README.md`)

- `docs/harness/model/data.c4`, `approve` summary: `A worker folder with the files it owns, the session id and the test command. st-worker.sh start, adopt and followup write it, st-approve.py reads it.`
- `docs/harness/model/hooks.c4`, `st-approve-py` summary: `Denies worker access to the approve and autonomous folders. In an autonomous run it writes a request only for the worker test command, an edit or a commit, and allows it on an ok answer.`
- `docs/harness/model/hooks.c4`, relation `hooks.st-approve-py -[reads]-> stratum.approve`: `session id, owned paths, test command, ok and user answer files`.
- `docs/harness/model/scripts.c4`, relation `scripts.st-worker-sh -[reads]-> stratum.approve`: `request files, the session id and the test command`.
- `docs/harness/model/scripts.c4`, relation `scripts.st-worker-sh -[writes]-> stratum.approve`: `owns, session and test files, ok and user answer files, deleted at close`.
- Rebuild: `rm docs/harness/README.md && npx -y likec4@1.60.0 export markdown docs/harness`.
