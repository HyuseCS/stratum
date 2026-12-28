---
name: st-build
description: Full-lane Build phase. Run the build loop over tasks.md - test first, build, verify, commit per task; a debug try after 2 failed tries; review each story.
---

# /stratum:st-build

You are the orchestrator. You route and verify; subagents write the code.
Plugin root (`<plugin root>`) is two levels up from this skill's base directory. Pass every
subagent absolute paths: plugin root, project root, feature dir, and its task IDs.

## 0. Start

1. Read `<project>/.stratum/state.json`. If there is no `feature_directory`, stop and tell the
   user to run `/stratum:st-define`.
2. Read `<feature>/tasks.md`. Work on unticked tasks in order, phase by phase, except stories that tasks.md says share no files (see Parallel tasks).

## Per task

1. A test task goes to the `st-test` agent (`stratum:st-test`). It writes the test and shows it fails.
   Check the failing output yourself. A test that passes before the build is wrong.
2. The build tasks that follow go to the `st-build` agent (`stratum:st-build`). It builds until that test
   passes and ticks the task `[X]` in tasks.md. Setup tasks with no test go straight to `st-build`.
   On a `lock:` timeout line from an agent, tell the user the line and the test that waits, in short words.
3. **Verify.** From the project root, run
   `bash <plugin root>/scripts/st-verify.sh '<test command>' <files the task touched>`.
   It re-runs the test, greps the diff for added comment lines, and prints one line. Send any
   `FAIL` back to `st-build`. Then run `bash <plugin root>/scripts/st-shell-writes.sh <the agent's output file>` and read each printed command. Send it back to `st-build` only when the command writes or changes a file; drop a heredoc that writes no file. A send-back resumes the same agent (SendMessage), so check it again on its new lines only: note `wc -l < <file>` before you send it back, then run the script on `<(tail -n +<that count plus 1> <file>)`.
   A test marked `[lock]` runs only through the test lock: `bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'`, as a Bash call with timeout 600000 ms.
   A `FAIL test exited 75` whose output holds a `lock: waited ... ran nothing` line is a lock timeout, not a red test: run the same `st-verify.sh` command again under the same cap, at most 2 more times, as the `/stratum:st` verify rule says, and do not send it back to `st-build`. After the third timeout, stop and report the line to the user.
4. **Two tries.** A lock timeout is not a try. If the test is still red after 2 `st-build` tries, run the advisor (see Advisor): save the task text and both failure outputs to files in your scratchpad, then run
   `bash <plugin root>/scripts/st-advisor.sh test <feature dir> <task file> <test path> <failure 1 file> <failure 2 file>`: root cause or rabbit hole?
   For a `[P]` task in a worktree, run it in the main session after the subagent reports both failures, with the working directory at that worktree's root and `<feature dir>` as the main checkout's absolute path, so the record lands in the main checkout. Start the debug try from the main session too, with the worktree path; it diagnoses, fixes and verifies in that worktree.
   Then start a new `stratum:st-build` agent for a debug try, with the task, the test, both failure outputs, and the advisor's answer. Still red after it: bring the task to the user.
5. **Commit.** Commit the exact paths of the task yourself, as `<plugin root>/skills/st/commit.md` says, with tasks.md, and `<feature dir>/advisor.md` if it changed.

A task marked `[screen: <mode>]` goes to `/stratum:st-design` (Skill tool) in that mode, not to `st-build`. Go on with the other tasks while the screen waits, and show the screen's report with the story review.
If the Design lane cannot start (its tool check fails, or no dev server answers), pause only that task. Tell the user what is missing in short, simple words, and go on with the other tasks. On the user's "go", run the screen again from `/stratum:st-design` step 1.
Never move a `[screen]` task to `st-build` and its screen skills without telling the user.
If `/stratum:st-design` ends with no report, the screen task stays open: tell the user.
After the user's OK and the st-design commit, tick the `[screen]` task and commit tasks.md as in step 5.
A task that is both `[P]` and `[screen]` goes to `/stratum:st-design` in the main session, not to a worktree subagent.

## Parallel tasks `[P]`

