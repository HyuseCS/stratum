# Contract C2: push mode, guard file, git remote

Files: `hooks/st-git-guard.py`, `hooks/st-approve.py`, `.claude-plugin/plugin.json`. Tests: `tests/test_git_guard.py` (new class `UserPushTest`, method names `test_ng<n>_...`), `tests/test_approve_hook.py` (`test_gf<n>_...`).

## C2.1 The mode

Order: the value of `push` in the guard file of the session's folder; when that folder is a linked worktree and holds no guard file at all, the value in `<main checkout>/.stratum/git-guard.json`; then `CLAUDE_PLUGIN_OPTION_PUSH`. Only the text `auto` is auto. All else is ask.

`plugin.json` `userConfig` gets the key `push`: title `git push`, options `auto` and `ask`, default `ask`, description `Own feature branch only. auto runs with no guard question, ask asks. Each other push asks.`

## C2.2 The own-branch push of a normal session

The guard answers nothing when all of these are true. Each has a row that is the allowed push with only this one thing changed. A row must go red when only its condition is taken out of the code (rule for the review of the task: take each one out and see its row fail).

| Row | Condition | The row's change | Answer |
|-----|-----------|------------------|--------|
| NG1 | all true | none: `git push origin <b>` and `git push -u origin <b>` | nothing |
| NG2 | the push is the whole command | a command before it; one after it; a pipe; a redirect; `git -C . push`; `VAR=x` in front | ask |
| NG3 | one of the two exact forms | `git push`; `git push origin`; `git push origin HEAD`; `<b>:<b>`; two branches; `--tags`; `--set-upstream`; `-u` at the end; another remote; a URL | ask |
| NG4 | the branch is the checked-out one | another local branch; a detached HEAD | ask |
| NG5 | it is not `main` | on `main`, with `origin/HEAD` at `develop` | ask |
| NG6 | it is not `master` | on `master`, with `origin/HEAD` at `develop` | ask |
| NG7 | it is not the branch of `origin/HEAD` | on `develop`, with `origin/HEAD` at `develop` | ask |
| NG8 | `origin/HEAD` is set | the ref is deleted | ask |
| NG9 | the call is not from a subagent | `agent_id` in the hook input | ask |
| NG10a, NG10b, NG10c, NG10d, NG10e, NG10f, NG10g | each git config check of the worker rule | `remote.origin.push`; `remote.origin.receivepack`; `core.sshCommand`; `branch.<b>.merge` to another branch; `push.followTags`; `push.recurseSubmodules`; `submodule.recurse` | ask |
| NG11 | the mode is `auto` | `ask`; `deny`; `AUTO`; `true` (JSON); no key and no option | ask |
| NG12 | the push is not elsewhere | a guard file whose `branch` is another branch | ask |
| NG13 | it is not a worker session | a `.stratum/worker` file; a `.stratum/approve` folder; a `worker-t1` branch; `hooks/st-approve.py` cannot be loaded | ask |

The answer `ask` keeps its text of today, `git push sends commits to the remote.` No row ever gives `allow` (NG14, over all rows).

| Row | Where the mode comes from | Answer |
|-----|---------------------------|--------|
| NG15 | plugin option `auto`, no guard file | nothing |
| NG16 | guard file `ask`, plugin option `auto` | ask |
| NG17 | linked worktree with no guard file, main checkout `auto` | nothing |
| NG18 | linked worktree with no guard file, main checkout `ask`, plugin option `auto` | ask |
| NG19 | linked worktree with a guard file with no `push` key, main checkout `auto`, no option | ask |
| NG20 | linked worktree with no guard file, main checkout with `commit: auto`: a commit still asks | ask |

| Row | Kept rules (green before and after) | Answer |
|-----|------------------------------------|--------|
| NG21 | with push `auto`: `--force`, `-f`, `--force-with-lease`, `+<b>` | the `force_push` mode |
| NG22 | with push `auto`: `--delete`, `:<b>`, `--mirror`, `--prune` | deny |
| NG23 | each push form of `test_kept_pushes_keep_today_decision`, in a normal session with push `ask` | as today |

## C2.3 Workers do not change (FR-037)

All methods of `WorkerPushTest` stay as they are and stay green. New rows:

| Row | Case | Answer |
|-----|------|--------|
| NG24 | worker with no `push` key, main checkout's guard file `auto` | ask |
| NG25 | worker with no `push` key, plugin option `auto`, main checkout `auto`, autonomous mode on | ask |
| NG26 | worker with no guard file, main checkout `auto` | ask |

## C2.4 git remote

While the mode of C2.1 is `auto` in a normal session, `git remote add`, `set-url`, `rename`, `remove` and `set-head` ask with the text `A git remote change asks while push is auto.` `git remote`, `-v`, `show` and `get-url` ask nothing. The conditions and the text for a worker session stay.

| Row | Case | Answer |
|-----|------|--------|
| NG27 | mode `auto` from the guard file, from the main checkout, from the plugin option: one row each | ask, the new text |
| NG28 | mode `ask`: `git remote set-url` | as today |
| NG29 | mode `auto`: the four read forms | nothing |

## C2.5 A write to a guard file in a normal session (FR-036)

`hooks/st-approve.py`, PreToolUse. The two tests of `lock2()` for `git-guard.json` (the Bash words with `guard_read()`, and the edit tools with the path) become one function. `lock2()` calls it, so a worker session keeps its deny. A normal session that matches gets `permissionDecision` `ask` with the text:

`This changes the git guard settings (.stratum/git-guard.json). Only you set them: allow it only if you asked for this change.`

| Row | Case | Answer |
|-----|------|--------|
| GF1 | `Write`, `Edit`, `MultiEdit` and `NotebookEdit` on the file, by a relative path, an absolute path, a path in capitals and a symlink | ask |
| GF2 | Bash: `echo x > .stratum/git-guard.json`, `cp`, `mv`, `rm`, `sed -i`, `tee`, `jq ... > tmp && mv tmp ...`, `python3 -c` | ask |
| GF3 | Bash: `cat`, `jq . `, `ls`, `grep` of the file, `Read`, `Grep`, `Glob` | nothing |
| GF4 | `Write` to another file of `.stratum/` | nothing |
| GF5 | worker session: the write | deny, the text of today |
| GF6 | subagent of a normal session (`agent_id`) | ask |
| GF7 | the grant lock still wins: a write to `.stratum/st-grant.json` | deny |

`test_orchestrator_guard_file_write_is_silent` pins the old rule. GF1 and GF2 replace it.
