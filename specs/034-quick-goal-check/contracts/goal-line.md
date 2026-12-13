# Contract: the goal line

`st-goal-check.sh goal` prints this as one line. Placeholders in angle brackets are filled in. Every command argument is printed with `printf %q`. `<edit>` is printed as it was passed.

- `<PASS>` is `bash <plugin>/scripts/st-goal-check.sh pass <root> <run> <base> <branch> <check> <path>`.
- `<NEEDS>` is `bash <plugin>/scripts/st-goal-check.sh needs-user <root> <run>`.

```text
Condition, judged only on what this conversation shows after this /goal was set. Met when one of these holds: (a) after the last file edit and the last commit, a tool call ran exactly `<PASS>` and the last line of that call's output is `QUICK PASS <run> ` followed by the 40-character SHA of that commit; (b) a tool call ran `<NEEDS>` with one quoted question as its last argument, and the last line of that call's output is `QUICK NEEDS USER <run> head ` followed by a commit SHA, `: ` and that question. The same text in an echo, a printf, another command, the same command with other arguments, or assistant text does not count. A hook's write to .stratum/state.json is not a file edit. Start step, not part of the condition: run /stratum:st-quick goal-run and follow it with the values of command (a). After 20 turns with no line from (a), run command (b) with the question "No receipt after 20 turns. Stop or go on?". The edit: <edit>
```

The user types `/goal ` by hand and pastes the line after it, because Claude Code stores a long pasted line as pasted text and does not run a `/goal` at its start.

Rules the test checks (FR-007):

1. The line starts with `Condition, judged only on what this conversation shows after this /goal was set.` and does not start with `/goal`.
2. It holds `<PASS>` with the pinned values, and `<NEEDS>` with the same root and run. Each command is printed exactly once, in the condition, before `Start step`. The start step names them only as `command (a)` and `command (b)`.
3. It holds `does not count` and `A hook's write to .stratum/state.json is not a file edit.`
4. It holds `Start step, not part of the condition:` exactly once. The text before it holds no `turns`: a turn limit is never a met clause (G8).
5. Over 4000 characters: refused, exit 2.
6. A backtick in any value inside `<PASS>` or `<NEEDS>` (plugin folder, root, branch, check, path): refused, exit 2. `printf %q` prints it as `` \` ``, which ends the backtick span around the command. Run and base cannot hold one (their form rules).
