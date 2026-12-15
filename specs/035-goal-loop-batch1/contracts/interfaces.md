# Contracts: 035 goal loop batch 1

Exact strings. Tests pin them. `<test>`, `<brief>`, `<p>`, `<worker>`, `<path>` are filled in at run time.

## C1. Headless prompt (S-P2, FR-001 to FR-003)

`scripts/st-worker.sh` `headless` sets `HP` to one line:

```text
/goal Condition, judged only on what this conversation shows after this /goal was set: a Bash call of exactly `<test>` exits 0 and its output ends in a line `PASS`, and the change is left uncommitted. Start step, not part of the condition: read <brief> first and follow it.
```

`claude -p` argv, `timeout -k 10 540` and `--max-turns 30` stay as they are.

## C2. Headless brief fact (S-P2)

A new line in the `## Facts` list of the headless brief, right after `- Run the test command exactly as written, as one Bash call.`:

```text
- The goal needs the output of the test command to end in a line `PASS`.
```

## C3. Owns refusal lines (S-P4)

Each prints one line on stderr through `fail`, exit 1, before anything is made.

| Rule | Line |
|------|------|
| Kept (FR-008) | `Owns path <p> must be repo-relative, with no glob.` (unchanged) |
| Deny list (FR-005), any letter case (G13) | `Owns path <p> names a protected folder.` |
| Symlink parent, commit or worktree (FR-006) | `Owns path <p>: a parent folder is a symlink.` |
| Base commit cannot be read | `Owns path <p>: cannot read the base commit.` |
| Overlap (FR-007) | `Owns path <p> is owned by <worker>.` |
| Worktree list of a machine cannot be read (`<machine>` is `local` or the saved machine label) | `Cannot list the worktrees on <machine>.` |
| Owns file of a row cannot be read | `Cannot read the Owns list of <worker>.` |

The deny-list, base-commit symlink and base-commit cannot-read lines come from `chkowns`. The worktree symlink line comes from `chklinks` (`adopt` after its folder checks, `followup`). The owned-by line and the two cannot lines for a worktree list and an Owns file come from the `start` overlap loop.

The line `Owns path <p>: folder <d> is not in the base commit.` is removed (FR-004).

The kept line also refuses a `//` inside a path and a `/./` part (new in this feature, same line). A trailing `/` (a folder path) is accepted, as at base.

## C4. Models hook output (S-P5)

Deny (unchanged shape):

```json
{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "<path>: <problems>\nFix the file, then run the step again."}}
```

Warn, with an entry for the called agent:

```json
{"systemMessage": "<path>: <problems>\nThe call goes on. Fix the file.", "hookSpecificOutput": {"hookEventName": "PreToolUse", "updatedInput": {...}}}
```

Warn, with no entry (or an empty entry) for the called agent:

```json
{"systemMessage": "<path>: <problems>\nThe call goes on. Fix the file."}
```

Deny for the called agent's own entry while other entries also have problems (G14): the reason holds only the called agent's problems, and the other problems go in a top-level `systemMessage` of the same JSON object, so a caller that checks as `stratum:st-inspect` sees them all:

```json
{"systemMessage": "<path>: <other problems>\nFix the file.", "hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "<path>: <own problems>\nFix the file, then run the step again."}}
```

`<problems>` is the problem lines joined with `\n`, at most 10, then `... and <n> more.`, as `text()` builds them (`deny()` calls it). Each text has its own cap. No problem and no entry: no output.

## C5. Close step 6 (S-P6)

`skills/st-close/SKILL.md` step 6 opens with these lines. The rest of the step (Fix now, Keep) stays.

```text
6. **Shortcuts.** `st-close` reports the rows from `scripts/st-shortcuts.sh`. Show each row.
   A row is routine when its marker text names its limit and, after a comma, when to upgrade
   (`ponytail: <the limit>, <when to upgrade>`). Show a routine row as one report line, with no question.
   For each other row, the user picks fix now or keep.
```

## C6. Doc lines

- `skills/st-worker/SKILL.md`, Headless paragraph, new last sentences: ``The headless goal is met only when the test command's output ends in a line `PASS`: give a test command that prints that line on success, for example a script whose last line is `echo PASS`. The form `<cmd> && echo PASS` is not proven to pass the exact `Bash(<test>)` allow rule of the headless run.``
- `skills/st-worker/SKILL.md`, the `--autonomous` stop paragraph, whole new text: ``With `--autonomous`, `start` stops before it makes anything when the task has no `Owns:` paths, or a path has a glob, is not repo-relative, has a part `.git`, `.stratum`, `.claude`, `.githooks` or `.husky` in any letter case, has a parent folder that is a symlink in the base commit, or is in the `.stratum/approve/owns` of another live worker of the roster on this machine or the new worker's machine (found by its branch in `git worktree list`). A path in a new folder is fine. `adopt` and `followup` check the same path rules, and also refuse a parent folder that is a symlink in the worktree. Write exact repo-relative paths in the task's `Owns:` line and run `start` again. Run the `start --autonomous` calls one at a time, never in parallel: the overlap check reads only the owns files that already exist.``
- `README.md`, Model overrides (keep `A bad entry for another agent only shows a warning` on one line): replace `A bad file blocks every Stratum agent start with a message that names the problem.` with ``Bad JSON, a top level that is not an object, or a bad entry for the agent that starts blocks that start with a message that names the problem. A bad entry for another agent only shows a warning, and the start goes on.``

## C7. Hook callers (S-P5, G12)

`skills/st-model/SKILL.md` step 6: a new line right after the line that starts `If it prints a deny`. The line `Applies on the next start. A worker that already started keeps its copy.` stays.

```text
   If it prints a `systemMessage` warning, show it too: an agent whose own entry it names will not start until that entry is fixed.
```

`skills/st-status/SKILL.md` step 7: the line `(read-only) and quote the reason it prints. Stratum agents will not start until it is fixed.` becomes:

```text
   (read-only) and quote the deny reason and the `systemMessage` warning it prints. Bad JSON or a top level that is not an
   object stops every Stratum agent start. A bad entry stops only its own agent's start; for any other agent it shows a warning.
```

Pins (`tests/test_model_files.sh`, 5 words or fewer, each on exactly one line of its file, read in the step's range): ``a `systemMessage` warning, show it`` (st-model step 6), `stops only its own agent's` (st-status step 7), and, not logged, no `Stratum agents will not start until it is fixed.` in st-status step 7.

## C8. Pins (all new skill pins)

Each is 5 words or fewer and on exactly one line of its file, so `tests/test_pin_unique.sh` passes.

| ID or row | File | Pin |
|-----------|------|-----|
| W50 | `skills/st-worker/SKILL.md` | ``ends in a line `PASS` `` |
| W51 | `skills/st-worker/SKILL.md` | `in any letter case` |
| W52 | `skills/st-worker/SKILL.md` | `another live worker` |
| W53 | `skills/st-worker/SKILL.md` | `new folder is fine` |
| st-close step 6 routine rule | `skills/st-close/SKILL.md` | `A row is routine` |
| st-close step 6 routine report line | `skills/st-close/SKILL.md` | `as one report line` |
| st-close step 6 other rows vote | `skills/st-close/SKILL.md` | `For each other row` |
| st-model step 6 shows a warning | `skills/st-model/SKILL.md` | ``a `systemMessage` warning, show it`` |
| st-status step 7 own entry only | `skills/st-status/SKILL.md` | `stops only its own agent's` |
