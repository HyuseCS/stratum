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
- the lock form (D15): `m = re.match(r"bash (\S+)", command)` matches; `W = m.group(1).strip("'\"")` holds only `[\w./+-]` characters and does not start with `-` (`re.fullmatch`, so no `$(...)`, backtick, `;`, `&` or `|` hides in the path word, and bash cannot read it as an option); a leading `~/` is accepted only when the word has no quotes, because bash does not expand a quoted `~`; and the word resolves to `LOCK` (`os.path.realpath(os.path.join(cwd, os.path.expanduser(W))) == LOCK`). `is_lock(cwd, w)` does both checks, for `request()` and for the lead word of `bash_ok()`; and `command[m.end():] == " -- bash -c '" + test.replace("'", "'\\''") + "'"` exactly. A double-quoted inner part, an extra space, flag, redirect, pipe or trailing word means no match.

A commit that `bash_ok()` stops still writes `never-list` (as today). Edit tools are unchanged.

## C3. Commit segment rule (`hooks/st-approve.py` `commit_check()`, FR-009)

After the existing `for words, heredoc in commands:` loop and before the branch read: for the first segment `words` with `words[0] != "git"`, return `drop(root, "segment", words[0], command)`. The loop and its rules stay as they are, so `commit-never`, `unjudgeable`, `git-word` and `flag` keep firing first.

`split_commands()` closes the current segment when it meets a fused separator-redirect token (`&>`, `;>`, `|>` and the like, a token of only `&|;()<>` characters that holds `<` or `>` and is not a plain redirect), so a command after such a token is a segment of its own and gets the `segment` check. A plain redirect token (`>`, `>>`, `<`, `<<`, `<<<`, `&>`, `&>>`, `>&`, `<&`, `>|`, `<>`) drops its target word and does not close the segment.

## C3b. Lock 2 for split names, real paths and `$'...'` (`hooks/st-approve.py` `lock2()`, D14, D16, D17, D18, D19, D20, FR-006)

In the Bash branch of `lock2()`, keep every rule of today. Three changes, all built on today's `words` list:

1. `$'` with `.stratum` (D18, replaces the `$'`-as-quote step of D16). Deny when the raw command text holds `$'` anywhere and some piece of the command (rule 3 below) names `.stratum`. This closes the ANSI-C escape forms that spell `approve` after a plain `.stratum`: `.stratum/$'approve'/test`, `.stratum/$'\x61pprove'/test`, `.stratum/$'\141pprove'/test`.
2. Real path (D16 a). Deny when, for some word `w`, `locked_path(os.path.realpath(os.path.join(cwd, w)))` is true. `cwd` is the hook's `cwd` (already a real path). If `os.path.realpath` raises `ValueError` (for example a NUL in a word), `lock2()` returns `True` (deny, fail closed). This catches `echo x > approve/test` with cwd `<wt>/.stratum` (a `cd .stratum` in an earlier call), and `echo x > s/approve/test` where `s` is a symlink to `.stratum` (made in an earlier call).
3. Split names (D14, D17). The three lock names are the constant `LOCKED_NAMES` (`approve`, `autonomous`, `worker`). For each word, `ps` = its non-empty pieces split on `[/{},]`.
   - A piece names `.stratum` with `stratum_part(p)`, the same test `grant_lock()` uses (`stratum_part()` in `hooks/st-approve.py`, shared by `lock2()` and `grant_lock()`): it holds `.stratum`, or it holds a glob character (`GLOB`), starts with `.` and `fnmatch.fnmatchcase(".stratum", piece)` is true. So `*` alone does not name `.stratum` (bash `*` skips dot names too).
   - A piece names `approve`, `autonomous` or `worker` when it equals the name, or when it holds a glob character, `fnmatch.fnmatchcase(<name>, piece)` is true, and either the piece holds a letter (`[A-Za-z]`) or the piece just before it in the same word names `.stratum` (D17: a glob piece with no letters, such as `*` or `?`, counts only right after `.stratum/`). Equality, not "holds": `test_st_worker.sh` does not name `worker`.
   - Deny when some piece of the command names `.stratum` and some piece names `approve`, `autonomous` or `worker`.

