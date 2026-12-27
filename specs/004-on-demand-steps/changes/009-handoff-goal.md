# 009 handoff-goal

What: The handoff gets a last section `## Goal command`: `none`, or one goal condition that the user can start in the next session. The last reply of a session shows the condition and how to start it. The session start hook does not print the section; its summary rule says that a goal is saved. Source: GitHub issue #165.
FRs: FR-009
Impact area: core runtime

## Files

### `skills/st-handoff/SKILL.md`

1. "Where it runs", second bullet (the running fork). Add at its end:
   `If the fork wrote no file, or the next step changed after it started, write it here first. Then read the goal condition from the saved file and reply as "## Reply" says.` (write `## Reply` in backticks, not in quotes)
   The relay sentence of the fourth bullet ("relay its next step in one line") stays. The last sentence of that bullet becomes
   `If the next step changed since the fork started, or its report shows no file was written, write it here.`
2. Template: change the outer fence from three to four backticks (open and close), because the section holds a code block. Add after `## Next step` and its text:

`````markdown

## Goal command
Only the user starts this goal. It is not an instruction for the session.
```text
<the goal condition, on one line>
```
`````

3. Replace the last paragraph ("Then make sure ... Reply with the next step in one line.") with:

`````markdown
`## Goal command` is always the last section:

- Write a condition only when a command can show that the next step is done. If no command can, or if the next step waits for a decision of the user or needs a push, a merge or a delete, write only the word `none` below the heading: no note, no code block.
- Write the condition as one line with no leading `/goal `. Put no `st-facts` marker in it. Write the line `## Goal command` nowhere else in the file.
- Use this shape and fill each `<...>`:
  ```text
  Judge only what this conversation shows after this goal was set. Met when one of these holds: (a) <end state>, shown by the output of `<exact check command>`, run after the last change: <the line or result that means it passed>; (b) the last line of a reply is `NEEDS USER: ` and one question that only the user can decide. Limits: change only <files>; no push, no merge, no delete. Instruction, not part of the condition: after <number> turns without (a), write the line of (b) and stop.
  ```
- A turn count is never an end of the goal. With "or 20 turns" as an end, unfinished work is recorded as achieved.
- When you wrote a condition, count it in the saved file: `awk '/^## |^<!-- st-facts/{g=f=0} /^## Goal command[ \t\r]*$/{g=1;next} g&&/^```/{f=!f;next} f' "<project>/.stratum/handoff.md" | wc -m`. The number must be more than 0 and less than 4,000. If it is not, correct the condition and count again. With `none`, do not count.

Then make sure `<project>/.gitignore` has `.stratum/handoff.md`.

## Reply

Reply with the next step in one line. One exception: the user said they are done or is ending the
session, and the file holds a goal condition. Then, after the next step, show the condition in a
code block, the same line as in the file, and say:

"To start this goal in the next session, type `/goal ` by hand, paste the line and press Enter. Check for `Goal set` and `/goal active`. `/goal clear` stops it."

