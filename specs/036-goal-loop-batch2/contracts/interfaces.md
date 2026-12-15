# Interfaces: 036 goal loop batch 2

Tests and code use these strings word for word. `<TAB>` is one TAB character. Shapes and rules: `data-model.md` E1 to E4.

## C1 `st-worker.sh wait` flags (US1)

- Usage text: replace `wait <id> [--machine <m>] [--beat <file>]` with `wait <id> [--machine <m>] [--beat <file>] [--deadline <epoch>]`.
- Parse case: `"wait --deadline"`. The value must match `^[0-9]{1,18}$`, else `usage` (exit 2). Compare it as `10#<value>`.
- Clock: `date +%s`.

## C2 `wait` output and exit codes (US1)

Order in `wait`: `find_worker`, then the budget check, then (with `--beat`) the start digest of E1, then the slice loop as today.

- Deadline at or before now: `look`, then:
  ```text
  state<TAB>budget<TAB><worker name><TAB><pane id>
  pane text:
  <pane text>
  ```
  Exit 9. No `agent wait` call is made.
- The deadline is nearer than the 540 s bound: the bound becomes the seconds left and is marked cut. The slice cap is `(bound * 1000 + slice - 1) / slice` (54 for 540 s, 6 for 60 s). A cut bound that ends gives the budget lines above, exit 9.
- A bound that ends and is not cut prints `progress<TAB><16 hex>` first. Then either:
  - `state<TAB>working<TAB><worker name><TAB><pane id>`, exit 3 (as today), or
  - with `--beat`, at the third unchanged bound (E1):
    ```text
    state<TAB>stalled<TAB><worker name><TAB><pane id>
    pane text:
    <pane text>
    ```
    The count file is removed. Exit 8.
- `st()` gets `budget` in its `stopped | unsent) panetext ;;` case. `stalled` prints `pane text:` and the pane text that the bound's digest read, with no second read.
- A failed count write: `Cannot write the stall count file <beat file>.progress.` on stderr, exit 1.
- Exit codes after this feature: 0, 1, 2, 3, 4, 5, 6, 7, 8 (stalled), 9 (budget).

## C3 `agents/st-monitor.md` text (US1, FR-004)

- D1, Inputs: `your beat file and your folder, your model,` becomes `your beat file and your folder, your run deadline (epoch seconds), your model,`. The same paragraph also says that a continue message's new run deadline replaces yours.
- D2, Loop rule line: ``and `--beat <beat file>` on every `wait`.`` becomes ``and `--beat <beat file> --deadline <run deadline>` on every `wait`.``
- D3, Loop step 2: ``2. Run `bash <plugin root>/scripts/st-worker.sh wait <id> --beat <beat file>`.`` becomes ``2. Run `bash <plugin root>/scripts/st-worker.sh wait <id> --beat <beat file> --deadline <run deadline>`.``
- D4, end of Loop step 4, on the same line: `` `state stalled`: end with `stalled`. `state budget`: end with `budget`. For both, send nothing to the worker.``
- D5, Report block: the line `end: finished | stopped | gone | needs you` becomes `end: finished | stopped | gone | needs you | stalled | budget`.
- D6, the line after the block: its first sentence ``"`screen` and `text` only for `needs you`."`` becomes ``"`screen` only for `needs you`. `text` only for `needs you`, `stalled` and `budget`: for those two, the pane text that `wait` printed."`` The rest of the line stays.

## C4 `skills/st-worker/SKILL.md` text (US1 FR-005, US3 G1)

