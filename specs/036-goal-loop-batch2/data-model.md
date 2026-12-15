# Data model: 036 goal loop batch 2

No database. Four file or value shapes.

## E1 Stall count file (US1, G4, research R1)

- Path: `<beat file>.progress`, beside the `--beat` file in the monitor's folder. It is never in the worker's worktree.
- Content: one line `<digest> <count>`. `<digest>` is 16 lower-case hex digits (E2). `<count>` is `0`, `1` or `2`.
- Valid only when: a regular file, not a symlink, and its whole content matches `^[0-9a-f]{16} [0-9]+$` (one line). Anything else (missing, a symlink, a folder, junk, an empty file) counts as no count.
- Writes: first `rm -f -- <path> 2>/dev/null || :` (the script runs under `set -e`), so a symlink is removed and never followed. Then write the line. A failed write ends `wait` with `Cannot write the stall count file <path>.` (exit 1).
- Kept only with `--beat`. Without `--beat`, no file is read or written.

State transitions (one `wait` call, worker stays `working`):

| Moment | File before | Digest now | File after | Output, exit |
|--------|-------------|------------|------------|--------------|
| start, after the budget check | no count | `d` | `d 0` | none |
| start | valid | (not read) | unchanged | none |
| bound end, not cut | `d n`, n+1 < 3 | `d` | `d n+1` | `progress d`, `state working`, 3 |
| bound end, not cut | `d n`, n+1 >= 3 | `d` | removed | `progress d`, `state stalled`, pane text, 8 |
| bound end, not cut | `d n` | `e` (changed) | `e 0` | `progress e`, `state working`, 3 |
| bound end, not cut | no count | `d` | `d 0` | `progress d`, `state working`, 3 |
| bound end, cut by the deadline | any | (not read) | unchanged | `state budget`, pane text, 9 |
| deadline passed at start | any | (not read) | unchanged | `state budget`, pane text, 9 |
| any other exit (finished, blocked, approval, unsent, stopped) | any | (not read) | unchanged | as today |

The "no count at bound end" row covers a file that became junk or a symlink during the call.

Worked example, fresh start, still pane and tree: call 1 leaves `d 1` (exit 3), call 2 leaves `d 2` (exit 3), call 3 removes the file (exit 8).

## E2 Progress digest (US1, G3)

- `digest = first 16 hex of sha256( N + "\n" + W + "\n" )`, with `printf '%s\n' "$N" "$W" | sha256sum`.
- `N`, the normalized pane text: the `paneread` text (empty when the read fails), with escape codes removed by the same `sed` as `screen()`, every line that holds `esc to interrupt` removed, and every digit `0-9` removed.
- `W`, the worktree state: the output of one `rx` call (research R5): HEAD, `status --porcelain --untracked-files=all`, and `diff HEAD | git hash-object --stdin`, each with `git --no-optional-locks -C <Q>`. Then, in `<Q>`, `git --no-optional-locks ls-files -o --exclude-standard -z` (untracked files that are not ignored) piped to `xargs -0 -r sha256sum --`, which gives the content hash of each untracked file. The final 16-hex digest is computed locally. The `sha256sum` runs on the worktree's machine, so a saved machine needs it there. Its errors are dropped (`2>/dev/null`), so a machine without it adds no untracked content. A failed read gives what it printed.

## E3 Review record (US2, G8, G9; written by `scripts/st-advisor.sh`, read only)

- Path: `<main>/.stratum/advisor/branch/<slug>.md` (research R6).
- Header line: `## review | <UTC time> | sha256 <64 hex> | <verdict>`. `<verdict>` is `APPROVED`, `REVISE`, `BLOCKED` or `BLOCKED, user continued`.
- Body: `summary: ...`, then finding lines `- [<CRITICAL|HIGH|MEDIUM|LOW>] <location>: <claim> Evidence: <evidence>`, up to the next line that starts with `## `.
- Hash: sha256 of `git diff --no-ext-diff --no-color <base> <head> --`, followed by the bytes of `<plan>` when one is given. `st-goal-check.sh review` passes the full SHA of HEAD as `<head>`. `st-advisor.sh` passes `HEAD`, which is the same commit.
- The newest record is the last header in the file. Pass rule: the newest record's hash equals the current hash, and its verdict is `APPROVED`, or `REVISE` where no body line starts with `- ` other than `- [MEDIUM] ` and `- [LOW] `.

## E4 Session scratchpad (US4, G12, G13)

- `root = realpath(CLAUDE_CODE_TMPDIR or TMPDIR or "/tmp")`. An empty value counts as unset.
- `q = str(int.from_bytes(sha256(session_id.lower().encode()).digest()[:8], "big") % 10**12).zfill(12)`.
- `scratch = <root>/claude-<uid>/s/<q>/scratchpad`, with `<uid>` from `os.getuid()`.
- On only when: `session_id` is a non-empty string, `scratch` is a folder, `os.path.realpath(scratch) == scratch` (no symlink anywhere in the path), and its owner is `os.getuid()`.
- The rule is off when the hook input has no `cwd`, when an environment variable whose name starts with `GIT_` is set in the hook environment (G22 item 3), or when `hooks/st-approve.py` did not load. It never uses `os.getcwd()` (G19).
- A target comes only from `<p>` in a command whose whole raw text matches C8 `FORM`: one command `git -C <p> <subcommand>`, with the subcommand in C8 `LOCAL`, followed by plain words or single-quoted words with no punctuation beyond `._/=:@,+%-` (G21, G22). `<p>` is resolved against the hook input's `cwd`. `<p>` is absolute, has no `.`, `..` or `//` part, and equals its own realpath and the realpath of its `--show-toplevel` (G21 item 2). Its `--absolute-git-dir` and `--git-common-dir` both equal `<p>/.git`, which is a real folder with no symlink under it (G21 item 3). Any other text has no target. A target `d` that does not resolve (`None`) is never covered. The check never falls back to `cwd` or to the hook's own folder.
- Covered folder `d`: `git rev-parse --show-toplevel` and `git rev-parse --path-format=absolute --git-common-dir`, run in `d`, both give a path. After realpath, both are `scratch` or inside it (`os.path.commonpath`).
- Pinned pair: session `1d683a19-7e48-4e95-9275-8618e1bdaf4b` gives `q = 227096066002`.
