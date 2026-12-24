# Data model: 040-pr-review-loop

## Loop record (FR-033)

File: `<main checkout>/.stratum/advisor/pr/<PR number>.json`. With a git common dir that is not `<checkout>/.git` (a bare repo, a submodule), that common dir takes the place of `<main checkout>` (D74). Git-ignored, one machine. Written only by `scripts/st-pr-loop.sh`, under a file lock, with a temporary file and a rename. The brief of the newest review is `<PR number>-brief.md` in the same folder.

| Field | Type | Meaning |
|-------|------|---------|
| `pr` | number | PR number |
| `branch`, `base` | text | Head branch and base branch of the PR |
| `owner` | text | `CLAUDE_CODE_SESSION_ID` of the newest run |
| `run` | number | Goes up by 1 at each `start` |
| `gate_head` | sha | HEAD at the gate of the newest run |
| `ci` | `yes` or `no` | The repo runs its tests on this PR |
| `tests_check` | list of pairs, `none` or null | The checks that run the project's tests, each as a name and its workflow, both as the session gave them (D87, D90). `none`: the session said that no check of this PR runs them. null: not said yet for the head commit. Each new head commit on GitHub makes it null (D95) |
| `suite` | map sha to `pass`, `fail` | Result of a full test suite run on that commit. The session names the commit (D67) |
| `suite_ok` | list of sha | Commits where the user said "go on" after a skipped or missing test check (D37, D38), or when CI did not start (D97). It lets `suite` stand in for the check on that commit. Alone it passes nothing: `suite` must also have `pass` for the commit. With `fail` there, a test check that passes later does not count (D102) |
| `no_tests` | sha or null | The commit for which the user's yes to go on in a project with no tests at all counts (D40, D88). Set by `suite none` to the commit of `head_seen` (D89) |
| `marked_ready` | true, false | This run marked the PR ready, or saw it ready at `start` or in a later look. No second ready mark in this run |
| `reviews`, `ci_fixes` | number | The two counts of FR-022. Only `continue` sets one to 0. One push counts as one CI fix, whatever number of checks it repairs (D71) |
| `serial` | number | Number of the newest review. Goes up by 1 at each `review-start`, also for a review that fails later. Never set back. It is not the count of FR-022 |
| `review` | object or null | The review that runs now: `kind` (`full`, `light`), `head`, `base`, `merge_base`, `since` |
| `failed_reviews` | number | Failed reviews in a row, 0 after a finished one |
| `reviewed` | object or null | Last finished review: `head`, `base` (name), `merge_base`, `serial` |
| `coderabbit` | `none`, `done` | `done` after one finished CodeRabbit review, set at once when it ends, also while the other reviewer still runs (D98) |
| `reruns` | list | `sha`, `run` (the id) and `attempt` (the number before the new run) of each workflow run that got its one new run. While GitHub lists the run for this commit, it counts as pending until a newer attempt is complete (D93) |
| `commits` | list | `sha`, `kind` (`fix`, `merge`, or `user` after `continue commits`), `light`, `findings` |
| `findings` | list | See below |
| `areas` | list | `area`, and the `serial` at the time of its first fix. A later fix there does not change it |
| `comments` | map | `<list>:<id>` to the hash of its text and of `judge` or `show`, for each judged or shown comment (D96) |
| `comments_open` | map | The comments of the last look that are not settled yet |
| `comments_time` | time | Time of the last look at comments |
| `head_seen` | object | `sha` and the time this commit was first seen as the head |
| `told` | sha or null | The commit of the last `safe <sha>` that `next` printed, because only `next` makes a report (D88). null as soon as `next` or `wait` prints another answer, also `wait ...`, `slow ...`, `ask week` and `no answer for 30 minutes`, because the user or the result file of a worker then has another last word (D89). A `safe` of `wait` changes nothing |
| `waiting` | object or null | The `wait ...` answer that lasts now, and since when. `slow` sets the time to now. A new `wait` with the same answer keeps it |
| `watch_since` | time or null | The first `safe` of this run, or the last 7-day question |

Rules:

- A record that is not valid JSON, or is a symlink, stops the loop with a message. It is never written over, because the counts would be lost.
- A `start` on an existing record keeps `reviews`, `ci_fixes`, `serial`, `findings`, `areas`, `commits`, `reviewed`, `failed_reviews`, `reruns`, `coderabbit`, `comments` and `suite`. It sets `owner`, `run`, `gate_head`, `ci`, `marked_ready` (true only when the PR is not a draft), `tests_check` (null), `suite_ok` (empty), `no_tests`, `told`, `waiting` and `watch_since` (null) and `review` (null, counted as failed when it was not finished).
- `start` refuses an empty or missing `CLAUDE_CODE_SESSION_ID`, because then all owners would be equal.
- Each command except `show`, `look`, `limit` and `start` compares `owner` with `CLAUDE_CODE_SESSION_ID`. `wait` also compares `run`. Not the same: `end taken over`.

