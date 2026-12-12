# Contract: `ST_VERIFY_BASE` in `scripts/st-verify.sh`

Usage does not change: `st-verify.sh '<test command>' <file>...`.

| Case | Behavior |
|---|---|
| Not set | As today: `base` is HEAD, or the empty tree with no commit. Exception: a failing diff now fails (last row). |
| Set to a value that `git rev-parse -q --verify --end-of-options "<value>^{commit}"` resolves | `base` is the resolved SHA, for the unknown-path check (`:17`) and the comment scan (`:22-24`). |
| Set, also to an empty value, and it does not resolve | prints `FAIL bad ST_VERIFY_BASE: <value>`, exits 2, prints no `ok` line, runs no check |
| Any case | the variable is unset before the check command runs, so the check cannot see it |
| Any case | `export GIT_LITERAL_PATHSPECS=1` stays after the check run, so a check keeps git patterns |
| A tracked `git diff` in the comment scan exits non-zero, or a `--no-index` diff exits above 1 | prints `FAIL git diff failed: <file>`, exits 1, prints no `ok` line |