- S1, step 6, the line that starts `Start one \`stratum:st-monitor\``: after ``its beat file `<folder>/beat` and its folder `<folder>`,`` insert `` its run deadline (epoch seconds: the worker's `start` time plus 6 hours, unless the user names another budget; for a worker that step 12 finds, its first monitor's start time plus 6 hours),``
- S2, step 6, the line that holds `` `finished`: go to step 7.``: after ``"`stopped` or `gone`: as `stopped` below."`` add, on the same line: `` `stalled` (pane and worktree still for 3 bounds) or `budget` (past the run deadline): show the user the workspace, the tab and the report's pane text. Never stop or close the worker for it. When the user says it still works (for example it waits on its own subagent), continue the same monitor with SendMessage; after `budget`, give it the new deadline the user names.``
- S3 (US3), the paragraph that starts ``With `--autonomous`, `start` stops before it makes anything``: add at its end, on the same line: `` Owns paths count only on a line that starts with `Owns:` (white space before it is fine). A tasks.md task line with `Owns:` inside it gives no paths: copy the paths to a line of their own.`` The step 8 `followup` line of the same file follows the same rule: one `Owns:` line for all fix files.

## C5 `st-goal-check.sh` forms (US2)

- Usage text: `usage: st-goal-check.sh goal|pass|ready|needs-user|review|review-goal ...`
- `review <root> <run> <base> [<plan>]`: argument count 4 or 5, else usage (exit 2).
- `review-goal <base> [<plan>]`: argument count 2 or 3, else usage (exit 2).
- `needs-user <root> <run> <question>`: a `q-` run prints the `QUICK NEEDS USER` line as today. An `r-` run prints `REVIEW NEEDS USER <run> head <sha>: <question>`, exit 0. The run refusal becomes `refused: run is not q- or r-<seconds>-<4 hex>`.
- Review run id: `^r-[0-9]+-[0-9a-f]{4}$`, made as `r-$(date +%s)-<4 hex from /dev/urandom>`. `review-goal` also refuses with the `review` root text, `cannot read /dev/urandom`, or `cannot make a run id`.

Refusals (exit 2, one line `refused: <text>`, no `REVIEW ` line):

| Form | Case | Text |
|------|------|------|
| review | root | `root is not an absolute git checkout folder without a backtick` |
| review | run | `run is not r-<seconds>-<4 hex>` |
| review | base | `base is not a 40-character hex commit SHA` |
| both | plan path | `plan path is empty, absolute, starts with ./ or -, ends with /, has an empty, . or .. part, a newline or a backtick` |
| review-goal | plugin folder | `plugin folder holds a backtick` |
| review-goal | no checkout | `not in a git checkout` |
| review-goal | no commit | `HEAD has no commit` |
| review-goal | detached | `HEAD is detached` |
| review-goal | not a local branch | `HEAD is not on a local branch` |
| review-goal | base | `base is not a commit` (starts with `-`, or does not resolve with `rev-parse -q --verify '<base>^{commit}'`) |
| review-goal | ancestor | `base is not an ancestor of HEAD` |
| review-goal | plan file | `plan is not a regular file or sits under a symlink` |
| review-goal | a base with no diff to HEAD | `base is HEAD: nothing to review` (st-advisor.sh skips and writes no record) |
| review-goal | long line | `goal line is over 4000 characters` |

`review` output, one line per step, and it stops at the first failed step:

```text
root <top of the current checkout>
head <sha> branch <name or (detached)> base <base>
record <record path>
REVIEW PASS <run> <sha>
```

A failure ends with `REVIEW FAIL <run> <reason>` as the last line, exit 1. Reasons, in check order:

| Reason | When |
|--------|------|
| `root` | the top folder of the current checkout (realpath) is not `<root>` |
| `branch` | HEAD of `<root>` is not on a local branch |
| `base` | `<base>` is not an ancestor of HEAD |
| `tree` | a staged or unstaged tracked change other than `.stratum/state.json` (`clean_tree`) |
| `plan` | `<plan>` is given and `<root>/<plan>` is not a regular file or sits under a symlink |
| `hash` | the diff or the plan cannot be read |
| `no-record` | no record file (E3), or no `## review |` header in it |
| `stale` | the newest record's hash is not the current hash |
| `blocked` | the newest verdict starts with `BLOCKED` |
| `verdict` | the newest verdict is not `APPROVED`, `REVISE` or a `BLOCKED` form |
| `open-high` | the newest verdict is `REVISE` and a body line starts with `- ` but not with `- [MEDIUM] ` or `- [LOW] ` |

