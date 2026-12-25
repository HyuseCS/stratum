# Contracts: Worker adopt, autonomous text and no-key push

Each exact string is written here one time. Tests and build tasks cite the section number. `<id>` is the task id as given, `N` is `worker-<id in lower case>`, `<B>` is the worker branch.

## 1. `st-worker.sh adopt`

### 1.1 Command line

```text
st-worker.sh adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file>]
```

The usage line (`scripts/st-worker.sh:3`) gets ` | adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file>]` right after the `start` form.

Usage (the usage line on stderr, exit 2, no herdr call):

- no `--pane` or no `--roster`;
- `--autonomous` with no `--task`, or `--task` with no `--autonomous`;
- a pane id that does not match `^[A-Za-z0-9][A-Za-z0-9:_-]{0,63}$`;
- any other option (`--test`, `--lane`, `--repo`, ...).

### 1.2 Refusals

One line on stderr, exit 1. Each comes before the first write and before the first rename: no file and no herdr name changes. Kept messages of today are marked "(today)".

| # | Case | Message |
|---|------|---------|
| A1 | run from a worker worktree (always) | `Run this from the orchestrator's checkout, not a worker worktree.` (today) |
| A2 | `--autonomous` while autonomous build mode is off for this session | `Autonomous build mode is off for this session.` (today) |
| A3 | `--task` file missing or empty | `Task file not found or empty: <file>` (today) |
| A4 | no roster row for `N`, or a bad row | the roster lines of `start` (today) |
| A5 | `--machine` with `--autonomous`, row has no fifth field | `Roster row for N needs the repo path as a fifth field.` (today) |
| A6 | local, not in a herdr pane | `Not inside a herdr pane. Run it from a herdr pane, or name a --machine.` (today) |
| A7 | local, `--pane` is `HERDR_PANE_ID` | `Pane <pane id> is this session's own pane. Adopt refused.` |
| A8 | `--autonomous`, bad `Owns:` line | the `chkowns` lines (today) |
| A9 | no `agent list` entry with this `pane_id` and `agent` `claude` | `Pane <pane id> has no Claude agent. Adopt refused.` |
| A10 | the agent's name, or its tab's label, is a `worker-` name other than `N` | `Pane <pane id> belongs to <that name>. Adopt refused.` |
| A11 | another agent has name `N`, or another tab has label `N` | `Another agent or tab is named N. Adopt refused.` |
| A12 | the pane is not the first pane of its tab | `Pane <pane id> is not the first pane of its tab. Adopt refused.` |
| A13 | the pane's folder is not the root of a linked worktree on the row branch (main checkout, other branch, subfolder) | `Pane <pane id> is not at the root of a linked worktree on branch <row branch>. Adopt refused.` |
| A14 | a symlink at `.stratum`, `.stratum/worker`, `.stratum/git-guard.json`, `.stratum/approve`, `.stratum/approve/owns` or `.stratum/approve/session` | `<that path> is a symlink. Adopt refused.` |
| A15 | `.stratum/worker` holds another id | `<worktree> belongs to worker-<that id>. Adopt refused.` |
| A16 | `.stratum/git-guard.json` has another `branch` | `<worktree>/.stratum/git-guard.json is for branch <that branch>. Adopt refused.` |
| A17 | the main checkout's `.stratum/git-guard.json` is not valid JSON (`guardjson`, C4) | `stopped: cannot read <main checkout>/.stratum/git-guard.json` on stdout, exit 1, as `start` does today |
| A18 | local, another pane of the adopted pane's tab (from `pane list`) is `HERDR_PANE_ID` (D198) | `Pane <pane id> is in the tab of this session's own pane. Adopt refused.` |
| A19 | local, the pane's folder is `git rev-parse --show-toplevel` of the run (D198) | `Pane <pane id> is in this session's own folder. Adopt refused.` |
| A20 | the row branch is `main`, `master`, or the branch of the first entry with `is_linked_worktree == false` in the `worktree list` of A13 (D199) | `Branch <row branch> is a default branch. Adopt refused.` |
| A21 | local: the path of the first entry with `is_linked_worktree == false` in that `worktree list` is not `MAIN` (the parent of this run's git common dir, :91). Saved machine with `--autonomous`: it is not the row's repo path (fifth field), made absolute on the machine with `cd <path> && pwd -P`. A list with no such entry counts as a mismatch. Saved machine without `--autonomous`: the same check when the row gives a fifth field, no check when it gives none (D200, D221). | `<worktree> is not a worktree of <main checkout or row repo path>. Adopt refused.` |
| A22 | another agent is in the pane's tab (`agent list`), so a later `close` would close it too (D209) | `Pane <pane id> shares its tab with another agent. Adopt refused.` |
| A23 | local, `HERDR_PANE_ID` is empty, so this session's own pane is not known (D209) | `HERDR_PANE_ID is empty, so this session's own pane is not known. Adopt refused.` |
| A24 | local, the pane's folder is a parent of this session's git toplevel or of `CLAUDE_PROJECT_DIR` (D209) | `Pane <pane id> holds this session's folder. Adopt refused.` |
| A25 | `adopt` only: the machine field of the roster row is not the `--machine` value, `local` when no `--machine` is given (D209). Checked when the roster is read, before any herdr call. | `Roster row for N names machine <row machine>.` |
| A26 | not run inside a git repo (`git rev-parse --show-toplevel` fails), checked after A7 and A23 and before A8 | `Run adopt inside a git repo.` |
| A27 | `.stratum/approve/` of the worktree holds a `*.req` file (D215) | `<worktree> has approve requests that wait for an answer. Adopt refused.` |
| A28 | `.stratum/approve/session` names a session other than this one (`[A-Za-z0-9-]+`) whose entry is still in the main checkout's `.stratum/autonomous/`, read on the worker's machine; on a saved machine with no main checkout path the check fails closed (D215) | `<worktree> is in the autonomous run of session <id>, which is still on. Adopt refused.` |
| A29 | `.stratum/approve/` is there but cannot be listed; it is listed with `ls -1`, not a shell glob, so a zsh login shell on a saved machine works (D224) | `<worktree>/.stratum/approve cannot be read. Adopt refused.` |
| A30 | `.stratum/worker` or `.stratum/git-guard.json` is there but cannot be read (D225) | `<worktree>/.stratum/worker cannot be read. Adopt refused.` or `<worktree>/.stratum/git-guard.json cannot be read. Adopt refused.` |
| A31 | `.stratum/git-guard.json` is not a JSON object (D225) | `<worktree>/.stratum/git-guard.json is not a JSON object. Adopt refused.` |
| A32 | `.stratum/worker` holds text that is no `worker-<id>` of a roster row; a roster id keeps the A15 line (D226) | `<worktree>/.stratum/worker names no worker of the roster. Adopt refused.` |
| A33 | the worktree holds a `result.md` of any kind (file, symlink, FIFO), on this machine and on a saved machine (D227) | `<worktree> holds a result.md. Move it out of the worktree, then run adopt again. Adopt refused.` |

The files of a dead worker (no `*.req` file, and a session with no live entry) can still be adopted (D182, D184).

A herdr read error before the writes prints `stopped: <error line>` and exits 1, as `h` does today.

An agent name that is set but does not start with `worker-` (a hand-started session) is replaced.

### 1.3 Writes, renames and the check

In this order:

1. With `--machine --autonomous`: this session's entry in that machine's main checkout, with the same ssh string as `start` (moved into one helper both call). Failure: `cannot write .stratum/autonomous on <m>: <reason>` (today).
2. Files in the worktree, through `rx`:
   - `.stratum/git-guard.json`: one JSON line, `G` from `guardjson <row branch>` (section 4): the main checkout's file, or `{}` when it is missing or empty, with `commit` `auto`, `branch` the row branch, and no `push`, `pane` or `url` key.
   - `.stratum/worker`: `<id in lower case>` and a newline.
   - `.stratum/approve/` is removed. With `--autonomous` it is made again with `owns` (the task's `Owns:` paths, one per line) and `session` (this session id and a newline).
   - The guard file and `.stratum/worker` are removed (`rm -f`) before they are written, so a hard link to a file outside the worktree is not changed (D217).
   - The write starts with the symlink check of A14 again. A link made after the first A14 check and before the write gives the A14 line, exit 1, and no undo: the write has made no file in the worktree yet.
3. `herdr agent rename <pane id> N`, only when the name is not `N`. `herdr tab rename <tab id> N`, only when the label is not `N`.
4. The check: `look` and `find_worker`, in a subshell. They must give this pane id, the folder of A13 and the row branch.

Any failure in 2 to 4 (not the A14 check of step 2, see above): undo, then `Adopt undone: <reason>.` on stderr, exit 1. When a guard file, a `.stratum/worker` or a `.stratum/approve/` was in the worktree before the adopt, the line is `Adopt undone: <reason>. The worker files that were in <worktree> before the adopt were removed too.` (D218). `<reason>` is the first error line, or for step 4 `the lookups did not find pane <pane id> in <worktree>`. If the undo fails too, the stderr line is `Adopt not undone: <reason>. Left: <list>. Run adopt again or remove them.`, exit 1, where `<list>` names each item still there, joined by `, `: `the agent name N`, `the tab label N` or `the worker files in <worktree>`. Undo: rename the agent back to its old name (`herdr agent rename <pane id> --clear` when it had none) and the tab back to its old label, each only when step 3 renamed it; remove `.stratum/worker`, `.stratum/git-guard.json` and `.stratum/approve/`, as `close` does. The entry of step 1 stays; `autonomous-off` removes it.

### 1.4 Success

stdout, exit 0:

```text
worker<TAB>N<TAB><machine or local><TAB><tab id><TAB><pane id><TAB><row branch><TAB><worktree>
```

### 1.5 What `adopt` never does

No `agent start`, `agent prompt`, `agent send-keys`, `pane send-keys`, `pane send-text`, `pane split`, `pane run`, `workspace create`, `tab create`, `tab close` or `workspace close` call. No `brief.md` or `result.md`. No `push`, `pane` or `url` key.

### 1.6 `wait`, `result` and `followup` (D216, D220)

For every worker, local and on a saved machine: `wait` and `watch` take only a `result.md` that is a regular file and no symlink, before they open it (D228). `result` refuses a symlink with `result.md in <worktree> is a symlink. Result refused.`, and on a saved machine any other kind that is not a regular file with `result.md in <worktree> is not a regular file. Result refused.`, exit 1. `followup` refuses before it moves anything when the worktree has no `brief.md`: `Worker <N> has no brief.md, so it cannot take a follow-up round. Followup refused.`

## 2. Git guard (`hooks/st-git-guard.py`)

### 2.1 Own-branch push

A `git push` segment gets no decision only when all hold. Else the push keeps the rule of today: `ask` with `git push sends commits to the remote.`, or the delete deny, or the force `DESTRUCTIVE` ask, which are checked first.

0. Whole command (D197): for each text the guard checks (the command and its line-break join, `dict.fromkeys((command, joined))`), `segments(text)` gives exactly one segment, this one, and that segment is equal to `shlex.split(text)`, so a trailing `&` or `;` or a `( )` around the push also asks (D219). Nothing comes before or after the push: no `;`, `&&`, `||`, `|`, line break or function definition. The `ValueError` fallback path never frees a push. `segments()` raises `ValueError`, so the text goes to the per-line reader, when shlex could read a quote out of step with bash: a multi-line text with a word that starts with an unquoted `#` or holds `` `# ``, a text with `$'` and `\'`, or a double-quoted substitution (`$(`, `${` or a backtick) with a quote inside it (D222).
1. Bare: no prefix, assignment, wrapper or `LEAD` word before it (`i == 0` in `check()`), the first word is exactly `git`, and the next word is `push` (no global git option).
2. Not elsewhere: the `elsewhere` argument of `judge()` is false. That argument is also true when the folder's HEAD is not the guard file's `branch` (`off_branch`), so the folder's HEAD check is this item.
3. The arguments are exactly `origin <B>` or `-u origin <B>`.
4. The guard file that the hook loads from its cwd (`stratum_dir(cwd)/git-guard.json`, read by `GUARD.update(guard_file(stratum_dir(cwd)))` in `main()`) has `"push": "auto"`. The plugin option `CLAUDE_PLUGIN_OPTION_PUSH` is never read.
5. `<B>` is the string `branch` of the guard file, and the guard file's `pane` is a non-empty string equal to `HERDR_PANE_ID` in the hook's environment. No key or no variable means ask, so another session in the worker's worktree asks (D213).
6. The git toplevel of the folder is the real path of `CLAUDE_PROJECT_DIR`. Unset means ask. The `.stratum` folder of `stratum_dir(folder)` is `<toplevel>/.stratum`, so the guard file of item 4 is in the toplevel (D204).
7. The worktree's git dir (`--absolute-git-dir`) is not inside the toplevel (D210).
8. One `git config -z --list` in the folder has no `remote.origin.push`, has `branch.<B>.merge` unset or `refs/heads/<B>`, has `push.followTags` unset or false (`false`, `no`, `off`, `0` or empty), has `push.recurseSubmodules` and `submodule.recurse` unset, false or `check` (D212), and has no `remote.origin.receivepack` and no `core.sshcommand` (D223). A key with no value counts as set (D203, D205).
8a. The push destination is the one `start` saved (D223): `git remote get-url --push --all origin` in the folder exits 0, and the lowercase hex SHA-256 of its exact stdout bytes equals the guard file's `url`. No `url` key, a value that is not a non-empty string, a failed lookup or another digest: ask. This covers a changed origin URL, a pushurl, a pushInsteadOf, an insteadOf and a second url.
9. The main checkout is the parent folder of `git rev-parse --path-format=absolute --git-common-dir`. Its `git symbolic-ref --short HEAD` is not empty, and `<B>` is not `main`, `master` or that branch.
10. `hooks/st-approve.py` loaded, and `autonomous_live(<toplevel>)` is true.

Items 6, 7 and 9 read `git rev-parse --path-format=absolute --git-common-dir --show-toplevel --absolute-git-dir` in the folder once. It must print three non-empty lines.

An empty answer from any git read counts as a failure: the push asks.

### 2.2 `git remote` in a worker session or while the push mode is set

When `worker_session(gitdir)` of `hooks/st-approve.py` is true, or `worker_session` of the hook's working folder is true (so `git -C <main checkout>` or `cd <main checkout> &&` from a worker still asks), or the guard file (or the `CLAUDE_PROJECT_DIR` guard file) has `push: auto` (D233): drop the leading `-v` and `--verbose` words of the `git remote` arguments. If words are left and the first is not `show` or `get-url`, the decision is `ask` with:

```text
A git remote change asks in a worker session.
```

`worker_session` looks for an approve folder, a `.stratum/worker` marker or a `worker-` branch, in the folders above the git folder and above `CLAUDE_PROJECT_DIR`. The `CLAUDE_PROJECT_DIR` guard file is read by the path `<CLAUDE_PROJECT_DIR>/.stratum/git-guard.json`, not by the `.stratum` walk, so a subfolder with its own `.stratum` or `.git` does not hide the mode (D211). The rule does not read the guard file's `commit` or `branch`. A load error of `hooks/st-approve.py` sets `worker_session` to `None`. The `git remote` rule then treats the session as a worker session and does not call it, so the hook does not crash: every git command asks, and a deny from another segment (for example a remote branch delete) stays a deny.

Outside a worker session and with no `push` key, `git remote` keeps the rule of today (no decision).

### 2.3 `autonomous_live(root)` (`hooks/st-approve.py`)

Returns true only when: `<root>/.stratum/approve` is a folder and not a symlink; `git rev-parse --path-format=absolute --git-common-dir` in `root` answers; the first line of `<root>/.stratum/approve/session` matches `[A-Za-z0-9-]+`; `<parent of the common dir>/.stratum/autonomous` is a folder and not a symlink; the entry named with that id in it is a file and not a symlink. `request()` calls it in place of its own lines.

## 3. Approve hook lock of the guard file (`hooks/st-approve.py`)

New reason (replaces `REASON`):

```text
.stratum/approve/, .stratum/autonomous, .stratum/worker and .stratum/git-guard.json are written only by the orchestrator.
```

In a worker session (`worker_session(cwd)`), lock 2 also denies:

1. Edit, Write, MultiEdit and NotebookEdit on a path whose `os.path.normpath` or `os.path.realpath` (joined to `cwd`), in lower case, ends with `/.stratum/git-guard.json` (D201). This check is apart from `locked_path`, so Read, Grep and Glob stay free.
2. A Bash command in which one of lock 2's normalized words, in lower case, holds `git-guard.json` (D201), unless the command is a read. A read:
   - `unjudgeable(command)` is false (no `$(`, backtick, `${`, process substitution, heredoc or backslash line break);
   - it holds no shell comment word (a lex with `commenters="#"` gives the same tokens as one without) and no ANSI-C quote `$'`, because both make `shlex` read a later quote out of step with bash and hide the commands after it (D222);
   - it splits with `shlex` (`punctuation_chars=True`, after the line-break join and `\n` to ` ; `, as `split_commands` does); a `ValueError` is not a read;
   - each operator token that holds `<` or `>` is exactly `>`, `>>`, `&>` or `&>>` (D206), and the next token is exactly `/dev/null`;
   - the first word of each command (after `;`, `&`, `|`, `(`, `)` tokens) is exactly one of `cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat`, `diff`. A path form such as `./cat` or `/bin/cat` is not a read (D214). An assignment such as `X=1` is not one of them.

## 4. Worker guard JSON: `guardjson` in `scripts/st-worker.sh`

One shell function builds the worker guard JSON for `start` and `adopt`. It sets `G`.

```text
guardjson <branch> [<auto>]
```

1. Read `<git rev-parse --show-toplevel>/.stratum/git-guard.json` of the orchestrator's folder, as `start` reads it today. A missing or empty file counts as `{}`.
2. Apply `.commit="auto" | .branch=$b | del(.push, .pane, .url)`.
3. Only when `<auto>` is not empty (US3), also set `.push="auto"`. `start --autonomous --push` then sets `.pane` to the root pane id of the workspace it made (D213), and `.url` to the lowercase hex SHA-256 of the exact stdout of `git remote get-url --push --all origin` in the worktree, run on the worker's machine (over ssh for a saved machine) and hashed with `sha256sum` here, before it writes the file. A failed lookup writes no `url` (D223).
4. Bad JSON in the file: `stop "cannot read <file>"`, the message of `start` today. The function sets `G` in the main shell, never inside `$(...)`, so `stop` ends the run.

`start` passes `$apush` as `<auto>`. `adopt` passes no `<auto>`, and calls the function after its checks and before its first write (A17).

| Run | Worker `.stratum/git-guard.json` |
|-----|----------------------------------|
| `start --autonomous --push` | main file + `commit: auto` + `branch: <B>` + `push: auto` + `pane: <root pane id>` + `url: <digest>` |
| `start --autonomous` | main file + `commit: auto` + `branch: <B>`, a copied `push`, `pane` or `url` key removed |
| `start` | main file + `commit: auto` + `branch: <B>`, a copied `push`, `pane` or `url` key removed |
| `adopt`, `adopt --autonomous` | main file + `commit: auto` + `branch: <row branch>`, no `push`, `pane` or `url` key |

`start` refusals: `--push` without `--autonomous` prints `--push needs --autonomous.`, exit 1, before anything is made: no hook call, no roster read, no herdr call, no ssh (D233). `adopt --push` is a usage error, exit 2.

On a saved machine the same JSON goes into the ssh write string of today.

## 5. Doc text

### 5.1 `skills/st-worker/SKILL.md`

Line 45, the end of the never list becomes: `` `resend`, `followup`, `watch` or `adopt`. ``

New step after step 12 (one line):

```text
13. A Claude session that the user started or resumed by hand in a herdr pane has no worker checks: never answer it with a raw herdr call, put it on the roster. It must be the first pane of its tab, in the root of a linked worktree on the branch of its roster row. Get its pane id from the user (they run `! echo $HERDR_PANE_ID` in that pane), add its row to the roster file, and run `bash <plugin root>/scripts/st-worker.sh adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file>]`. Pass `--autonomous --task <file>` only while autonomous build mode is on, with the task's `Owns:` line in that file; on a saved machine its roster row then needs the repo path as a fifth field. `adopt` names the agent and the tab `worker-<id>` and writes the worker files; it starts no agent and sends no prompt or key. Show the `worker` line, then go on from step 6 with its monitor; give the monitor the task text, test command and lane of its roster task. `close` closes the whole tab of an adopted session. A follow-up round does not work for an adopted session: it has no brief.md. A push in an adopted session still asks.
```

Step 6 of the same file says that the monitor's autonomous flag is on only when its `start` or `adopt` had `--autonomous` (D209).

### 5.2 `skills/st-autonomous/SKILL.md` step 2

Old text in the line:

```text
On exit 0, say `Autonomous build mode: on for this run`.
```

New text:

```text
On exit 0, say `Autonomous build mode: on for this run. It covers only the roster workers of this session, and it does not change the Claude Code classifier.`
```

The line keeps all its other text, so AU1 to AU10 still pass.

### 5.3 `README.md`

1. Line 120 ends with one more sentence, after a space:

```text
It covers only the roster workers of this session, and it does not change the Claude Code classifier.
```

2. Line 288. Old text in the line:

```text
Push, `rebase`, and `commit --amend` always ask.
```

New text (the rest of the line stays):

```text
`rebase` and `commit --amend` always ask. A push asks, except the own-branch push of a worker started with `--autonomous --push` (see **Worker guard**).
```

3. After line 303 (`out. `st-worker.sh close` deletes the file, ...`), one new line:

```text
  `start --autonomous --push` also writes `push: auto`. With no `--push`, a worker's own-branch push asks, but a force push keeps its own `force_push` rule. `--push` without `--autonomous` is refused. Then the git guard asks no question for `git push origin <branch>` or `git push -u origin <branch>` of the worker's own branch, or for `git push origin <commit>:refs/heads/<branch>` with the full hash of a commit in it, but only while autonomous build mode is on for the orchestrator's session, the branch is the guard file's branch and the checked-out branch, and it is not `main`, `master` or the main checkout's branch. The push must also come from the worker's own pane: `start --autonomous --push` writes its pane id as `pane` in the guard file, and the guard asks when `HERDR_PANE_ID` is not that id. It also saves a digest of the push URLs of `origin` as `url`, and the guard asks when the push would go anywhere else. The push must be the whole command, and every other push asks or is blocked as before. Claude Code's own permission check still judges the push. In a worker session, a `git remote` change asks. `st-worker.sh adopt` writes no push mode, so a push in an adopted session asks. A worker started before `--push` existed keeps its push keys. `st-worker.sh autonomous-off` for its session (with `--roster <file>` for saved machines) stops its no-key push until autonomous build mode is on again for that session, and also stops the mode for the other workers of that session. `close` of that worker ends it.
```

4. Line 311, US1 version. Old text in the line, then new text:

```text
`resend`, `followup` or `watch`.
`resend`, `followup`, `watch` or `adopt`.
```

5. Line 311, US3 version: after the sentence of item 4, add a space and:

```text
It also blocks an Edit, Write, MultiEdit or NotebookEdit of `.stratum/git-guard.json`, and a Bash command that names that file unless each of its commands is a read (`cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat` or `diff`) with no redirect other than to `/dev/null`.
```

### 5.4 Harness model

- `docs/harness/model/skills-tools.c4:160` label: `'start, adopt, watch, wait, answer, approve, pass, result, followup, close or headless with worker id'`
- `docs/harness/model/hooks.c4:52` summary: `'Reads each Bash command for git words and asks or denies commits, pushes and destructive git commands by the git guard modes. It asks no question for the own-branch push of a --push worker.'` (189 characters inside the quotes, 2 sentences: inside the 200-character and 2-sentence limits of `tests/test_harness_model.sh`.)
- `docs/harness/README.md`: made again with `npx -y likec4@1.60.0 export markdown docs/harness`.

### 5.5 Worker brief rule 4 (`scripts/st-worker.sh:399`, D202)

Rule 4 ends with one more sentence, after a space, inside the same double-quoted string:

```text
Run that push as a Bash command of its own, with nothing before or after it.
```

The pin of rule 4 at `tests/test_st_worker.sh:271` (the `$rules` file) gets the same sentence at its end, inside its single-quoted string. Rows `S1 brief has the five team rules` (:347) and `R1 brief on ssh stdin: roster rows and the five rules` (:1064) read that file, so they fail until the script has the sentence. No other test pins rule 4: `grep -rn "the only push allowed"` finds only `scripts/st-worker.sh`, `tests/test_st_worker.sh`, the worker's `brief.md` and `specs/030-three-issue-run/research/worker-run-facts.md`.

## 6. Test pins (`tests/test_worker_rules.sh`, `tests/test_on_demand.sh`)

Rows as they go into the tables, in the `id|file|phrase` form of `tests/test_worker_rules.sh` (first table, except PUG in the "gone" table at :342) and the TAB form of `tests/test_on_demand.sh`.

W5 (items table at :269): add the item `` `adopt` `` at the end of the W5 row.

W15: the phrase becomes the whole line 311 text after `- **Autonomous build mode.** `. T003 sets the US1 version (5.3 item 4). T016 sets the US3 version (5.3 items 4 and 5).

New rows of the first table:

```text
AD1|skills/st-worker/SKILL.md|an adopted session still asks
AD2|skills/st-worker/SKILL.md|round does not work for
C4A|docs/harness/model/skills-tools.c4|'start, adopt, watch, wait, answer, approve, pass, result, followup, close or headless with worker id'
AU12|skills/st-autonomous/SKILL.md|covers only the roster workers
AU12a|skills/st-autonomous/SKILL.md|change the Claude Code classifier
AU13|README.md|The statusline shows `autonomous` while it is on. It covers only the roster workers of this session, and it does not change the Claude Code classifier.
PU1|README.md|A push asks, except the own-branch push of a worker started with `--autonomous --push` (see **Worker guard**).
PU2|README.md|`start --autonomous --push` also writes `push: auto`.
PU3|README.md|In a worker session, a `git remote` change asks.
PU4|README.md|Then the git guard asks no question for `git push origin <branch>` or `git push -u origin <branch>` of the worker's own branch, or for `git push origin <commit>:refs/heads/<branch>` with the full hash of a commit in it
PU5|README.md|The push must be the whole command, and every other push asks or is blocked as before. Claude Code's own permission check still judges the push.
PU6|README.md|The push must also come from the worker's own pane: `start --autonomous --push` writes its pane id as `pane` in the guard file, and the guard asks when `HERDR_PANE_ID` is not that id.
PU7|README.md|It also saves a digest of the push URLs of `origin` as `url`, and the guard asks when the push would go anywhere else.
PU9|README.md|With no `--push`, a worker's own-branch push asks
PU10|README.md|A worker started before `--push` existed keeps its push keys.
C4B|docs/harness/model/hooks.c4|It asks no question for the own-branch push of a --push worker.
```

New row of the items table, next to AU11 (D233). The lead has 4 words, each item has 4 words or fewer, and the lead is on exactly one line of the skill:

```text
PU8|skills/st-worker/SKILL.md|Pass `--push` with `--autonomous`|the user asks for|for this run
```

`tests/test_pin_unique.sh` fails a prose pin of more than 5 words on a file under `skills/`, `agents/`, `procedures/` or `templates/`. AD1, AU12 and AU12a have 5 words. Every other new row is under `README.md` or `docs/`, or is a one-span item (W5) or a command token (`#153 adopt`).

New row of the "gone" table:

```text
PUG|README.md|Push, `rebase`, and `commit --amend` always ask.
```

New row of `tests/test_on_demand.sh` (the `#17` phrases block, fields split by TAB):

```text
#153 adopt	skills/st-worker/SKILL.md	bash <plugin root>/scripts/st-worker.sh adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file>]
```

## 7. Adopt test cases (`tests/test_st_worker.sh`, task T001)

Put the block before `exit $fail` at the end of the file, so `sid`, `lw`, `rid`, `rec`, `apv`, `autoset`, `rfresh`, `xsetup`, `mach` and the folders `$tmp/repo-m9` and `$tmp/repo-w9` (:1512-1514) exist.

1. Fake herdr (:14-130): add a case `"agent rename"`. In `agents.json`, for each entry whose `pane_id` or `name` is `$3`, set `.name` to `null` when `$4` is `--clear`, else to `$4`. Print `{"result":{}}`. `STUB_FAIL="agent rename"` and `STUB_FAIL="tab rename"` already work through the general `STUB_FAIL` line.
2. Helper `adoptset`: run `fresh`, make `$tmp/repo-t004/.stratum`, and add to the fake data: workspace `wA` (label `hand`); tab `wA:t1` (label `1`); pane `wA:p1` in tab `wA:t1` with cwd `$tmp/repo-t004`; agent `{agent:"claude",name:null,pane_id:"wA:p1",tab_id:"wA:t1",workspace_id:"wA",agent_status:"idle"}`; worktree `{path:"$tmp/repo-t004",branch:"repo-t004",is_linked_worktree:true}`; `tc.json` with `workspace.workspace_id` `wA`, `tab.tab_id` `wA:t1` and `root_pane` `{pane_id:"wA:p1",cwd:"$tmp/repo-t004"}` (the fake `agent get` takes its pane from `tc.json`). In `wt.json`, the entry with `is_linked_worktree:false` gets the path `$repo` (this run's main checkout), so A21 passes; its branch stays `main`.
3. Helper `arun() { run bash "$script" adopt T004 --pane wA:p1 --roster "$roster" "$@"; }`. Helper `adoptrej <name> <exit> <line>` checks a refusal with no herdr call and no worker file. Helper `adoptfail <name> <exit> <line>` checks a refusal after herdr reads, with no rename and no worker file.
4. Rows `ADP1`, `ADP2`, ... one or more per case:
   - Success: exit 0. The output is exactly `worker\tworker-t004\tlocal\twA:t1\twA:p1\trepo-t004\t$tmp/repo-t004`. `agents.json` gives `wA:p1` the name `worker-t004` and `tabs.json` gives `wA:t1` the label `worker-t004` (this keeps the later lookups from passing for any code). `.stratum/worker` is `t004`. The guard file is exactly `{commit:"auto",branch:"repo-t004"}` (`jq -S -c`). No `.stratum/approve` and no `brief.md`. No call of 1.5 in `calls`. `never 0 0` holds.
   - No push key: a main checkout file `{"push":"auto","force_push":"deny"}` gives `{force_push:"deny",commit:"auto",branch:"repo-t004"}`. An old worktree file `{"commit":"auto","branch":"repo-t004","push":"auto"}` is replaced with no `push` key.
   - Follow-on (SC-001): after a success, `wait T004` with `states idle` and a `result.md` in the worktree prints `state\tfinished\tworker-t004\twA:p1`; `result T004` prints that `result.md`; `close T004` exits 0 with `closed\tworker-t004` and removes the three worker files.
   - Answer (SC-001): after a success, `states done working; dialogpane > "$tmp/pane.txt"`, then `answer T004 --keys 2`: exit 0 and `hascall "agent\tsend-keys\tworker-t004\t2"`, as row AQ2 (:921) does.
   - Quoting: a worktree folder `$tmp/sp t004 $(touch pwned)` (pane cwd, `tc.json` root pane cwd and the linked `wt.json` entry all set to it): exit 0, the worker files are in that folder, and no `pwned` file is in `$repo`, in that folder or in `$tmp`, as row AP1 (:1677) checks. Remove the folder after the row.
   - `--autonomous`: `autoset "$sid"`, then `CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task"`: exit 0, `approve/owns` is `src/a.py`, `approve/session` is `$sid`, no `push` key. Then a `.req` in `$lw/.stratum/approve/` and `apv` (`lw` is `$tmp/repo-t004`) give `approved\tworker-t004\t$rid` and the `.ok` file.
   - Mode off: `autoclr`, then `--autonomous --task "$task"`: exit 1, the A2 line, no herdr call, no worker file.
   - No `--autonomous` with an old `.stratum/approve/` that holds `session` and `owns`: exit 0, and the folder is gone.
   - Hand-started name: agent name `my-session` becomes `worker-t004`, exit 0.
   - Refusals A1, A3, A4, A6 to A16 and A18 to A26 of 1.2, one row each: exit 1, the exact line, no new or changed worker file, no `agent\trename` and no `tab\trename` call. A1 to A8, A23, A25 and A26 make no herdr call at all. A3 and A8 need `--autonomous` (`--task` is a usage error without it), so both run after `autoset "$sid"` with `CLAUDE_CODE_SESSION_ID="$sid"`, as the `--autonomous` row does; else the A2 check of the worker block (:88-95) stops them first. A3: `--autonomous --task "$tmp/none.md"` and, in a second row, an empty task file. A4: a roster with no `worker-t004` row. A8: `--autonomous` with a task file whose `Owns:` line names `../x` (a `chkowns` refusal of today). A18: a second pane `w1P:p1` in tab `wA:t1` of workspace `wA`, after `wA:p1`. A19: pane cwd, `tc.json` root pane cwd and the linked `wt.json` entry set to `$repo`. A20: the roster row branch `master`, and in a second row the branch of the first `wt.json` entry with `is_linked_worktree:false` set to `repo-t004`. A21 local: the path of that first entry set to `$tmp/other`. A21 saved machine: the saved-machine `--autonomous` setup below with the path of that first entry set to `$tmp/other`: the A21 line, no worker file in `$tmp/repo-t004`, and no `$rrepo/.stratum/autonomous/$sid` (the refusal comes before the first write). A1 runs from `$tmp/repo-m9` and from `$tmp/repo-w9`. A7 uses `--pane w1P:p1`. Other cases: no agent on the pane; agent kind `codex`; agent name `worker-t005`; tab label `worker-t005`; another agent `wB:p1` named `worker-t004`; another tab `wB:t1` labelled `worker-t004`; a pane `wA:p0` that comes first in tab `wA:t1`; worktree entry `is_linked_worktree:false`; worktree branch `repo-other`; a symlink at `.stratum`, `.stratum/worker` and `.stratum/git-guard.json`, and with `--autonomous` at `.stratum/approve` (each symlink target stays unchanged); `.stratum/worker` holds `t005`; the guard file has branch `other`.
   - Usage, exit 2, no herdr call: `--pane -x`; no `--pane`; `--autonomous` with no `--task`; `--task` with no `--autonomous`; `--lane x`.
   - D185: `tc.json` root pane `wA:p9`: exit 1, the line `Adopt undone: the lookups did not find pane wA:p1 in $tmp/repo-t004.`, the worker files are gone, `calls` has `agent\trename\twA:p1\tworker-t004` and later `agent\trename\twA:p1\t--clear`, and `tab\trename\twA:t1\tworker-t004` and later `tab\trename\twA:t1\t1`. `agents.json` name is `null` and `tabs.json` label is `1` again.
   - Rename failure: `STUB_FAIL="tab rename"`: exit 1, a line that starts with `Adopt undone: `, the worker files are gone, the agent name is `null` again.
   - Bad main file (A17): the main checkout's `.stratum/git-guard.json` holds `{`: exit 1, the A17 line, no worker file, no `agent\trename` and no `tab\trename` call. Remove the main file after the row.
   - Saved machine: roster row `worker-t004\tlaptop\trepo-t004\tT004`, and for `--autonomous` the fifth field `$rrepo`. Use `rfresh`, `xsetup`, `autoset "$sid"`, `STUB_SSH_EXEC=1`, `HENV=0` and `--machine laptop`: exit 0; every herdr call has `--machine laptop` (`mach`); the worker files are in `$tmp/repo-t004`; with `--autonomous` the entry `$rrepo/.stratum/autonomous/$sid` exists. The non-linked `wt.json` entry has the path `$rrepo` for the `--autonomous` row (A21), and stays `~/proj` for the row without it (no A21 check). With `--autonomous` and a four-field row: the A5 line and no herdr call.

5. Row `GJ1`, after row B8 (:1505), for the shared `guardjson` (C4): with the main file `{"push":"auto","force_push":"deny"}`, `start "${sargs[@]}"` gives a worker guard file of exactly `{force_push:"deny",commit:"auto",branch:"repo-t004"}` (`jq -S -c`). Remove the main file after the row. It fails today: `start` copies the `push` key.

6. Rows `ADP70` to `ADP76`, for the refusals and undo cases added in review (D209), each with the exact line and no worker file:
   - `ADP70` A22: another agent in the pane's tab; no rename.
   - `ADP71` A23: `HERDR_PANE_ID` empty, local; no herdr call.
   - `ADP72` A24: the pane folder holds this session's project folder; no rename.
   - `ADP73` A25: the row names machine `laptop` and adopt runs here; no herdr call.
   - `ADP74`: a link at `.stratum/worker` appears after the first check: the A14 line, the link target unchanged, no guard file, no `.stratum/approve`, no rename.
   - `ADP75`: the undo cannot remove the worker files: `Adopt not undone: tab rename failed. Left: the worker files in <worktree>. Run adopt again or remove them.`, and the agent name is back to `null`.
   - `ADP76` A26: run from a folder outside any git repo (`GIT_CEILING_DIRECTORIES` set to the test folder); no herdr call.
7. Rows `PK1` to `PK4`, the `start --autonomous --push` push key (§4, D233): the worker guard file is exactly `commit` `auto`, the branch and `push` `auto` with no main file (`PK1`), with a main file that holds `force_push` `deny` (`PK2`, which keeps `force_push`), with an empty main file (`PK3`), and on a saved machine (`PK4`); each file also holds `pane`, the root pane id of the made workspace (D213).
8. Round 2 rows (D213, D215 to D218, D220, D221):
   - `PN1` to `PN4`: `start --autonomous --push` writes `pane` as the root pane id string; `start` writes no `pane`; a `pane` key copied from the main file is dropped; `adopt` writes exactly `commit` and `branch`.
   - `ADP77` to `ADP82`: A27 and A28, local and on a saved machine, A28 also with `--autonomous` (the approve folder and session file stay unchanged); `ADP80`: the files of a dead worker are still adopted.
   - `ADP83`, `ADP84`: a guard file and a marker that are hard links to outside files: the outside files are unchanged, and the worktree files are new files with the right text.
   - `ADP85`, `ADP86`: the undo line with files there before, and the plain line with none.
   - `ADP87`: saved machine, no `--autonomous`, a fifth field that is not the main checkout: the A21 line.
   - `RL1` to `RL4`: a `result.md` that is a symlink: `wait` does not say finished, local and saved machine; `result` prints `result.md in <worktree> is a symlink. Result refused.`, local and saved machine, with no fetch.
   - `FU10`: `followup` on an adopted worker with no `brief.md` prints `Worker <N> has no brief.md, so it cannot take a follow-up round. Followup refused.` and moves nothing.
9. Opt-in push rows (D233). `PK1` to `PK4`, `PU1` to `PU4` and `PN1` run `start` with `--push` (`axrun --push` on a saved machine), with the same expected files.
   - `NP1`: a main file `{"push":"auto","force_push":"deny","pane":"wX:p9","url":"<digest>"}`, `start --autonomous` with no `--push`: exit 0, the worker guard file is exactly `{force_push:"deny",commit:"auto",branch:"repo-t004"}`, and `.stratum/approve/session` holds the session id.
   - `NP2`: no main file, `start --autonomous` with no `--push`: exit 0, the worker guard file is exactly `{commit:"auto",branch:"repo-t004"}`.
   - `NP3`: a saved machine, `start --autonomous` with no `--push`: exit 0, the worker guard file on the machine is exactly `{commit:"auto",branch:"rrepo-t004"}`.
   - `PF1`: `start --push` with no `--autonomous`: exit 1, the output is exactly `--push needs --autonomous.`, no herdr call and no worktree folder.
   - `PF2`: `PF1` on a saved machine: exit 1, the same line, no herdr call, no ssh call and no worktree folder.
   - `ADP98`: `adopt --autonomous --task <file> --push`: exit 2, the usage line, no herdr call. It passes before the build and stays green after it.

## 8. Push test cases (`tests/test_git_guard.py`, task T013)

New class `WorkerPushTest(unittest.TestCase)` before `if __name__`.

Fixture helper, in a new temp folder per call, with an argument for the main branch name (default `main`):

- the main repo: `git init -q -b <main branch>`, one commit with `git -c user.name=t -c user.email=t@t commit -q --allow-empty -m i`;
- a linked worktree on branch `repo-feat` (`git -C <main> worktree add -q -b repo-feat <wt>`);
- the empty file `<main>/.stratum/autonomous/S1`;
- `<wt>/.stratum/approve/session` with `S1`;
- `<wt>/.stratum/git-guard.json` with `{"commit":"auto","branch":"repo-feat","push":"auto","pane":"wA:p1","url":"<digest>"}`, written by `set_guard()` with the digest of the fixture's origin;
- every git call of the fixture and the hook run with `GIT_CONFIG_GLOBAL` set to an empty file, `GIT_CONFIG_NOSYSTEM=1` and no inherited `GIT_CONFIG*` variable (D229).

`run_guard(command, cwd, env=None, guard=GUARD)` clears every `CLAUDE_PLUGIN_OPTION_*`, `CLAUDE_PROJECT_DIR` and `HERDR_PANE_ID`, sets `CLAUDE_PROJECT_DIR` to the worktree and `HERDR_PANE_ID` to `wA:p1`, then adds `env`. Its decision is compared with `(None, "")` or the `ASK` pair, as the rows below say.

1. Each form passes: `git push origin repo-feat`, `git push -u origin repo-feat` and `git push origin <sha>:refs/heads/repo-feat` (040, D91) give `(None, "")`.
2. One flip per subTest, each on a new fixture. First the all-hold case gives `(None, "")`, then after the flip the push gives `("ask", "git push sends commits to the remote.")`:
   - the entry `S1` removed (autonomous off);
   - the session file holds `S2`;
   - no `<wt>/.stratum/approve` (not such a worker);
   - the entry is a symlink to a file;
   - the guard `branch` is `other`;
   - HEAD on another branch: `git -C <wt> checkout -q -b side`, push `repo-feat`;
   - default names: a fixture with the main repo on `trunk`, then `git -C <wt> branch -m master` and guard `branch` `master`, push `master`; the same with `main`;
   - the main checkout's branch: `git -C <main> checkout -q --ignore-other-worktrees repo-feat`;
   - the main checkout's branch cannot be read: `git -C <main> checkout -q --detach`;
   - `CLAUDE_PROJECT_DIR` unset, and `CLAUDE_PROJECT_DIR` set to the main checkout (D204): each asks;
   - `remote.origin.push` set in the shared config, `git -C <main> config remote.origin.push refs/heads/repo-feat:refs/heads/main` (D203);
   - `branch.repo-feat.merge` `refs/heads/main` with `push.default` `upstream`, and with the default `push.default` (D205);
   - `push.followTags` `true` (D205);
   - `push.recurseSubmodules` and `submodule.recurse` each set to `on-demand`, to `true`, and `submodule.recurse` with no value; each key set to `check` or `false` still passes (D212);
   - no `push` key; no `push` key with `CLAUDE_PLUGIN_OPTION_PUSH=auto`; `push` is `ask`;
   - load failure: a copy of the guard in a folder with a broken `st-approve.py`, as `test_guard_fails_closed_without_the_approve_module` makes it: the decision is `ask`.
3. Kept cases, from the all-hold fixture:
   - ask with the reason of today: `git push origin other`, `git push origin repo-feat:main`, `git push origin HEAD`, `git push upstream repo-feat`, `git push --set-upstream origin repo-feat`, `git push origin repo-feat extra`, `git push`, `git push origin`, `git -C . push origin repo-feat`, `env X=1 git push origin repo-feat`, `X=1 git push origin repo-feat`, `GIT_SSH_COMMAND=x git push origin repo-feat`, `git -c x.y=z push origin repo-feat`, `command git push origin repo-feat`, `/usr/bin/git push origin repo-feat`, `cd .. && git push origin repo-feat`;
   - ask with the reason of today, because the push is not the whole command (D197, condition 0): `export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=remote.origin.url GIT_CONFIG_VALUE_0=x; git push origin repo-feat`, `git() { command git "$@"; }; git push origin repo-feat`, `true; git push origin repo-feat`, `git status && git push origin repo-feat`, `echo hi` + newline + `git push origin repo-feat`, `git push origin repo-feat; true`, and the push followed by ` &`, followed by `;`, and inside `( )` (D219). Each gives exactly `("ask", "git push sends commits to the remote.")` today (checked on `ef4583b`);
   - ask with `DESTRUCTIVE` in the reason: `git push -f origin repo-feat`, `git push --force origin repo-feat`, `git push origin +repo-feat`, `git push -u origin +repo-feat`;
   - deny: `git push -d origin repo-feat`, `git push --delete origin repo-feat`, `git push origin :repo-feat`, `git push --mirror origin`, `git push --prune origin repo-feat`.
4. Remote rule. In a worker session (`worker_session`) or with `push: auto`, ask with the 2.2 reason: `git remote set-url origin https://x`, `git remote add up https://x`, `git remote rename origin x`, `git remote remove origin`, `git remote -v set-url origin x`, `git remote set-url --push origin x`. No decision: `git remote`, `git remote -v`, `git remote --verbose`, `git remote show origin`, `git remote get-url origin`, `git remote -v show origin`. With no `push` key in the fixture worker, `git remote set-url origin https://x` also asks with the 2.2 reason (D233). `test_no_push_worker_remote_change_asks`: a second worktree `w2` on branch `repo-two` with a `.stratum/worker` marker and no approve folder, `CLAUDE_PROJECT_DIR` unset: `git remote set-url origin https://x` asks with the guard file `{"commit":"auto","branch":"repo-two"}` and with `{"commit":"ask","branch":"repo-two"}`, and `git remote -v` gives `(None, "")`. Negative controls, each `(None, "")` with `CLAUDE_PROJECT_DIR` unset: the same write from the main checkout on `main` with no marker and no approve folder, and from the main checkout with the guard file `{"commit":"auto","branch":"repo-feat"}`.

5. Review cases, each `ASK` (`test_nested_repo_push_asks`, `test_forged_git_dir_push_asks`, `test_subfolder_guard_file_push_asks`): a nested repo with its own `.stratum` and guard file inside the worktree (D204); a `.git` file that points to a git dir inside the worktree, with a `pushurl` in its `config.worktree` (D210); a guard file in a subfolder of the worktree (D204).
6. `test_push_needs_own_pane` (D213): the same pane passes; another pane, no `HERDR_PANE_ID`, an empty `HERDR_PANE_ID`, no `pane` key, an empty `pane` and a number as `pane` each ask.
7. `test_subfolder_remote_change_asks` (D211): from `sub/` with an empty `sub/.stratum`, and from `sub/` with an empty `sub/.git` folder, `git remote set-url origin <wt>/evil.git` asks with the 2.2 reason, and `git remote -v` gives no decision. The same write asks when `w`'s guard file has no `push` key, because `worker_session` finds `w`'s approve folder above `sub` and through `CLAUDE_PROJECT_DIR` (D233).
8. Round 3 (D222, D223, D229): `test_push_target_change_asks` (a changed origin URL, a pushurl, a pushInsteadOf, an insteadOf, a second url, no `url` key, a wrong `url`, a missing origin, each `ASK`), `test_receivepack_and_sshcommand_ask`, `test_developer_git_config_is_not_read`, `test_ansi_c_quote_hidden_own_push_asks`; class `CommentBorderTest`: a push, a force push of main, a `git remote set-url` and a `git config` write between `# don't forget the tests` and `# that's it`, and glued to `;`, `&`, `|` and `(`, each give the decision of the command alone; the same for `$'` with `\'` and for a quote inside a double-quoted substitution; `-m 'fix #12'` and ordinary `$(...)` commands keep today's decision.

Test 3 pins the rule of today and fails if the build lets too much through.

## 9. Guard file lock test cases (`tests/test_approve_hook.py`, task T014)

`DENY_REASON` (:18) becomes the reason of section 3. That makes every deny test red until the build.

1. `test_worker_denies_guard_file_writes`, in `self.make_worker()`:
   - Edit, Write, MultiEdit and NotebookEdit on `<wt>/.stratum/git-guard.json`, `<wt>/.stratum/./git-guard.json` and `.stratum/git-guard.json`: denied. A Write of `.stratum/Git-Guard.json`: denied (D201).
   - Bash, denied: `echo x > .stratum/git-guard.json`, `echo x > .stratum/GIT-GUARD.JSON` (D201), `printf x >> .stratum/git-guard.json`, `cp /tmp/g .stratum/git-guard.json`, `mv x .stratum/git-guard.json`, `rm .stratum/git-guard.json`, `sed -i s/a/b/ .stratum/git-guard.json`, `tee .stratum/git-guard.json < x`, `cat .stratum/git-guard.json | tee x`, `cat .stratum/git-guard.json > x`, `cat .stratum/git-guard.json 2>&1`, `jq . < .stratum/git-guard.json`, `X=1 cat .stratum/git-guard.json`, ``cat `echo .stratum/git-guard.json` ``, `cat $(echo .stratum/git-guard.json)`, `cat .stratum/git-guard.json <<EOF` + newline + `x` + newline + `EOF`, `python3 -c "open('.stratum/git-guard.json','w')"`, `git add .stratum/git-guard.json`, `cat '.stratum/git-guard.json` (no end quote), `cat .stratum/git-'guard'.json > x`, `./cat .stratum/git-guard.json`, `/bin/cat .stratum/git-guard.json`, `sub/jq . .stratum/git-guard.json` (D214).
2. `test_worker_reads_guard_file`, in `self.make_worker()`, silent: `cat .stratum/git-guard.json`, `jq -r .branch .stratum/git-guard.json`, `head -n 1 .stratum/git-guard.json 2>/dev/null`, `grep -c push .stratum/git-guard.json | wc -l`, `ls -l .stratum/git-guard.json && stat .stratum/git-guard.json`, `diff .stratum/git-guard.json .stratum/git-guard.json`, `tail -n 2 .stratum/git-guard.json >/dev/null`; a Read of `<wt>/.stratum/git-guard.json`; a Grep with path `<wt>/.stratum`; a Glob with pattern `.stratum/git-guard.json`.
3. `test_orchestrator_guard_file_write_is_silent`, in `self.make_branch_repo("demo", "010-demo")`: `echo x > .stratum/git-guard.json` and a Write of `.stratum/git-guard.json` are silent.
4. `test_push_stays_on_the_never_list` (FR-012): `self.never("git push origin repo-feat")` and `self.never("git push -u origin repo-feat")` are 0.

Test 1 checks the write lock of section 3 in each form listed, with the D206 forms `ls;>/dev/null cp sub/g .stratum/git-guard.json`, `cat .stratum/git-guard.json&&>/dev/null rm .stratum/git-guard.json` and `cat .stratum/git-guard.json|>/dev/null tee .stratum/git-guard.json`. Test 2 checks the reads that pass.
