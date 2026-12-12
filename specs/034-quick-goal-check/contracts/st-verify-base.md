# Contract: `ST_VERIFY_BASE` in `scripts/st-verify.sh`

Usage does not change: `st-verify.sh '<test command>' <file>...`.

| Case | Behavior |
|---|---|
| Not set | As today: `base` is HEAD, or the empty tree with no commit. Exception: a failing diff now fails (the diff rows). |
| Set to a value that `git rev-parse -q --verify --end-of-options "<value>^{commit}"` resolves, run with `GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none` on that call only (not exported) | `base` is the resolved SHA, for the unknown-path check and the comment scan. |
| Set, also to an empty value, and it does not resolve | prints `FAIL bad ST_VERIFY_BASE: <value>`, exits 2, prints no `ok` line, runs no check |
| Any case | the variable is unset before the check command runs, so the check cannot see it |
| Any case | after the check run, the script runs `export GIT_LITERAL_PATHSPECS=1 GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none`, so the check sees none of these settings (its git patterns still work), and the comment scan reads paths literally and reads no replace refs or grafts |
| Any case | both comment-scan diffs (tracked, and `--no-index` against `/dev/null`) run with `--no-ext-diff --no-textconv --no-color -a --src-prefix=a/ --dst-prefix=b/`. Binary policy: a binary file is scanned as text, so a comment line added in it is found like in any other file. NUL bytes are removed from the diff text before the scan (`LC_ALL=C tr -d '\000'`), and the exit of `git diff` is kept for the rules below |
| A tracked `git diff` in the comment scan exits non-zero, or a `--no-index` diff exits above 1 | prints `FAIL git diff failed: <file>`, exits 1, prints no `ok` line |
| A path that is an untracked folder | prints `FAIL git diff failed: <folder>`, exits 1, prints no `ok` line |