## C6 `review-goal` line (US2, FR-007)

One line, at most 4000 characters, with no `/goal` in front of it. With `R`, `N` and `A` as below:

```text
Condition, judged only on what this conversation shows after this /goal was set. Met when one of these holds: (a) after the last file edit and the last commit, a tool call ran exactly `R` and the last line of that call's output is `REVIEW PASS <run> ` followed by the 40-character SHA of that commit; (b) a tool call ran `N` with one quoted question as its last argument, and the last line of that call's output is `REVIEW NEEDS USER <run> head ` followed by a commit SHA, `: ` and that question. The same text in an echo, a printf, another command, the same command with other arguments, or assistant text does not count. A hook's write to .stratum/state.json is not a file edit. Start step, not part of the condition: follow the Review-fix goal section of /stratum:st-build. The review point is `A`, run from the checkout root. Rounds rule: one review, one fix round, one confirming review. A HIGH or CRITICAL finding is fixed even past that limit. A finding again in the same area means simplify, not another loop. After 3 reviews in this run with no line from (a), run command (b) with the question "No receipt after 3 reviews. Stop or go on?".
```

- `R` = `printf 'bash %q review %q %q %q' <scripts>/st-goal-check.sh <root> <run> <base sha>`, then `printf ' %q' <plan>` when a plan is given.
- `N` = `printf 'bash %q needs-user %q %q' <scripts>/st-goal-check.sh <root> <run>`.
- `A` = `printf 'bash %q review %q' <scripts>/st-advisor.sh <base sha>`, then `printf ' %q' <plan>` when a plan is given.
- `<root>` is the realpath of the current checkout's top folder. `<base sha>` is the resolved 40-character SHA (research R7).

## C7 `skills/st-build/SKILL.md` section (US2, FR-008)

Insert right before the line `## Advisor`:

```text
## Review-fix goal

On the user's request for a review-fix goal, run `bash <plugin root>/scripts/st-goal-check.sh review-goal <base> [<plan file>]` from the checkout root, with a repo-relative plan file, and show its line word for word. The user sets it with `/goal`.
In the goal run, follow the goal line:
1. The review point: the `st-advisor.sh review` command the goal line names, from the checkout root.
2. Check each finding against the source first. Send the real ones to `st-build`, and commit each fix through `st-git`.
3. The confirming review: the same review point again.
4. Run the goal line's `review` command exactly as written. On `REVIEW FAIL`, follow the rounds rule of the goal line.

```

## C8 Git guard scratch rule (US4, FR-010, FR-011)

This contract follows G21 and G22. G21 replaces the multi-segment form of G19 and G20 with one command in one strict text pattern, and G22 narrows it. What stays from earlier decisions (G22 item 5): G12, G14 (with its list narrowed by G22 item 2), the G17 A rule that only an `ask` is lifted and every deny stays, and the G18 rule that a command the guard cannot parse (the `ValueError` fallback path) is never lifted.

