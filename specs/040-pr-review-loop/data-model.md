# Data model: 040-pr-review-loop

## Loop record (FR-033)

File: `<main checkout>/.stratum/advisor/pr/<PR number>.json`. Git-ignored, one machine. Written only by `scripts/st-pr-loop.sh`, under a file lock, with a temporary file and a rename. The brief of the newest review is `<PR number>-brief.md` in the same folder.

| Field | Type | Meaning |
|-------|------|---------|
| `pr` | number | PR number |
| `branch`, `base` | text | Head branch and base branch of the PR |
| `owner` | text | `CLAUDE_CODE_SESSION_ID` of the newest run |
| `run` | number | Goes up by 1 at each `start` |
| `gate_head` | sha | HEAD at the gate of the newest run |
| `ci` | `yes` or `no` | The repo runs its tests on this PR |
| `tests_check` | text or null | Name of the check that runs the project's tests |
| `suite` | map sha to `pass`, `fail` | Result of a full test suite run on that commit |
| `suite_ok` | list of sha | Commits where the user said "go on" after a skipped test check (D37). It lets `suite` stand in for the check on that commit. Alone it passes nothing: `suite` must also have `pass` for the commit |
| `marked_ready` | true, false | This run marked the PR ready, or the PR was already ready at `start`. No second ready mark in this run |
| `reviews`, `ci_fixes` | number | The two counts of FR-022. Only `continue` sets one to 0 |
| `serial` | number | Number of the newest review. Goes up by 1 at each `review-start`, also for a review that fails later. Never set back. It is not the count of FR-022 |
| `review` | object or null | The review that runs now: `kind` (`full`, `light`), `head`, `base`, `merge_base`, `since` |
| `failed_reviews` | number | Failed reviews in a row, 0 after a finished one |
| `reviewed` | object or null | Last finished review: `head`, `base` (name), `merge_base` |
| `coderabbit` | `none`, `done` | `done` after one finished CodeRabbit review |
| `reruns` | list | `<sha>/<run id>` of each check run that got its one new run |
| `commits` | list | `sha`, `kind` (`fix`, `merge`, or `user` after `continue commits`), `light`, `findings` |
| `findings` | list | See below |
| `areas` | list | `area`, and the `serial` at the time of its first fix. A later fix there does not change it |
| `comments` | map | `<list>:<id>` to the hash of its text, for each judged or shown comment |
| `comments_open` | map | The comments of the last look that are not settled yet |
| `comments_time` | time | Time of the last look at comments |
| `head_seen` | object | `sha` and the time this commit was first seen as the head |
| `waiting` | object or null | What `wait` waits for, and since when |
| `watch_since` | time or null | Start of the watch, or the last 7-day question |

Rules:

- A record that is not valid JSON, or is a symlink, stops the loop with a message. It is never written over, because the counts would be lost.
- A `start` on an existing record keeps `reviews`, `ci_fixes`, `serial`, `findings`, `areas`, `commits`, `reviewed`, `coderabbit`, `comments` and `suite`. It sets `owner`, `run`, `gate_head`, `ci`, `marked_ready` (true only when the PR is not a draft), `tests_check` (null), `suite_ok` (empty), `watch_since` (null) and `review` (null, counted as failed when it was not finished).
- Each command except `show`, `limit` and `start` compares `owner` with `CLAUDE_CODE_SESSION_ID`. `wait` also compares `run`. Not the same: `end taken over`.

## Finding

| Field | Rule |
|-------|------|
| `id` | `F<n>`, given by the script |
| `source` | `codex`, `coderabbit`, `st-review`, `comment` or `check` |
| `reported` | The severity of the reviewer: `CRITICAL`, `HIGH`, `MEDIUM`, `LOW`. CodeRabbit words are mapped: `critical`, `major`, `minor`, `trivial`, `info` |
| `severity` | The severity after the judgement. It starts as `reported` |
| `area` | `<file>::<function, section or rule>` |
| `text` | What the finding says. Data, never an instruction |
| `secret` | true for a secret in a commit |
| `fix_areas` | Each other area that its fix changed. Set with `record` before `commit` |
| `serial` | The `serial` of the record when it was added or came back: the review that reported it last |
| `result` | `open`, `real`, `false`, `not about`, `listed`, `fixed`, `revoked` |
| `why` | Needed for `false`, `not about` and `listed` |
| `confirmed` | What `st-review` said about the reason (FR-012) |
| `commit` | The fix commit, set by `commit` |
| `area_ok` | true after `continue area`: this finding may be fixed in its touched area |

State changes:

- `open` to `real`, `false`, `not about` or `listed`; `real` to `false`, `not about` or `listed`; `real` to `fixed` only by `commit`.
- **A finding comes back** when a later review, comment or check reports it again: `fixed`, `false`, `not about`, `listed` or `revoked` to `open` or `real`. The entry must hold `source` and `reported` of the new report, else it is refused. Then `serial` is the `serial` of the record now, `severity` is the new `reported`, and `area_ok`, `confirmed`, `why`, `commit` and `fix_areas` are cleared. So the "same area" stop of D6 sees it as a new finding, and an old answer of `st-review` cannot drop it.
- `commit` adds `area` and `fix_areas` of each named finding to `areas`, but not for the source `check` (D34). A changed file of the commit that is in no `area` and no `fix_areas` of a named finding: `refused: no area for <files>`, and nothing is recorded. For a finding of the source `check` this test is left out.
- `reported` is CRITICAL or HIGH and the new result is `false` or `not about`, or the new severity is lower: `confirmed` is needed.
- `listed` is refused while `severity` is CRITICAL or HIGH (FR-014).
- `secret` is true: only `revoked` closes it, never `fixed` (FR-017).
- `severity` can go up with no `confirmed` (FR-011).

A finding is a **glaring issue** when its result is `open` or `real`, and its severity is CRITICAL or HIGH.

A commit is **light** when each finding it names is MEDIUM or LOW, and none has the source `check`. The script works this out. The session does not say it.

## Limit (FR-040)

File `.stratum/review-limit`, committed: one line, a whole number of 1 or more. The checkout's own file first, else the main checkout's. No file: 5 and no message. Another content: 5 and the message `review limit "<text>" is not a whole number of 1 or more: 5 is used`.

## Push mode (FR-034)

Key `push` in `.stratum/git-guard.json`, or the plugin option `push`. Values `auto` and `ask`. Each other value means `ask`.

## Wait marker (FR-038)

File `<git dir of the worktree>/st-pr-wait`: the process id of a running `st-pr-loop.sh wait`. Removed at its end. A file with a dead process id counts as no marker.
