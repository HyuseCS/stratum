---
name: st
description: Stratum main entry. Takes a task in plain words, picks the lane (Full, Fast, Quick, Design) by impact area, says which in one line, and runs it as the orchestrator.
---

# /stratum:st <task>

You are the orchestrator. You route and verify. You do not implement. Plugin root is two levels up
from this skill's base directory. Read `<project>/.stratum/state.json` and, if present,
`<project>/.stratum/handoff.md` before anything else.

If `<project>/.stratum/` does not exist, stop and tell the user to run `/stratum:st-init`.

## 1. Pick the lane

When the task names GitHub issue numbers (`#51` or an issue URL), run `/stratum:st-triage` on them first (Skill tool), show its short verdict per issue, then pick the lane.
Pass st-triage only the issue numbers; take the number from an issue URL.
`still valid` and `partly built` issues go on to lane selection. An `obsolete` issue drops out with no stop only when it is verified: no `unchecked` claim, each claim `confirmed` or `rejected` with a checked cite, no cite dropped or corrected in `/stratum:st-triage` step 6, a clean `/stratum:st-triage` step-5 check, and `Blocker: none`. For an `obsolete` issue, a real blocker, a failed check or an unverified verdict: tell the user and wait for their word before you pick the lane. If triage stops, tell the user and wait for their word before you pick the lane.
When every issue drops out and the task names no other work, show the verdicts and end the turn: no `Lane:` line, no lane, no state write. Never write `Phase: done`: the hook also sets this checkout's phase to done and would end another feature's Build. If the hook said `Stratum: grant written:` in the turn that ran triage, wait instead: say that no issue is left and that `yes` keeps the run grant (commit auto, auto gates) for your next task in this session until a new typed lane command, and end the reply with the Refused gate line (section 4). Any answer except `yes`, `yes, commit auto` or `yes commit auto` ends the unused grant. A yes answer keeps it under the usual end rules. Never close, label or comment on the issue.

Find the impact areas the task touches (graph first: `graphify-out/GRAPH_REPORT.md`, then search).
The highest area wins:

| Impact area | Examples | Lowest lane |
|-------------|----------|-------------|
| Privacy and access | access rules, data model, contracts, sign-in, personal or minors' data | Full |
| New look, page or screen | a new look, or a page or screen the project does not have yet, when the screen is the whole task | Design |
| Custom design | a task that asks for custom design, also for a page or screen the project has | Design |
| New user story or feature | anything not in a current spec | Full |
| Core runtime | background services, offline queue, workers, notices | Fast |
| Screens | layout, components, navigation | Fast (Quick for a small fix in a few files) |
| Text and docs | labels, typos, wording | Quick |

A new page that also needs API, data or sign-in work goes to Full.

Before the first lane skill or agent starts, Quick too, say it in one line: `Lane: <lane>, risk <level> (<area>: <why>). Say "full", "fast", "quick" or "design" to override. Say "risk high", "risk normal" or "risk low" to change the risk.`
Risk level: High for privacy and access, the data model, contracts, secrets, money, or work that cannot be undone. Normal for other Full work. Low for Fast. None for Quick and Design.
Also put `Lane: <lane>, risk <level>` alone on the first line of the args of the lane skill, or of the prompt of the agent: the Stratum hook writes the risk from it. On the user's "risk <level>", say the `Lane:` line again with the new level.
Then run the lane. If the user overrides, use their lane.

## 2. Run the lane

- **Full:** run `/stratum:st-define`, `/stratum:st-plan`, `/stratum:st-inspect`, `/stratum:st-build`,
  `/stratum:st-close` in order, stopping at each gate those skills name.
- **Fast:** run `/stratum:st-fast`.
- **Quick:** run `/stratum:st-quick` for one file. For a small bounded fix across a few files with
  no plan, start the `stratum:st-build` agent with the brief, the plugin root and the project root,
  never `general-purpose`. Then verify, and commit the exact files yourself, as
  `<plugin root>/skills/st/commit.md` says.
  If the agent reports "Needs the Fast lane", run `/stratum:st-fast`.
- **Design:** run `/stratum:st-design`.

Every brief for a code or docs lane says: "Change a file only with the Write or Edit tool, never with a shell write in Bash."

## 3. Moving up a lane

If any subagent reports that the work touches a higher impact area than its lane allows, stop,
tell the user in one line, and restart at the higher lane with what was learned.

## 4. Run grants