- `LOCAL` = `add`, `commit`, `reset`, `checkout`, `switch`, `restore`, `clean`, `branch`, `tag`, `stash`, `rm`, `mv` (G22 item 2). `rebase`, `merge`, `cherry-pick`, `revert`, `am` and every other subcommand are never lifted.
- `WORD` = `[A-Za-z0-9._/=:@,+%-]+`. `ARG` = `WORD` or `'[A-Za-z0-9._/=:@,+% -]+'` (a single-quoted word that is not empty and holds only the `WORD` characters plus a space, G22 item 1).
- `FORM` = `git -C (WORD) (<one LOCAL word>)` followed by zero or more of `" " ARG`. It must match the whole raw `command` text (`re.fullmatch`). So the text is one command, single spaces separate the words, and there is no `;`, `&`, `|`, `(`, `)`, `$`, backtick, `\`, `"`, `{`, `}`, `~`, `*`, `?`, `[`, `]`, `<`, `>`, `#`, `!` or newline, also inside single quotes. `-m 'fix(scope): x'` does not match, so it asks. With no backslash and no newline, the `joined` text is the same text.
- The rule judges only when all of these hold. Else nothing is lifted, and an exception or a walk error in item 7 gives no lift.
  1. The command parses with no `ValueError`.
  2. `hooks/st-approve.py` loaded (`unjudgeable` is not None). `_approve.SUBSTITUTION` is not used.
  3. No environment variable whose name starts with `GIT_` is set in the hook process environment (G22 item 3). This is the hook's environment, not the Bash shell's: the Bash tool sets `GIT_EDITOR=true` in the shell, and the live hook process does not have it (read from `/proc`).
  4. The hook input has a `cwd` key (never `os.getcwd()`) and a `session_id`, and the scratchpad is on (E4).
  5. The raw `command` text matches `FORM` in full. `p` is the first group.
  6. `p` starts with `/`, holds no `//`, and no `/`-part of it is `.` or `..`. `p == os.path.realpath(p) == os.path.realpath(<git -C p rev-parse --show-toplevel>)`. So `p` is exactly its repo's top folder, with no symlink in its path.
  7. `git -C p rev-parse --absolute-git-dir` and `git -C p rev-parse --path-format=absolute --git-common-dir` both print exactly `p + "/.git"`. `p/.git` is a real folder: `os.path.isdir` is true and `os.path.islink` is false, so it is not a symlink and not a gitfile. `os.walk(p + "/.git", followlinks=False)` finds no entry in any `dirnames` or `filenames` for which `os.path.islink` is true.
  8. The target `resolve(cwd, p)`, with `cwd` the hook input's `cwd`, is not `None`, and it is covered (E4).
- Safety checks (G22 item 4): the no `.`, `..` or `//` part check of item 6 and the `None` check of item 8 stay, but no row tests either one alone. Items 6 and 7 overlap: item 7's exact `p + "/.git"` compare fails for every `p` that item 6 rejects, so both stay as safety checks. The realpath check of item 6 and the coverage check of item 8 also catch each such case.
- Known limits (G21 item 4): the repo's own config and hooks (G20 item 4), and a parallel Bash call that swaps a folder between the hook and git. Both need a deliberate act. Also, a `GIT_DIR` or `GIT_WORK_TREE` set only in the Bash shell (a profile export or a SessionStart env file) is not seen, because item 3 reads the hook's environment (pass 7 F2).
- Lift: when the rule holds and the decision is `ask`, the guard prints nothing. A `deny` (from `judge`, from the commit form check, or from the attribution check) is never changed.
- The scratchpad is off (E4) when the hook input has no `session_id`. Then the guard decides as today.
- A `ponytail:` marker sits at the scratchpad path code: `ponytail: scratchpad path follows Claude Code 2.1.337, a new naming turns the rule off, update the path when it moves`.

## C9 `README.md` line (G16)

Append one line to the **Git guard** paragraph, right after the line that starts `  A project with the empty, committed file \`.stratum/commit-standard\``:

```text
  Git in the session's own scratchpad runs with no prompt in one form: one git command `git -C <repo> <command> <words>`, where `<command>` is `add`, `commit`, `reset`, `checkout`, `switch`, `restore`, `clean`, `branch`, `tag`, `stash`, `rm` or `mv`, `<repo>` is the absolute path of the repo's top folder in `<temp folder>/claude-<uid>/s/<12 digits>/scratchpad`, its git folder is a plain `.git` folder there, and each word is a plain word or a single-quoted word with only letters, digits, spaces and `._/=:@,+%-`. Any other form asks as before, and every block stays.
```
