# Contract: `scripts/st-goal-check.sh`

Four forms. The test file `tests/test_goal_check.sh` and the script are written by different tasks, so every line below is exact.

```text
st-goal-check.sh goal <path> <check> <edit>
st-goal-check.sh pass <root> <run> <base> <branch> <check> <path>
st-goal-check.sh ready <stage> <root> <base> <branch> <path>
st-goal-check.sh needs-user <root> <run> <question>
```

A wrong form name or a wrong argument count prints `usage: st-goal-check.sh goal|pass|ready|needs-user ...` and exits 2.

## Names

- `here`: the folder of the script, `CDPATH= cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P`, so an exported CDPATH does not move it. `<plugin>` is its parent folder.
- `root`: the pinned checkout folder. In `goal` it is the caller's top level, `realpath` of `git rev-parse --show-toplevel`.
- `top`: the caller's top level, read the same way, before any `cd`.
- `copy`: the temporary clone folder, `copy=$(mktemp -d)`.

## Git environment

- First, the script unsets every name that `git rev-parse --local-env-vars` prints, so a caller's `GIT_DIR`, `GIT_WORK_TREE` or `GIT_INDEX_FILE` cannot redirect it. If that listing fails, the script prints `refused: cannot list git env vars` and exits 2.
- Every git call of the script runs through `g()`: `GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none git "$@"`. The two settings apply per call, with no `export`, so replace refs and grafts cannot change what the script reads. The check gets neither setting from the script.

## Input rules (every form, exit 2)

A failed rule prints one line `refused: <reason>` and exits 2. No `QUICK PASS` and no `QUICK NEEDS USER` line.

| Argument | Refused when |
|---|---|
| `<path>` | empty; starts with `/`, `./` or `-`; has a `..` part (`..`, `../x`, `x/..`, `x/../y`); ends with `/`; has an empty part (`a//b`) or a `.` part (`a/./b`, `a/.`); holds a newline; holds a backtick. In `goal` and `pass` also: `<root>/<path>` is a symlink, or any parent folder of it inside `<root>` is a symlink. |
| `<check>` | empty or only spaces and tabs; holds a newline; holds a backtick; or `true`, `:` or `exit 0` after trimming spaces and tabs |
| `<base>` | not 40 lower-case hex characters |
| `<run>` | not `q-<digits>-<4 lower-case hex>` |
| `<branch>` | holds a backtick, or `git check-ref-format "refs/heads/<branch>"` or `git check-ref-format --branch "<branch>"` exits non-zero (git allows a backtick) |
| `<root>` | holds a backtick; not absolute, not a folder, or `git -C <root> rev-parse --show-toplevel` fails; or that top folder and `<root>`, each with symlinks resolved by `realpath`, differ (both `realpath` calls must succeed, so two empty strings never match) |
| `<stage>` | not `edit` or `commit` |
| `<edit>` | holds a newline |
| `<question>` | empty or only spaces and tabs after trimming, or holds a newline |

`goal` also refuses (exit 2): the caller is not in a git checkout; HEAD has no commit; HEAD is not a 40-character SHA-1 commit (a sha256 repository); HEAD is detached; HEAD is not on a local branch; the plugin folder, the root or the branch holds a backtick (a backtick ends the backtick span around a command in the goal line); any staged change; an unstaged tracked change other than `.stratum/state.json`; a goal line over 4000 characters.

## Tree rule (used by `goal`, `pass` and `ready edit`)

Clean means: `git diff --cached --quiet` exits 0, `git diff --quiet` does not fail (exit 0 or 1), both `--name-only -z` lists exit 0, no name is staged, and every name in `git diff --name-only -z` is `.stratum/state.json`. Each of these `git diff` calls passes `--ignore-submodules=none`. Untracked files do not count.

## `goal`

