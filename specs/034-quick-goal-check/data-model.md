# Data model: Quick goal check

No stored data. The entities are values on a command line and lines in tool output. Exact forms are in [contracts/st-goal-check.md](contracts/st-goal-check.md).

## Run

One goal attempt, pinned by the `goal` form.

| Field | Form | Rule |
|---|---|---|
| `run` | `q-<seconds since 1970>-<4 hex>` | regex `^q-[0-9]+-[0-9a-f]{4}$` |
| `root` | absolute folder path | the caller's git top level at goal time (`realpath`); no backtick |
| `branch` | branch name | attached HEAD at goal time; valid by both `check-ref-format` forms; no backtick |
| `base` | 40 lower-case hex | HEAD at goal time |
| `path` | repo-relative path | not empty; no leading `/`, `./` or `-`; no `..` part; no trailing `/`; no empty part (`a//b`); no `.` part (`a/./b`, `a/.`); no newline; no backtick; not a symlink and not under one. May be untracked at goal time. |
| `check` | shell command | not blank; no newline; no backtick; not `true`, `:` or `exit 0` after trimming |
| `edit` | plain text | one line |

## Goal line

Goal line text of [contracts/goal-line.md](contracts/goal-line.md). It starts with `Condition, judged`, not with `/goal`. At most 4000 characters. Holds the pass command and the needs-user command with the Run's values, each argument `printf %q` quoted. No value in them holds a backtick (the plugin folder included), so no value ends the backtick span around a command.

## Receipt

`QUICK PASS <run> <sha>`: the last line of a `pass` call that exited 0. `sha` is the HEAD of `root` read in step 2, the commit that was checked in the copy. True only for that commit.

## Fail line

`QUICK FAIL <run> <step>`, exit 1. `step` is one of `root`, `branch`, `base`, `commits`, `paths`, `tree`, `copy`, `check`, `copy-head`, `copy-tree`, `copy-removed`, `after-head`, `after-branch`, `after-tree`.

## Needs-user line

`QUICK NEEDS USER <run> head <sha>: <question>`, exit 0. `sha` is HEAD of `root`, read with `git -C <root>`. `question` is one line, not blank after trimming, printed as passed.

## Ready line

`ready <stage>` (exit 0) or `not ready <stage>: <check>` (exit 1), `stage` is `edit` or `commit`, `check` is one of `root`, `branch`, `base`, `path` (edit only), `tree`.

## Copy

A temporary local clone, `mktemp -d` under `$TMPDIR`, checked out detached at `sha`. Lives only during one `pass` call. Removed before the last line, also on fail and interrupt: cleanup gives the owner `rwx` on its folders (never files), then runs `rm -rf`. If removal fails, `drop_copy` retries it once; only if the copy is still there does it print `copy left <path>` before the last line, and the run keeps its earlier failure step: a failed check still ends `QUICK FAIL <run> check` (N30). Only a failure at the removal step after the check gives `copy-removed`. It must be unchanged after the check: a status change, or an assume-unchanged or skip-worktree entry, fails `copy-tree`. The copy status of the pinned path, with untracked and ignored files, must also be empty, so a check that writes the pinned path back fails `copy-tree`; the `copy changed:` line then names the pinned path. `ready commit` allows no staged change except the pinned path. Never a registered worktree of `root`.

## Git environment of the checker

The checker unsets the names of `git rev-parse --local-env-vars` first. Every git call runs with `GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none` per call, not exported, so the check gets neither setting from the checker.

## State of a goal run

```text
goal line printed --user types `/goal ` and pastes--> ready edit --ok--> edited (st-quick agent) --> verified (st-verify.sh, st-shell-writes.sh)
  --> ready commit --ok--> committed (st-git, one user answer) --> pass --QUICK PASS--> Phase: done
any not-ready, move-up, refused edit, "no" at the commit prompt, failed commit, QUICK FAIL, question, or 20 turns
  --> needs-user line (no edit after it, no second commit, no amend, no Phase: done)
```

The goal is met by the receipt or by the needs-user line (D3). A not-ready before the edit leaves no edit. A not-ready before the commit leaves the edit in place.