Must deny with the lock-2 reason (worker session, PreToolUse; TL8): `cd .stratum && echo x > approve/test`, `echo x > .stratum/appr*/test`, `echo x > .stratum/{approve,x}/test`, `ln -s .stratum s && echo x > s/approve/test`, `cd .stratum/approve && echo x > test`, `echo x > approve/test` with cwd `<wt>/.stratum`, `echo x > s/approve/test` with `<wt>/s` a symlink to `.stratum`, `echo x > .stratum/$'approve'/test`, `echo x > .stratum/$'\x61pprove'/test`, `echo x > .stratum/$'\141pprove'/test`, `ls .stratum/*`.
Denied before lock 2 (TL11): `echo x > .stratum/*/test` gets the grant-lock deny (`grant_lock()` runs first in `main()`), on the base too.
Must stay silent (worker session, PreToolUse; TL10): `ls .stratum`, `cat .stratum/state.json`, `bash tests/test_st_worker.sh`, `grep -r approve src`, `ls src/*`, `cat .stratum/state.json && ls src/*`, `printf $'a\tb\n'`.
Known over-match (D17, D18): a commit message that names `.stratum` and `approve`, `autonomous` or `worker`, such as `git commit -m 'docs: worker reads .stratum state'`, is denied, and so is any command that names `.stratum` and holds `$'`, such as `printf $'a\tb\n' > out.txt && cat .stratum/state.json`. Both are rare, and the deny text says why.
Known limit (D19, D20): lock 2 is a text check, not a wall. Shell tricks get past it, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall. These routes get no pin.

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
- Test command rule: in autonomous build mode the orchestrator gets only the test command of the round, the one in the /goal condition, word for word or in the test lock form above, with each `'` of the test command written as `'\''` inside the lock form. Run it as it is, as one Bash call: add no `cd`, pipe, redirect, `2>&1` or `| tail`. Any other command waits for the user.
```

## C8. README.md, the autonomous build mode bullet (FR-012, W15)

Replace only the bullet that starts `- **Autonomous build mode.**`. New text:

```text
- **Autonomous build mode.** In autonomous build mode a worker's permission prompt goes to the orchestrator, which approves only the worker's test command, an edit inside the worker's worktree, or a commit of the task's own files on the worker's own branch with no `--amend` and no `--no-verify`, one time. A lint is approved only as a part of the test command. Never put `st-worker.sh` on a permission allow list: each `approve` call names the full command it approves, and your permission check must see it. The hook acts only while autonomous build mode is on for the orchestrator's session (the main checkout's `.stratum/autonomous/` folder holds an entry named with the session id in the worker's session file). It sends a Bash command that is not a commit only when the command is the worker's test command word for word, or that command in the test lock form `bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'`, with each `'` in the test command written as `'\''`. The test command is the `--test` of `st-worker.sh start`, `adopt` or the latest `followup`, stored in the worker's `.stratum/approve/test`. The hook gives no answer to any other command, so its prompt goes to you, and `st-worker.sh answer` sends no one-time yes on a permission dialog of a worker in autonomous build mode. The dialog also shows in the worker pane while the orchestrator decides, and a key there answers it at once: Enter means Yes, because Yes is already selected, and a later answer from the hook changes nothing (seen with Claude Code 2.1.354). For a commit it checks that each part of the command starts with `git add` or `git commit`, the branch is the worker's, every staged file is one the task owns, and there is no `--amend`, no `--no-verify` and no option it does not know. A commit on the worker's own branch runs with no prompt (`commit: auto`), so it is checked at the review, not here. In a worker session, a check before every Bash command, Edit, Write, Read, Grep and Glob blocks any that touches `.stratum/approve/`, `.stratum/autonomous` or `.stratum/worker` (for Bash, also a command that names `.stratum` and `approve`, `autonomous` or `worker` in separate words or by a glob or brace, any command that names `.stratum` and holds `$'`, and a path that leads there through a symlink or from the current folder), and any Bash command that runs `st-worker.sh` with `approve`, `pass`, `autonomous-on`, `autonomous-off`, `wait`, `start`, `resend`, `followup`, `watch` or `adopt`. It also blocks an Edit, Write, MultiEdit or NotebookEdit of `.stratum/git-guard.json`, and a Bash command that names that file unless each of its commands is a read (`cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat` or `diff`) with no redirect other than to `/dev/null`. Workers run as the same OS user as you, so this is a guard against mistakes and simple prompt injection, not a wall: a worker that works around it on purpose, for example by building that path at run time, is not stopped. The check on the stored test command in `.stratum/approve/test` is a text check too. Shell tricks get past it and can change the file, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). Such a command is not the test command, so its prompt goes to you, unless Claude Code runs it with no prompt (an allow rule or the worker's own classifier). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall. A write outside the worker's worktree still prompts and goes to the user.
```

W15 pins the first sentence. W15c compares the whole README bullet with the block above, so the test holds no copy of it.

## C9. `skills/st-worker/SKILL.md`

US1 (T007):

- a. In the `approval` item, replace `(a test, a lint, an edit inside the worker's own worktree, or a commit as the next line says)` with `(the worker's test command, word for word or in the test lock form, an edit inside the worker's own worktree, or a commit as the next line says)`.
- b. In the `blocked` item, replace ``A `dropped` line names the rule that kept the commit out of the approve channel:`` with ``A `dropped` line names the rule that kept the command out of the approve channel (`not-test`: not the worker's test command; `segment`: a commit with a part that does not start with `git add` or `git commit`):``.
- c. In step 13, replace ``[--autonomous --task <file>]`. Pass `--autonomous --task <file>` only while autonomous build mode is on, with the task's `Owns:` line in that file;`` with ``[--autonomous --task <file> --test <cmd>]`. Pass `--autonomous --task <file> --test <cmd>` only while autonomous build mode is on, with the task's `Owns:` line in that file and the task's test command;``.

US3 (T013):

- d. In the K15 sentence, replace `(it stays the user's even when they say yes), or the user's typed answer` with `(it stays the user's even when they say yes), it is a permission dialog of a worker in autonomous build mode, or the user's typed answer`.
- e. In the normal-mode dialog paragraph, right after ``Normal mode has no request id, so `approve` and `pass` are not used.``, add: ``A permission dialog of a worker in autonomous build mode (its worktree has `.stratum/approve`) never gets a one-time yes: `answer` refuses it and sends only its No or the rerun text, so tell the user the worker's workspace, the tab and the exact dialog text.``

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
