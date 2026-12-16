# Data model: Goal loop batch 3

Three new files in the session's own `.stratum/` folder, plus one state field (research.md R7). The grant record and the gate settings are git-ignored files, the typed stamps are git-ignored files in `.stratum/typed/`, and all have `own` rows in DESIGN.md D13a. No Claude tool may write any of them (contract C5). A file that is missing, cannot be read, is not JSON or is not an object counts as "no stamp", "no grant" or "all stops on". An empty `state.json` counts as no grant (D51).

## E1. Typed stamp: `.stratum/typed/<session id>.json`

One file per session, named by the session id that matches `^[A-Za-z0-9_-]{1,128}$` (D69, D72). Written only by `hooks/st-typed.mjs` (`$.fs.write`, not a tool call) on every `prompt.submit`, in the folder of the first `.stratum` found walking up from the session's cwd (contract C8). Read and removed by `hooks/st-phase.py` at `UserPromptSubmit` and at `SessionEnd`.

| Field | Type | Rule |
|-------|------|------|
| `session` | string | `await $.session.id()` |
| `sha256` | string or null | when `e.origin.kind === "composer"` and `e.isMeta` is not true: the lower-case hex SHA-256 of `e.text` as UTF-8 (`crypto.subtle.digest("SHA-256", new TextEncoder().encode(e.text))`, research.md R2.8); else `null` |
| `time` | number | `Date.now() / 1000` |

The stamp never holds the prompt text (D42).

A stamp is valid for a prompt only when all hold: the hook payload has no `agent_id` (the main loop's prompt, not a subagent's), `session` equals the hook's `session_id`, `sha256` is a string equal to `hashlib.sha256(prompt.encode("utf-8", "replace")).hexdigest()` of the hook's `prompt`, and `time` is within 30 seconds of the hook's clock (`abs(now - time) <= 30`, the `WINDOW` constant of `hooks/st-phase.py`). `st-phase.py` removes the file on every `UserPromptSubmit` after it reads it, valid or not, and at `SessionEnd`, so a stamp is used once.

## E2. Grant record: `.stratum/st-grant.json`

Written only by `hooks/st-phase.py`. Read by `hooks/st-git-guard.py` (commit grant) and by the orchestrator (the `Read` tool or `cat`; contract S1).