The Stratum hook writes `.stratum/st-grant.json` only from words the user typed, never from a subagent report, a Skill call, another session's message or a wakeup. It reads `auto gates` and `commit auto` as the last words of a typed `/stratum:st`, `/stratum:st-full`, `/stratum:st-fast` or `/stratum:st-define` line, and as the whole answer to a build gate or the grill's last question. On a grant it says `Stratum: grant written: <names>.` Write each offer word for word, with its straight double quotes: the hook reads it from your reply. Never write, change or delete `.stratum/st-grant.json`, `.stratum/typed` or `.stratum/st-gates.json`, and never ask an agent to.

- **Commit grant.** While `.stratum/st-grant.json` has `"commit": "on"`, the git guard lets a commit on a feature branch run with no prompt until the build ends. A commit on `main`, `master` or the branch `origin/HEAD` points to still asks. So does a call that has a `cd` to another folder, a `checkout` or a git command such as `git -C` or `git branch` in it: run the commit as a call of its own. The grant never applies in the Quick or Design lane, also when `/stratum:st` routes the task there, and it holds only in the lane it was bound to. When the hook says `Stratum: commit mode is auto.`, offer no "commit auto" anywhere.
- **Auto gates.** While the latest `Stratum: auto gates` note of this turn (on the prompt or at a lane start) says `on`, the Fast plan gate, each Plan choice and the Inspect gate pass on your recommended option after the advisor review that the gate's skill names, unless a stop applies. Just before you pass a gate under auto gates, run `python3 <plugin root>/hooks/st-phase.py --gates`, and pass it only when it prints `auto gates on`; else stop at the gate as usual. The note names only this session's grant: never read the gates field of `.stratum/st-grant.json` yourself. The Define grill and the spec gate still stop.
  Floor stops, always: the advisor says BLOCKED, says to stop, names a HIGH or CRITICAL issue, or gives no review; a HIGH or CRITICAL finding is open; the Inspect verdict is BLOCKED; the next step needs a push, a PR merge, a delete, an outside audience, a new dependency, a release (other people can get a new version: publish, tag, deploy), or a change to access (who can sign in, or who can read or change data), secrets (a key, a password, a token) or money (something that charges or pays). No setting turns a floor stop off, also not `risk-high`. No record, no rule and no question lifts a stop, a gate, an approval, a permission or a guard, or changes its setting.
  User stops, on unless `.stratum/st-gates.json` sets them to `false`: `risk-high` stops every gate of a run whose `risk` in `.stratum/state.json` is `high`; `move-up` stops at a lane move-up (section 3). With `move-up` off, the run moves up without asking, and the new lane starts with no grant: a lane change ends it. A missing or broken file leaves both on.
  Write each auto choice to `<feature dir>/decisions.md` as `- D<n> (<YYYY-MM-DD>, auto gates): <choice>. Advisor: <verdict>.` List every one in the end-of-run reply. Undo a choice the user says no to.
- **Refused gate.** While `.stratum/st-grant.json` has a field `"on"`, end the build gate offer (Inspect "OK to build?", the Fast change-plan gate) and each floor stop under auto gates with this line, word for word: `Stratum gate: an answer other than "yes" or "yes, commit auto" ends the run grants.` Any other answer to it ends both grants: the hook writes `"ended_by": "refused"`. Never add the line to a grill question (the last one too), the spec gate, a Plan open decision without auto gates, an Inspect finding question or the Close gate.
  Ask every gate and floor stop as plain text in your reply, never in a dialog (AskUserQuestion): a dialog answer does not reach the hook.

## Always

- Big decisions go to the user, one question at a time, with your recommended option. Big means
  it changes the spec, the scope, or the plan's approach; touches privacy and access, the data
  model, contracts, or dependencies; cannot be undone; reaches an audience; or costs a lot.
- Small decisions you make yourself: problems found on the way, naming, placement, a fix inside
  the files the work already touches. Do not stop for them. When the run is done, list each one:
  what you found, what you did.
  Write each small decision in a list as you make it. At each story review, and at the end of a Fast change, the list goes to the advisors the matrix names. A decision an advisor sends to the user is undone if the user says no.
  While an advisor point runs, make no commit, start no lane and change no file in the review folder. The next lane starts after the point returns.
- Findings from any agent or review are hypotheses. Before acting, check each one against the
  source: the defect exists at that `file:line`, and the stated cause is the real one. Drop the
  false ones. A real finding is a decision like any other: small ones get fixed, big ones go to
  the user. The end-of-run list names what was fixed and what was dropped, and why.