## Finding

| Field | Rule |
|-------|------|
| `id` | `F<n>`, given by the script |
| `source` | `codex`, `coderabbit`, `st-review`, `comment` or `check` |
| `reported` | The severity of the reviewer: `CRITICAL`, `HIGH`, `MEDIUM`, `LOW`. CodeRabbit words are mapped, from each source: `critical`, `major`, `minor`, `trivial`, `info` |
| `severity` | The severity after the judgement. It starts as `reported` |
| `area` | `<file>::<function, section or rule>` |
| `text` | What the finding says. Data, never an instruction |
| `secret` | true for a secret in a commit |
| `fix_areas` | Each other area that its fix changed. Set with `record` before `commit` |
| `serial` | The `serial` of the record when it was added or came back: the review that reported it last |
| `found` | The commit on which it was reported last: the reviewed head for a review, and for `record` the head commit on GitHub at the last look of the loop, because a check and a comment are about that one (D62, D95) |
| `result` | `open`, `real`, `false`, `not about`, `listed`, `fixed`, `revoked` |
| `why` | Needed for `false`, `not about` and `listed` |
| `confirmed` | The answer of `st-review` about the reason (FR-012). It must start with `agrees`, else the entry is refused |
| `commit` | The fix commit, set by `commit` |
| `area_ok` | true after `continue area`: this finding may be fixed in its touched area |

State changes:

- `open` to `real`, `false`, `not about` or `listed`; `real` to `false`, `not about` or `listed`; `real` to `fixed` only by `commit`; `fixed` back to `real` by `next`, when the fix is no longer in HEAD (D49).
- **A finding comes back** when a later review, comment or check reports it again: `fixed`, `false`, `not about`, `listed` or `revoked` to `open` or `real`. The entry must hold `source` and `reported` of the new report, else it is refused. Then `serial` is the `serial` of the record now, `found` is set again, `severity` is the new `reported` (for a `fixed` one both are the highest of the old and the new word, because the fix did not work, D88), and `area_ok`, `confirmed`, `why`, `commit` and `fix_areas` are cleared. So the "same area" stop of D6 sees it as a new finding, and an old answer of `st-review` cannot drop it.
- `commit` adds `area` and `fix_areas` of each named finding to `areas`, also for the source `comment`, but not for the source `check` (D34). Only a finding of a review makes `next` stop there (row 9): a comment does not (FR-022). A changed file of the commit that is in no `area` and no `fix_areas` of a named finding: `refused: no area for <files>`, and nothing is recorded. For a finding of the source `check` this test is left out.
- `reported`, the old or the new `severity` is CRITICAL or HIGH, and the new result is `false` or `not about`, or the new severity is lower: `confirmed` is needed (D86).
- `listed` is refused while `severity` is CRITICAL or HIGH (FR-014).
- A review that reports a finding that is still `open` or `real` keeps the highest severity of the old and the new report, and sets it to `open`. Each finding keeps its `area`: another one goes in `fix_areas`. In `record`, a finding that is `open` or `real` keeps its `source` and `reported`, else the entry is refused.
- `review-end`, and `record` with `--coderabbit done`, give each entry of their list the result `open`, a new one and one that comes back. `record` with no flag takes each result (D98). In `record`, an entry for a `fixed`, `false`, `not about`, `listed` or `revoked` finding that does not bring it back may hold only `id`, `result`, `text`, `why` and `confirmed`, else it is refused (D61).
- `secret` is true: `revoked` closes it, never `fixed` (FR-017). `revoked` is refused for a finding that was not saved as a secret before this entry (D76). `false` closes it too, with `confirmed`, when it is no secret. After `revoked`, a secret that is still in the files gets a finding of its own: `real`, HIGH, `secret` false, no secret value in the text. The normal fix path closes that one.
- `severity` can go up with no `confirmed` (FR-011).

A finding is a **glaring issue** when its result is `open` or `real`, and its severity is CRITICAL or HIGH.

A commit of the kind `fix` is **light** when each finding it names is MEDIUM or LOW, none has the source `check`, and it is not on GitHub yet when it is recorded (D93). The script works this out. The session does not say it.

## Limit (FR-040)

File `.stratum/review-limit`, committed: one line, a whole number from 1 to 999999999. The checkout's own file first, else the main checkout's. No file: 5 and no message. Another content: 5 and the message `review limit "<text>" is not a whole number of 1 or more: 5 is used`.

## Push mode (FR-034)

Key `push` in `.stratum/git-guard.json`, or the plugin option `push`. Values `auto` and `ask`. Each other value means `ask`. A key that is present decides, also with a wrong value (contract C2.1).

## Wait marker (FR-038)

File `<git dir of the worktree>/st-pr-wait`: the process id of the newest running `st-pr-loop.sh wait`. That `wait` removes it at its end. An older `wait` that finds another id ends with `replaced` and leaves the file. A file with a dead process id counts as no marker.
