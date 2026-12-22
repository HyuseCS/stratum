# Data model: Approve-hook test allow list (038)

## E1. Stored test

- Path: `<worktree>/.stratum/approve/test`, on the worker's machine (local or `--machine`).
- Content: the exact `--test` value, then one `\n` (`printf '%s\n' "$test"`). One line. Never read from task text (D1).
- Writers: only `scripts/st-worker.sh`.
  - `start --autonomous`, local and remote: written next to `owns` and `session` when the `approve` folder is made.
  - `adopt --autonomous --task <file> --test <cmd>`: written with `owns` and `session` after `adopt` empties the `approve` folder.
  - `followup` of a worker whose worktree has `.stratum/approve`: replaced, never appended, after the round brief is written. Refused when the file is a symlink.
- Readers:
  - `hooks/st-approve.py` `request()` through `stored_test(root)` (contract C1).
  - `scripts/st-worker.sh goal` (contract C5).
- Removed: with the whole `approve` folder by `close` and by the `adopt` undo, as today.
- Validation (hook side, FR-007): missing, unreadable, empty, only white space, or more than one line after the final `\n` is removed: no test, so no Bash request that is not a commit.
- Validation (script side, FR-004): `--test` must be non-empty, one line, with no `(` or `)`. `start`, `goal`, `followup` and `headless` check this today; `adopt --autonomous` joins them. The refusal comes before any herdr call or file write.
- Guard: lock 2 (`lock2()`) denies, in a worker session, an Edit, Write, MultiEdit or NotebookEdit of any path under `.stratum/approve/`, and a Bash command with a word that holds `.stratum/approve`, or that names `.stratum` and `approve` in separate words or word parts, or by a glob or brace part, or that names `.stratum` and holds `$'`, or with a word whose real path from the hook's cwd is under `.stratum/approve/` (FR-006, D14, D16, D17, D18, contract C3b). Known limit (D19, D20): lock 2 is a text check, not a wall. Shell tricks get past it, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall.

## E2. `dropped` line

- Path: `<worktree>/.stratum/approve/dropped`, one line, replaced on each drop, removed when a request is sent (as today).
- Format (as today): `<rule>\t<detail>\t<command>`. Control characters become `?`. The command is cut at 300 characters.
- New rules:
  - `not-test`: a Bash command that is not a commit and gets no request. The detail is empty.
  - `segment`: a commit request with a segment whose first word is not exactly `git`. The detail is that first word.
- Existing rules keep their order and meaning: `never-list` (commit only), `commit-never`, `unjudgeable`, `git-word`, `flag`, `branch`, `owns-missing`, `git-error`, `outside-owns`.
- Reader: `st-worker.sh` `st blocked` prints it as `dropped\t<line>` (as today).

## E3. Worker life cycle of the stored test

| Step | Stored test |
|------|-------------|
| `start --autonomous --test A` | `A` |
| `adopt --autonomous --task F --test A` | `A` |
| `goal --test A` | unchanged; `goal --test B` stops |
| `followup --task F --test B` | `B` (replaces `A`) |
| `close`, `adopt` undo | removed with the folder |
| no `--autonomous` | no `approve` folder, no stored test, no hook request |