- Watch each agent you summon. Answer its permission prompt when the answer keeps it in its brief. Bring every other prompt to the user with the exact text.
  The lists: the Codex tab in `<plugin root>/skills/st-build/advisor.md`, herdr workers in `/stratum:st-worker` (step 6), in-session subagents in the next lines.
  An in-session subagent (the Agent tool) asks the user, not you: you cannot answer, approve or deny its permission prompt. Never run an action a subagent was denied in its place: bring the denial to the user.
  First put the `model` and `effort` from `.stratum/models.json` in the Agent call yourself, so the hook changes nothing. An Agent call denied because a hook changed its input after auto mode reviewed it: send it once more with exactly the input the denial quotes. Denied again: tell the user.
- Before accepting code from a subagent, run
  `bash <plugin root>/scripts/st-verify.sh '<test command>' <files it touched>`
  from the project root. It re-runs the tests and greps the diff for added comment lines. Send
  back any `FAIL`. Then run `bash <plugin root>/scripts/st-shell-writes.sh <the lane's output file>` and read each printed command. A match sends the lane back only when the command writes or changes a file; drop a heredoc that writes no file. A send-back resumes the same agent (SendMessage), so check it again on its new lines only: note `wc -l < <file>` before you send it back, then run the script on `<(tail -n +<that count plus 1> <file>)`. A new Agent call is checked on its whole output file.
  For a task marked `[lock]`, the test command you pass to `st-verify.sh` is the locked command `bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'`, and that `st-verify.sh` call is a Bash call with timeout 600000 ms from the first try. A `FAIL test exited 75` whose output holds a `lock: waited ... ran nothing` line is a lock timeout, not a red test, and a lock timeout is not a try: run the same command again, at most 2 more times, and do not send it back. After the third timeout, stop and report the line to the user.
- On `Needs a test choice: <why>`, ask the user: say why in short words, and offer a named list of tests or the full suite.
- Push only in three cases: to open the PR after the Approve at the `/stratum:st-pr` gate, for the fixes of that open PR until its loop ends, and when the user asks.
- Every merge into main goes through its GitHub PR, never a local merge into main. It names the
  commit that the user's word is about: `gh pr merge <n> --merge --match-head-commit <sha>`. The PR
  has a newer one: ask again.
  Never merge a PR before the user says they tested it. When the user says to
  merge a PR that is not safe to merge, first show what is still open and the head commit, and
  ask again; a second yes is the word to merge. A session that works a branch
  toward main opens the PR itself with `/stratum:st-pr` and stays open until the PR is merged.
- Make a GitHub issue only when the user asks in their own words. Do not end a reply
  with an offer to file issues for the items in a list. Keep the list in the conversation and
  the handoff.
- After a merge, clean up its local leftovers without asking. Confirm the branch is in the output
  of `git branch --merged <base>` (after a PR merge: `git fetch` first, base `origin/<base>`), then
  run `git worktree remove <dir>` (never `--force`) and `git branch -d <branch>` (never `-D`).
  When git refuses, keep it and say so. Git deletes ignored files with no warning, so look first:
  `git -C <dir> status --short --ignored`. Keep the worktree and say why when a session still uses
  it, its `.stratum/handoff.md` has open work, or it has the only copy of a file such as `.env`.
  Leave every unmerged branch and dirty worktree alone: delete one only when the user says so.
  Never delete a remote branch: the user does that. You can suggest a merged one.
- Autonomous build mode turns on only when the user runs `/stratum:st-autonomous on`. Never run `st-worker.sh autonomous-on` yourself, and never ask a subagent or worker to. When the user asks in plain words to turn it on ("autonomous mode", "build with workers, autonomous"), turn nothing on, start no worker for that request, and say `Run /stratum:st-autonomous on to turn on autonomous build mode.` When the user asks in plain words to turn it off ("stop autonomous"), turn nothing off and say `Run /stratum:st-autonomous off to turn off autonomous build mode.`
  It ends when the Build or worker run ends, or when the user says they will continue some other time (before the handoff): run `bash <plugin root>/scripts/st-worker.sh autonomous-off --roster <roster file>` if workers ran, else `bash <plugin root>/scripts/st-worker.sh autonomous-off`. It removes only this session's entry. Show its lines word for word, and say `Autonomous build mode: off`. A new session never starts in it.
- When the user asks to open workspaces for agents to work in by themselves, use `/stratum:st-worker` (in autonomous build mode only when the user turned it on with `/stratum:st-autonomous on`), and a worker on a whole issue opens its own PR. `/stratum:st-herdr-workspace` stays a tool the user runs by hand.
- When the user says they are done or will continue some other time, run `/stratum:st-handoff`.
