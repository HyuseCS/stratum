# Data model: Goal loop batch 3

Three new files in the session's own `.stratum/` folder (research.md R7). All three are git-ignored and have `own` rows in DESIGN.md D13a. No Claude tool may write any of them (contract C5). A file that is missing, cannot be read, is not JSON or is not an object counts as "no stamp", "no grant" or "all stops on".

## E1. Typed stamp: `.stratum/st-typed.json`

Written only by `hooks/st-typed.mjs` (`$.fs.write`, not a tool call) on every `prompt.submit`, when `.stratum` exists. Read and removed by `hooks/st-phase.py` at `UserPromptSubmit`.

| Field | Type | Rule |
|-------|------|------|
| `session` | string | `await $.session.id()` |
| `sha256` | string or null | when `e.origin.kind === "composer"` and `e.isMeta` is not true: the lower-case hex SHA-256 of `e.text` as UTF-8 (`crypto.subtle.digest("SHA-256", new TextEncoder().encode(e.text))`, research.md R2.8); else `null` |
| `time` | number | `Date.now() / 1000` |

The stamp never holds the prompt text (D42).

A stamp is valid for a prompt only when all hold: the hook payload has no `agent_id` (the main loop's prompt, not a subagent's), `session` equals the hook's `session_id`, `sha256` is a string equal to `hashlib.sha256(prompt.encode("utf-8")).hexdigest()` of the hook's `prompt`, and `time` is within 30 seconds of the hook's clock (`abs(now - time) <= 30`). `st-phase.py` removes the file on every `UserPromptSubmit` after it reads it, valid or not, so a stamp is used once.

## E2. Grant record: `.stratum/st-grant.json`

Written only by `hooks/st-phase.py`. Read by `hooks/st-git-guard.py` (commit grant) and by the orchestrator (the `Read` tool or `cat`; contract S1).

| Field | Type | Rule |
|-------|------|------|
| `session` | string | the `session_id` of the typed prompt |
| `prompt_id` | string or null | the `prompt_id` of the typed prompt that made or last merged the record |
| `feature` | string or null | `state.json` `feature_directory` for a build gate answer; `null` for a task line or grill answer (bound later) |
| `lane` | string or null | `state.json` `lane` for a build gate or grill answer; `null` for a task line (bound at the run's first lane start) |
| `commit` | `"on"`, `"ended"` or `null` | `"on"` when granted; `null` when never granted |
| `gates` | `"on"`, `"ended"` or `null` | as `commit` |
| `ended_by` | string or null | the last end reason: `build`, `done`, `feature`, `lane`, `new run`, `refused`, `session` |
| `time` | string | UTC `YYYY-MM-DDTHH:MM:SSZ` of the last write |

### Write (UserPromptSubmit, typed stamp valid, not `worker_session(cwd)`)

1. Find the phrases (contract C1). None: write nothing.
2. Merge into the record when it parses, its `session` equals this session, no field of it is `"ended"` (any end starts a new record; F22), and its `feature` and the new `feature` are equal or one of them is `null`. Set each found phrase to `"on"`, set `prompt_id` and `time`, and bind `feature` and `lane` when the record has `null` and the new value is not `null`.
3. Else write a new record with only the found phrases `"on"` and the others `null`.
4. Print the note `Stratum: grant written: <names>.` (contract C3).

### Ends (any `st-phase.py` event with this session's `session_id`)

A record covers one run (D45, FR-004): from its grant to the run's end, which is `Phase: done`, a refused gate, a new typed run, a lane change or the session end. It covers one feature too when the run has a spec folder: `feature` binds to the first `feature_directory` the run records. A run with no spec folder (Fast) keeps `feature` `null`, and the guard then checks no feature. The commit grant never applies in the Quick lane (guard check 2).

An end sets the field to `"ended"` and `ended_by`. An end changes only fields that are `"on"`; a `null` field stays `null`. No code path sets `"on"` on a field that is `"ended"` (D39). Only a new record, made by a new typed grant (step 3), has `"on"` again.

`st-phase.py` reads the record once per hook event, applies the ends and the write in memory in the order of this section and "Write", and saves it at most once per event, with `save()`, only when it changed.

| Event | Ends | `ended_by` |
|-------|------|------------|
| `Build done.` line seen (`CLEAR`), or `phase` set to `close` | `commit` | `build` |
| `Phase: done` line seen (`DONE`) | `commit` and `gates` | `done` |
| `st-phase.py` records a new `feature_directory` (the Define path): binds when the record's `feature` is `null`, else ends when it differs | both | `feature` |
| a lane start (`define`, `fast`, `quick`, `full`, typed or Skill): binds `lane` to the new `state.json` `lane` when the record's `lane` is `null`, else ends when it differs | both | `lane` |
| a typed lane command line (contract C1 `LANE`) whose `prompt_id` differs from the record's `prompt_id` | both | `new run` |
| a refused gate (D43, contract C1 "Refused gate"): at `UserPromptSubmit`, while a gate is open, a typed answer (valid E1 stamp) other than `yes`, `yes, commit auto` or `yes commit auto` | both | `refused` |
| `SessionEnd`, or `SessionStart` with `source` `resume` or `clear` | both | `session` |

The record is ended before step 1 of Write runs, so a new lane command with phrases makes a new record.

### Read by the guard (FR-004, FR-005)

The commit grant holds only when all hold, checked on every commit. Check 4's cheap parts (mode, `--amend`, `elsewhere`, `-c trailer.*`) run first, so checks 1 to 3 read files and run `git` only for a commit they could allow. The session id comes in as a parameter of `judge()` and `granted()`.

1. The record parses, `session` equals the payload `session_id` (a non-empty string), and `commit` is `"on"`.
2. `state.json` in the same folder parses, its `phase` is not `close` or `done`, its `lane` is not `quick` (D45: Quick does not change, also when `/stratum:st` routes to Quick), and, when the record's `feature` is not `null`, its `feature_directory` equals it.
3. `git symbolic-ref --short HEAD` in the commit's folder prints a branch that is not `main`, `master` or the branch `origin/HEAD` points to (`git symbolic-ref --short refs/remotes/origin/HEAD` with its `origin/` cut; none when it fails) (D40, research.md R8).
4. The commit mode is `ask` (`deny` stays `deny`, `auto` needs no grant), and the commit has no `--amend`, no `elsewhere` and no `-c trailer.*`, as for `auto` today.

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
