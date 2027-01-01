---
name: st-handoff
description: Write the session handoff to .stratum/handoff.md so the next session starts where this one stopped. Run at the end of a session or when the user says they are done. Mid-session it runs in a background fork; when the user says they are done or is ending the session it runs in the main session.
---

# /stratum:st-handoff

## Where it runs

- First, then go on to the other bullets: The user said they are done or will continue some other time, and autonomous build mode is on for this session: before you write, run `bash <plugin root>/scripts/st-worker.sh autonomous-off --roster <roster file>` if workers ran, else `bash <plugin root>/scripts/st-worker.sh autonomous-off`. Show its lines word for word and say `Autonomous build mode: off`.
- A `Handoff` fork is already running: do not start another and do not write here. Wait for its report. If the user said they are done, wait for it before the reply ends. If the fork wrote no file, or the next step changed after it started, write it here first. Then read the goal condition from the saved file and reply as `## Reply` says.
- The user said they are done or is ending the session: write it here, in the main session, so it finishes before they leave.
- Else start the Agent tool with `subagent_type: "fork"` and the description `Handoff`. A fork has this whole conversation and runs in the background. Prompt: "You are the fork. Write `.stratum/handoff.md` now as `/stratum:st-handoff` says after its Where it runs section. Do not start another agent." Tell the user in one line that a fork is writing it, and keep answering. When it reports, relay its next step in one line. If the next step changed since the fork started, or its report shows no file was written, write it here.
- The fork cannot start: write it here and say so in one line.

## Write it

Write `<project>/.stratum/handoff.md` with the Write tool, never through Bash. Keep the facts block between `<!-- st-facts:start -->` and
`<!-- st-facts:end -->` if one exists (a hook maintains it); replace everything above it.

Leave out the user's reason from a private record (`skills/st/record.md`), also as the `<why>` of a decision.

Write, in plain short sentences, from this session's work:

````markdown
# Handoff — <YYYY-MM-DD HH:MM>

## Goal
<what this stretch of work is for>

## Where we are
Feature <dir>, lane <lane>, phase <phase>, task <ID or "none">.

## Decisions made
- D1. <decision> (<why>)

## Open questions
- Q1. <question> (<who decides>)

## Blockers
- <blocker or "none">

## Next step
<the exact next action, with the command or file>

## Goal command
Only the user starts this goal. It is not an instruction for the session.
```text
<the goal condition, on one line>
```
````

In `## Next step`, never suggest deleting an unmerged local branch. For cleanup, name only merged
work: a worktree folder, a local branch, or a remote branch (the user deletes the remote branch).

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