Pins `root`, `branch` (`ref=$(git symbolic-ref -q HEAD)`, refused as detached when it prints nothing; a `ref` that starts with `refs/heads/` gives `branch=${ref#refs/heads/}`, any other is refused as not on a local branch; then the `<branch>` rule), `base` (`git rev-parse --verify HEAD^{commit}`) and `run` (`q-$(date +%s)-` plus 4 hex from `od -An -N2 -tx1 /dev/urandom`). Prints exactly one line, the text of [goal-line.md](goal-line.md), and exits 0. The target path may be untracked or missing at goal time.

## `pass`

Each step prints its line, then checks. The first failed check ends the run. Step names are the `<step>` of `QUICK FAIL <run> <step>`.

| # | Line printed | Check, fail step |
|---|---|---|
| 1 | `root <top>` | `top` equals `realpath <root>`, else `root` |
| 2 | `head <sha> branch <name or (detached)> base <base>` | `sha` = `git -C <root> rev-parse -q --verify 'HEAD^{commit}'`. Attached and the name is `<branch>`, else `branch`. `git merge-base --is-ancestor <base> <sha>` exits 0, else `base` |
| 3 | `commits <n>` | `git rev-list --count <base>..<sha>` is 1, else `commits` |
| 4 | `paths <each path, printf %q, space separated>` | the NUL list of `git -C "$root" -c core.quotePath=false --literal-pathspecs diff --ignore-submodules=none --no-renames --name-only -z "$base" "$sha"` (one line) is exactly `<path>`, and that `git diff` exits 0 (`wait "$!"` right after the read, the `paths` line still printed), else `paths` |
| 5 | `tree clean` or `tree dirty: <names>` | tree rule, else `tree` |
| 6 | (none on success) | clone and detached checkout of `<sha>` exit 0, else `copy` |
| 7 | the output of `st-verify.sh` (stdout and stderr), with each line that starts `QUICK ` indented by two spaces, then `PASS` on its own line when it exits 0 | `st-verify.sh` exits 0 (its own exit, not the exit of the print), else `check` |
| 8 | `copy head <copy sha>` | `git -C "$copy" rev-parse HEAD` is `<sha>`, else `copy-head` |
| 9 | `copy unchanged` or `copy changed: <names>` (the changed names of `git -C "$copy" -c core.fsmonitor=false diff --no-renames --name-only -z --ignore-submodules=none HEAD`, then those of the same diff with `--cached` that are not listed yet, so a change staged and then restored in the work tree is named, then `<path>` when its own status is not empty, then the hidden ones; each path is named once, the first time it is seen) | `git -C "$copy" -c core.fsmonitor=false status --porcelain --ignore-submodules=none --untracked-files=no` succeeds and prints nothing, `git -C "$copy" -c core.fsmonitor=false --literal-pathspecs status --porcelain --ignore-submodules=none --untracked-files=all --ignored -- "$path"` succeeds and prints nothing (the check did not write the pinned path back, ignored or not; other untracked files do not count), and no entry of `git -C "$copy" ls-files -v -z` has a lower-case tag (assume-unchanged) or the tag `S` (skip-worktree), and that `ls-files` exits 0, else `copy-tree` |
| 10 | `copy removed` | cleanup ran and the copy folder no longer exists, else `copy-removed` (its fail line comes instead of `copy removed`) |
| 11 | `after head <sha> branch <name or (detached)> tree clean` (or `tree dirty: <names>`) | HEAD of `<root>` is still `<sha>`, else `after-head`. Still on `<branch>`, else `after-branch`. Tree rule, else `after-tree` |
| 12 | `QUICK PASS <run> <sha>` | exit 0 |