| Field | Type | Rule |
|-------|------|------|
| `session` | string | the `session_id` of the typed prompt |
| `prompt_id` | string or null | the `prompt_id` of the typed prompt that made or last merged the record |
| `feature` | string or null | `state.json` `feature_directory` for a build gate answer, and for a grill answer when the state has no `define_before`; `null` for a task line (bound later) |
| `lane` | string or null | `state.json` `lane` for a build gate or grill answer; `null` for a task line (bound at the run's first lane start) |
| `commit` | `"on"`, `"ended"` or `null` | `"on"` when granted; `null` when never granted |
| `gates` | `"on"`, `"ended"` or `null` | as `commit` |
| `ended_by` | string or null | the last end reason: `build`, `done`, `feature`, `lane`, `new run`, `refused`, `session`, `state`, `lock` |
| `time` | string | UTC `YYYY-MM-DDTHH:MM:SSZ` of the last write |

### Write (UserPromptSubmit, typed stamp valid, not `worker_session(cwd)`)

1. Find the phrases (contract C1). None: write nothing.
2. Merge into the record when it parses, its `session` equals this session, no field of it is `"ended"` (any end starts a new record; F22), and its `feature` and the new `feature` are equal or one of them is `null`. Set each found phrase to `"on"`, set `prompt_id` and `time`, and bind `feature` and `lane` when the record has `null` and the new value is not `null`.
3. Else write a new record with only the found phrases `"on"` and the others `null`.
4. Print the note `Stratum: grant written: <names>.` (contract C3).

### Ends (any `st-phase.py` event with this session's `session_id`)

A record covers one run (D45, FR-004): from its grant to the run's end, which is `Phase: done`, a refused gate, a new typed run, a lane change, or the session end. It covers one feature too when the run has a spec folder: `feature` binds to the first `feature_directory` the run records. A run with no spec folder (Fast) keeps `feature` `null`, and the guard then checks no feature. The commit grant never applies in the Quick or Design lane (guard check 2).

An end sets the field to `"ended"` and `ended_by`. An end changes only fields that are `"on"`; a `null` field stays `null`, and `ended_by` is set only when a field changed (D51). No code path sets `"on"` on a field that is `"ended"` (D39). Only a new record, made by a new typed grant (step 3), has `"on"` again.

`st-phase.py` reads the record once per hook event, under an exclusive `flock` on the `.stratum` folder for the whole read, change and save of the record and the state (D77). It applies the ends and the write in memory in the order of this section and "Write", and saves the record at most once per event, with `save()`, only when it changed.

| Event | Ends | `ended_by` |
|-------|------|------------|
| `Build done.` line seen (`CLEAR`), or `phase` set to `close` | `commit` | `build` |
| `Phase: done` line seen (`DONE`), also when the state cannot be read (D75) | `commit` and `gates` | `done` |
| `st-phase.py` records a new `feature_directory` (the Define path): binds when the record's `feature` is `null`, else ends when it differs | both | `feature` |
| a lane start (`define`, `fast`, `quick`, `full` or `design`, typed or by a Skill or Agent call; the Agent Quick route of D65; `st-plan`, `st-inspect` or `st-build` under lane `fast`, which set `full` (D74, D77)): binds `lane` to the new `state.json` `lane` when the record's `lane` is `null`, else ends when it differs | both | `lane` |
| a typed lane command line (contract C1 `LANE`) whose `prompt_id` differs from the record's `prompt_id` | both | `new run` |
| a refused gate (D43, contract C1 "Refused gate"): at `UserPromptSubmit`, while a gate is open, a typed answer (valid E1 stamp) other than `yes`, `yes, commit auto` or `yes commit auto` | both | `refused` |
| `SessionEnd`, or `SessionStart` with `source` `resume` or `clear` (these return at once, D51) | both | `session` |
| a main-thread or subagent event that changes the state while the state's `session` is another session's (E4, D73, D76) | both | `session` |
| `state.json` missing or unreadable on a `UserPromptSubmit` of the grant's session (D70, D75) | both | `state` |
| the `.stratum` folder exists and its lock cannot be taken (D78) | both | `lock` |

The record is ended before step 1 of Write runs, so a new lane command with phrases makes a new record.

A standalone `/stratum:st-build` or worker skill sets the state lane to `none` without binding it. The guard then refuses the commit grant by its lane check (D62), so the record is not ended there.

### Read by the guard (FR-004, FR-005)

The commit grant holds only when all hold, checked on every commit. The cheap checks of the commit come first (mode `ask`, `--amend`, `elsewhere`, `-c trailer.*`), so the checks below read files and run `git` only for a commit they could allow. The session id comes in as a parameter of `judge()` and `granted()`.

1. The record parses, `session` equals the payload `session_id` (a non-empty string), and `commit` is `"on"`.
2. `state.json` in the same folder parses and is not empty; its `phase` is not `close` or `done`; its `session` is null or the payload's session (D77); its `lane` equals the record's `lane`, and that lane is not null, `quick` or `design` (D45, D62); and, when the record's `feature` is not `null`, its `feature_directory` equals it.
3. The commit's repo has the same git common dir as the project (`CLAUDE_PROJECT_DIR`, or the commit's folder when it is unset) (D49).
4. `git symbolic-ref HEAD` in the commit's folder prints a `refs/heads/` ref that is not `refs/heads/main`, `refs/heads/master` or `refs/heads/<origin/HEAD target>`. The target is `git symbolic-ref refs/remotes/origin/HEAD` with `refs/remotes/origin/` cut, empty when that fails (D40, D50, research.md R8). A detached HEAD gets no grant.

A command that changes the branch makes the commit `elsewhere`: `git switch`, `git checkout`, and `git symbolic-ref` unless it has exactly one operand, no `$` in that operand and no delete flag (the write form `symbolic-ref HEAD <ref>` and the delete form count; the read form `symbolic-ref [--short] [-q] HEAD` does not) (D78, D79). Redirections such as `2>&1` or `>/dev/null`, with their targets, are dropped before that count (D79).

## E3. Gate settings: `.stratum/st-gates.json`

Written only by the user, by hand. Read by the orchestrator (contract S1).

```json
{ "risk-high": true, "move-up": true }
```

| Key | Default | `false` means |
|-----|---------|---------------|
| `risk-high` | `true` | under auto gates, gates pass in a `risk: high` run, and the grill may offer "auto gates" in one |
| `move-up` | `true` | the run moves up a lane without asking the user. D28 stays (D41): the move-up ends the grant (E2 `lane`), so the new lane starts with no grant and its gates stop until the user grants again |

Only the JSON value `false` turns a stop off. A missing key, any other value, a missing file or a file that does not parse: the stop is on.

## E4. State field: `session` in `.stratum/state.json`

The existing `state.json` gains one field, `session`. `hooks/st-phase.py` writes it on each event whose step changes the state, a subagent event included (its `session_id` is its parent session's), and on each main-thread lane start, even when phase and lane do not change (D73, D76, D77). Nothing clears it. Its value is the session id of that event. The guard (E2 check 2) and the grant checks accept a state whose `session` is null or the record's session (D77, D79).