When the user said "build with workers" or named a machine ("US2 on the laptop"), run the phase's `[P]` tasks with `/stratum:st-worker` (Skill tool), one worker per task. Otherwise use subagents:

When the project is this session's own repo, run each `[P]` task of a phase in its own subagent
with `isolation: "worktree"`, all started in one message.
In a worker session (its `.stratum/git-guard.json` has a `branch`), start none of them: run the `[P]` tasks one after another in the worker's own checkout, because each commit in another worktree asks the user.
The worktree can start from `main`, not the feature branch. Before a `[P]` task runs in a worktree, check `git -C <worktree> merge-base --is-ancestor <feature branch HEAD> HEAD`. If it fails, run the task in the feature checkout.
User stories that tasks.md says share no files run at the same time.
Each runs the per-task steps in its worktree, except step 4: a subagent whose test is still red after 2 tries stops and reports both failures.
A subagent whose test is green commits its own task there (step 5). After a debug try, resume it with SendMessage for that commit, and commit `<feature dir>/advisor.md` in the main checkout yourself if it changed.
Start it as `general-purpose`: the git guard denies a commit from a Stratum agent. Its brief says: push nothing.
Then check each branch (tests green, no added comments) and merge it into the feature branch yourself. Then follow the "After a merge" rule of `<plugin root>/skills/st/SKILL.md`, with the feature branch as the base.
Never delete a remote branch: the user does that. If the project is another repo, run `[P]` tasks one after another.

## Per story (after its last task)

1. The `stratum:st-review` agent on the story's diff. Each review is a new agent, never a resumed one, and its request holds no earlier findings or verdicts.
   Send the story's small-decision list to the advisors: `bash <plugin root>/scripts/st-advisor.sh decisions <feature dir> <list file>`.
2. For screen work not done by the Design lane, run the `st-impeccable` skill on the changed screens.
3. Check each finding against the source first (see `/stratum:st`). Send the real, small ones to
   `st-build`; verify and commit them like a task. Big ones go to the user. Drop the false ones.
4. Run the story's steps from `<feature>/quickstart.md`. Give the user exact steps for any
   step you cannot run.

## Stop only when

- A subagent is blocked, or a big decision falls outside the plan (see `/stratum:st`). Bring it
  to the user, one question at a time, with your recommendation. Decide small ones yourself.
- Work touches a higher impact area than the lane allows: move up a lane.

Note `git rev-parse HEAD` after each story's review fixes are committed: that is the story's review point.
When all tasks are ticked, run the end-of-Build advisor pass.
Skip the end-of-Build advisor pass when every story had an `st-review` and no code changed after the last one.
Otherwise run it once, on the changes after the last review only: `bash <plugin root>/scripts/st-advisor.sh diff <feature dir> <last review sha>`.
Handle its notes like review findings.
Then run `bash <plugin root>/scripts/st-advisor.sh count <feature dir>` and show its line word for word.
Then say `Build done.` on its own line: the Stratum hook clears the reply label.
Then say the build is done, list the small decisions and findings (fixed and dropped), and name
the next phase: `/stratum:st-close`.

## Review-fix goal

On the user's request for a review-fix goal, run `bash <plugin root>/scripts/st-goal-check.sh review-goal <base> [<plan file>]` from the checkout root, with a repo-relative plan file, and show its line word for word. The user sets it with `/goal`.
In the goal run, follow the goal line:
1. The review point: the `st-advisor.sh review` command the goal line names, from the checkout root.
2. Check each finding against the source first. Send the real ones to `st-build`, and commit each fix yourself, as `<plugin root>/skills/st/commit.md` says.
3. The confirming review: the same review point again.
4. Run the goal line's `review` command exactly as written. On `REVIEW FAIL`, follow the rounds rule of the goal line.

## Advisor

Read `<plugin root>/skills/st-build/advisor.md` before each advisor point.

## Always

- Never skip the commit guard. If a commit is blocked, tell the user; do not work around it.
- Push only when the user says "push".
- Watch each agent you summon. Answer its permission prompt when the answer keeps it in its brief. Bring every other prompt to the user with the exact text.
  The Codex tab lists are under Advisor. The worker lists are in the st-worker skill, step 6. In-session subagents: see the note under this rule in `/stratum:st`.