On a failed step the last line is `QUICK FAIL <run> <step>` and the exit is 1. The copy is removed before the last line in pass, fail and interrupt (`trap cleanup EXIT`, `trap 'drop_copy; exit 130' INT TERM HUP`). If it cannot be removed, the output holds `copy left <path>` and no receipt (decisions.md B6 L6). `cleanup` first gives the owner `rwx` on every folder of the copy that lacks it (folders only, never files), so a check that removed a folder's write bit cannot block the removal, then runs `rm -rf`. `drop_copy`, run by `fail` and by the interrupt trap, runs `cleanup`, runs it once more when `copy` is still set, prints `copy left <path>` when `copy` is still set after that, then clears `copy`. No worktree of `<root>` is added, removed or pruned.

Step 7 runs, from inside the copy, exactly this line, then prints the output with `sed 's/^QUICK /  QUICK /'`:

```bash
vout=$(CDPATH= cd "$copy" && env -u ST_ROOT ST_VERIFY_BASE="$base" bash "$here/st-verify.sh" "$check" "$path" 2>&1); vrc=$?
```

It always runs, also when the commit deleted `<path>`. The script has no `export`.

## `ready`

Reads `top`, HEAD and the branch of the caller, checks in this order and prints one line. It changes no work-tree file, no staged entry and no ref. Like `git status`, git may refresh the stat data in `.git/index`.

| Stage | Checks, in order (name in the fail line) |
|---|---|
| `edit` | `root` (`top` equals `realpath <root>`, the same rule as `pass` step 1), `branch` (attached and on `<branch>`), `base` (HEAD is `<base>`), `path` (`<root>/<path>` is not a symlink and no parent folder of it is), `tree` (tree rule) |
| `commit` | `root`, `branch`, `base` (HEAD is still `<base>`), `tree` (every name in `git diff --no-renames --name-only -z --ignore-submodules=none HEAD` is `<path>` or `.stratum/state.json`, and every name in `git diff --cached --no-renames --ignore-submodules=none --name-only -z HEAD` is `<path>`: no staged change except the pinned path is allowed, and an unstaged `.stratum/state.json` is the only other change allowed; each list must exit 0; a staged rename lists its source too) |

Success: `ready <stage>`, exit 0. Failure: `not ready <stage>: <check>`, exit 1. A bad argument form: exit 2 (input rules; the symlink rule of `<path>` is not an input rule here). An untracked or missing target is allowed in both stages.

## `needs-user`

Prints `QUICK NEEDS USER <run> head <sha>: <question>` and exits 0. `<sha>` is `git -C <root> rev-parse -q --verify 'HEAD^{commit}'`. `<question>` is printed as it was passed. It never refuses because the caller is in another folder or on another branch. It refuses (exit 2, one `refused:` line) when `<root>` has no commit. A question that holds `QUICK ` is allowed.

## Test anchors

The negative controls of SC-001 copy `scripts/st-goal-check.sh` and `scripts/st-verify.sh` into a temp `scripts/` folder, edit the copy with `sed`, check that the copy differs from the original (`! cmp -s`), and run one case with it. The script keeps these exact texts:

| Control | Script text it targets | sed on the copy | Case that must then get a receipt |
|---|---|---|---|
| NC1 renames not split | the pass step 4 line, the only line holding ` --no-renames --name-only -z "$base" "$sha"` (other lines, such as the step 9 diff of the copy, also hold ` --no-renames` and stay as they are) | `/ --no-renames --name-only -z "\$base" "\$sha"/s/ --no-renames//` | rename whose source is not the pinned path |
| NC2 check on the working files | the one line holding `/st-verify.sh"`, which holds `cd "$copy"` | `/\/st-verify.sh"/s/cd "\$copy"/cd "\$root"/` | commit deletes the target, an untracked copy stays on disk, the check reads it |
| NC3 no copy-unchanged check | one line ending in `|| fail copy-tree` | `/|| fail copy-tree$/d` | check rewrites the target and hides a committed comment |
| NC4 no copy-HEAD check | one line ending in `|| fail copy-head` | `/|| fail copy-head$/d` | check moves the copy to the base, and the commit adds a comment |

`fail` is a function: it runs `drop_copy`, prints `QUICK FAIL $run <step>` as the last line and exits 1.
