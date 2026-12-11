# Data Model: Worker adopt, autonomous text and no-key push

All data is files and herdr names. No database.

## Worker guard file

Path: `<worktree>/.stratum/git-guard.json`. One JSON object on one line.

| Key | Values | Written by | Read by |
|-----|--------|------------|---------|
| `commit` | `"auto"` in a worker | `start`, `adopt` | git guard `mode("commit")` |
| `branch` | the worker branch | `start`, `adopt` | git guard (`off_branch`, own-branch push), `ownbr`, approve hook `commit_check` |
| `push` | `"auto"` only | `start --autonomous --push` only (D188, D233) | git guard own-branch push, read from the file only, never from a plugin option |
| `pane` | the worker's herdr pane id, such as `wA:p1` | `start --autonomous --push` only, after the pane is made (D213, D233) | git guard own-branch push: must equal `HERDR_PANE_ID` |
| `url` | lowercase hex SHA-256 of the exact stdout of `git remote get-url --push --all origin` in the worker's worktree | `start --autonomous --push` only, on the worker's machine; no key when the lookup fails (D223, D233) | git guard own-branch push: the same digest at push time |
| `force_push`, `reset_hard`, `clean`, `discard`, `branch_delete`, `worktree_remove`, `worktree_prune` | `auto`, `ask`, `deny` | copied from the main checkout's file | git guard `mode()` |

Rules:

- `start` without `--push` (with or without `--autonomous`) and `adopt` (with or without `--autonomous`) write no `push`, `pane` or `url` key, also when the main checkout's file has one (D183, D188, D213, D223, D233).
- In a worker session no Edit tool and no Bash write may change this file (D191). A read passes.
- `close` removes it. The `adopt` undo removes it.

## Worker marker

Path: `<worktree>/.stratum/worker`. One line: the task id in lower case. Written by `start` and `adopt`. `marked()`, `bymark()` and `worker_session()` read it. `close` and the `adopt` undo remove it. `adopt` refuses when it holds another id.

## Approve folder

Path: `<worktree>/.stratum/approve/`.

| File | Content | Written by |
|------|---------|------------|
| `owns` | the task's `Owns:` paths, one per line | `start --autonomous`, `adopt --autonomous`, `followup` (adds) |
| `session` | the orchestrator session id, one line | `start --autonomous`, `adopt --autonomous` |
| `<rid>.req`, `.ok`, `.user`, `dropped` | approve channel | hook and orchestrator (no change) |

`adopt` removes the folder first. With `--autonomous` it makes it again with `owns` and `session`, so the files match the mode (D182). The `adopt` undo removes the folder too (D196).

## Autonomous entry

Path: `<main checkout>/.stratum/autonomous/<session id>`, an empty file in a real folder. The main checkout is the parent folder of the git common dir. `autonomous-on` makes it; `start --autonomous --machine` and `adopt --autonomous --machine` make it on the saved machine. `autonomous_live(root)` (contracts 2.3) is the one test that the approve hook and the git guard use.

## Herdr names

| Name | Set by | Read by |
|------|--------|---------|
| agent name `worker-<id>` | `start` (`agent start -n`), `adopt` (`agent rename`) | `look` (`agent get`), `answer`, `wait`, `watch`, `close` |
| tab label `worker-<id>` | `start` and `adopt` (`tab rename`) | `find_worker`, `list`, `close` |

The `adopt` undo puts back the old agent name (or clears it) and the old tab label. If the undo fails, the `Adopt not undone` line names the agent name, the tab label or the worker files that are left (contracts 1.3).

## State of an adopted pane

```text
hand-started pane --adopt checks pass--> files written --> renamed --> lookups match --> worker (exit 0)
                                              |                |              |
                                              +---- any failure: undo -------+--> not a worker (exit 1)
```

After exit 0 the pane is a worker like one that `start` made, with one difference: it has no `brief.md`. Its guard file has no `push`, `pane` or `url` key, as a `start` worker without `--push` has none (D233).