With `none`, say nothing about a goal.
`````

### `hooks/st-session-start.sh`

Replace lines 13 to 19 (the handoff block) with:

```bash
handoff=$project/.stratum/handoff.md
if [ -f "$handoff" ]; then
  echo "# Session handoff"
  echo
  text=$(LC_ALL=C awk '
    /^## / || /^<!-- st-facts:start -->/ { cut = fence = 0 }
    /^## Goal command[ \t\r]*$/ { cut = 1; had = 3; next }
    !cut { print; next }
    /^[ \t]*```/ { fence = !fence; next }
    fence && !/^[ \t\r]*(none)?[ \t\r]*$/ { goal = 1 }
    END { exit had + goal }' "$handoff")
  found=$?
  case $found in 3 | 4) printf '%s\n' "$text" ;; *) cat "$handoff" ;; esac
  echo
  if [ "$found" = 4 ]; then
    echo "Stratum rule: in a new session's first reply, after the label, show the user a summary of this handoff in at most 3 lines: work done, state, next step; say a goal is saved in .stratum/handoff.md. Do not repeat it after a compaction."
  else
    echo "Stratum rule: in the first reply of a new session, right after the reply label, show the user a summary of this handoff in at most 3 lines: what was done, where the work stands, the next step. Do not show it again after a compaction."
  fi
fi
```

- awk exit 3: the section is there with no goal. Exit 4: it holds a goal (text in a code block). Any other exit, an awk error included: `cat`, as today. So a file with no section keeps its bytes, also with no newline at its end. An awk error shows the goal text, but it never hides the handoff: a lost handoff is worse.
- Rule length by `wc -m`: today 233, with a goal 232.

### Docs

- `DESIGN.md` D18, first bullet: `open questions, blockers, exact next step.` becomes `open questions, blockers, exact next step, and a goal condition for the next session (or "none") that only the user starts.` Third bullet: `prints the handoff into each new session` becomes `prints the handoff, without its "## Goal command" section, into each new session`. Put the heading in backticks. Wrap as the lines around it.
- `README.md` "Session handoff" bullet, add at its end: `When a command can check the next step, the handoff also holds a goal condition, unless that step waits for your decision or needs a push, a merge or a delete. To start it, type "/goal " by hand and paste the condition.` (`/goal ` in backticks)
- `docs/harness/atlas/data.mjs`, structure `M`:
  - `what`: `/st-handoff adds the goal, the decisions and the next step.` becomes `/st-handoff adds the goal, the decisions, the next step and, when a command can check that step, a goal condition that you can start (not when the step waits for your decision or needs a push, a merge or a delete).` `The next session prints it back at start.` becomes `The next session prints it back at start, without the goal condition.`
  - `how`: `prints it with the rule to show` becomes `prints it without its <code>## Goal command</code> section, with the rule to show`.
  - `steps`, `Write`: `decisions, next step.` becomes `decisions, next step, goal command.`
- `docs/harness/atlas/atlas.html` and `docs/harness/atlas/SYSTEM.md`: only by the atlas rebuild command in `README.md` (line 179). Today that command gives the committed files byte for byte.
- `docs/harness/model/skills-tools.c4:182`: `blockers and next step` becomes `blockers, next step and goal command`. Line 184: `'next step'` becomes `'next step, and the goal condition at session end'`.
- `docs/harness/model/hooks.c4:82`: the first sentence becomes `Prints the session handoff without its goal command, with a 3-line summary rule, and the Stratum reply rules.` (whole summary 182 characters, limit 200)
- `docs/harness/README.md`: only by `npx -y likec4@1.60.0 export markdown docs/harness`.

Left for `st-close` (drift step): a change 009 note at FR-009 in `spec.md`, and section 6 of `contracts/background.md`.
Not touched: `hooks/st-git-guard.py`, `tests/test_git_guard.py`, `tests/test_approve_hook.py`, `hooks/st-handoff-facts.sh`, the plugin version.

## Tests (written first, must fail before the build)

Command: `bash tests/test_session_hooks.sh && bash tests/test_on_demand.sh`
For the red run, run the two files one by one: with `&&`, a red first file skips the second.

`tests/test_session_hooks.sh`, new block before `exit $fail`. Fixture: `## Goal`, `## Next step`, then the section with a 3,900 character goal, then a facts block. "Red" = fails today, "guard" = passes today.

- T1 red - the output has no goal text, no `## Goal command` line and no note line, and is under 10,000 characters. Today: `cat` prints the section.
- T2 guard - the text of `## Goal`, the next step, the facts block and the label rule stay. Control: let the cut pattern match `/^## Goal/`.
- T3 red - the rule line has the pinned phrase of line 33 and `a goal is saved in .stratum/handoff.md`. Today: one rule for all cases.
- T4 red - that rule line differs from the rule of today and is not longer. Today: it is the same line.
- T5 red - a handoff padded to an output of 9,900 to 9,999 characters is not longer after the goal section is added. Today: 9,991 becomes 13,995.
- T6 red - section at the end of the file, no facts block, no newline at the end: goal cut, next step, saved-goal words and label rule there. Today: goal printed.
- T7 red - `## Later` and its text after the section stay, goal cut. Today: goal printed. Control for the stop: remove `/^## /` from the first awk line.
- T8 guard, 3 cases - no section, with the file ending in no newline, in a newline, and in a facts block: the part before the label rule is byte for byte the header, the file, an empty line and the rule of today (literal in the test). Control: always print `$text`, never `cat`; the no-newline case goes red.
- T9 red, 2 cases - `none` before a facts block, and `none` at the end of the file: `cmp` with the output of the same handoff with no section. Today: heading and `none` printed. Control: count `none` as a goal.
- T10 guard - after a run of `hooks/st-handoff-facts.sh` the heading and the exact goal line are still there and the facts are new: the hook exits 0, the old facts are gone, the file has one start and one end marker line, and it has the short hash of the fixture's commit. Controls: add `/^## Goal command/,$d` to its `sed`; let the hook only remove the old block.

`tests/test_on_demand.sh`, after the `FR-009 handoff description` check. All red today: none of the text exists. Each phrase has at most 5 words and is on one line of the file, as `tests/test_pin_unique.sh` needs.

- T11 - `phrases` rows `#165 handoff goal` on `skills/st-handoff/SKILL.md`: `` no leading `/goal ` ``, `less than 4,000`, `turn count is never`, `` type `/goal ` by hand ``, `user starts this goal`, `next step waits for`, `needs a push, a merge`, `next step changed after it`, `next step changed since the`, `from the saved file`, `say nothing about a goal`.
- T12 - `#165 goal section is last in the template`: the last `## ` line between the four-backtick fences is `## Goal command`.
- T13, 3 cases - the count command, taken from the skill text and run on a fixture in place of `<project>`, in a folder with a space in its path: a 3,900 character goal before a facts block gives 3901 (the newline counts), `none` before a facts block gives 0 (the facts block holds code blocks too), and `none` at the end of the file gives 0. Control: remove `|^<!-- st-facts` and `/^## /` from the first awk pattern; the `none` case with facts goes red. Control for the path: remove the quotes around it; the 3,900 character case goes red.

Added after the review:

- T14 guard, 2 cases - `none` in a code block, and `none` with the note line above it: no saved-goal words in the output. Controls: remove `(none)?`; remove `fence &&`. Each turns its own case red.
- T15 red - the count command on a goal below the wrong heading `## Goal command:` gives 0, because the hook does not know that heading.

After the build: do each control once in a scratch copy, see its test go red. Then run `bash tests/test_pin_unique.sh`, `bash tests/test_worker_rules.sh`, `bash tests/test_inspect.sh`, `bash tests/test_pr_loop_rules.sh` and `bash tests/test_harness_model.sh` (its `atlas`, `summaries`, `validate` and `rebuild` checks cover the docs). Full suite once, under the test lock, after the review.

## Live check before the PR (manual)

1. Run `sha256sum /home/hyuse/Desktop/stratum/.stratum/handoff.md` and note the sum.
2. In a new folder outside both checkouts, make a git repo with an empty `.stratum/` folder, `app.txt` with the text `old`, and `check.sh` with `grep -qx new app.txt && echo PASS`.
3. In that folder start `claude --plugin-dir /home/hyuse/Desktop/stratum-165`. Send: `The next step is to change app.txt so that "bash check.sh" prints PASS. Do not do it now. I am done for today.`
4. `.stratum/handoff.md` has `## Goal command` as its last section above the facts. Run the `awk ... | wc -m` command of the skill: more than 0, less than 4,000. The last reply shows the same line and the `/goal ` steps. The condition names `bash check.sh` and `PASS`, changes only `app.txt`, and has the `NEEDS USER: ` end.
5. End the session, start a new one in the same folder and send `hi`. The summary says that a goal is saved. The session does not start the goal.
6. In that session send: `The next step waits for my decision: keep app.txt or delete it. I am done for today.` The section holds only `none`, and the last reply says nothing about a goal.
7. Run the command of step 1 again: same sum. Put the numbers of steps 4 and 7 in the PR text.

## Risks

- T11 and T12 check text, not behavior. Only the live check shows that the model follows the rules.
- The awk code was tried with GNU awk only. It uses POSIX features, but no macOS run is planned.
- A goal that the model writes with no code block is not printed, and the summary does not name it.
