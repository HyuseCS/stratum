# Feature Specification: st-pr reviews each PR and fixes it until no glaring issue is left

**Feature Branch**: `feat/185-st-pr-review-loop` (feature folder `040-pr-review-loop`)

**Created**: 2026-12-24

**Status**: Draft

**Input**: User description: "Issue #185: st-pr reviews each new PR and fixes it until no CRITICAL or HIGH finding is left. I want to make st-pr similar to '/ship' of claude code where upon creation of pr it is going to get reviewed and fixed until there are no glaring issues." Decisions are in `decisions.md`. The lines of issue #185 that keep the PR a draft during the reviews no longer hold (D21).

## The order

1. `st-pr` opens a draft PR after one Approve.
2. CI runs. A failed check is diagnosed, fixed and pushed, until all checks pass.
3. The PR is marked ready.
4. The first review runs: Codex and the one CodeRabbit run.
5. Real findings are fixed and pushed, CI passes again, and Codex reviews again, until a review is clean.
6. The report says "safe to merge". The PR stayed ready during steps 4 and 5.
7. The session watches the PR until the user merges it.

## Terms

- **Review**: one full pass over the PR's changes by the reviewers of FR-006 or FR-007. It is finished when it gave a verdict.
- **Severity**: CRITICAL, HIGH, MEDIUM or LOW. CodeRabbit `critical` is CRITICAL, `major` is HIGH, `minor` is MEDIUM, `trivial` and `info` are LOW.
- **About the PR**: the defect is in code the PR adds or changes, or the PR's change breaks other code. New code that makes an old defect reachable counts as a defect of the new code.
- **Glaring issue**: a real CRITICAL or HIGH finding about the PR.
- **Clean review**: a finished review with no open glaring issue.
- **Area**: the file plus the function, section or rule that a finding names. An area is touched when a fix for a review finding or a comment answered a finding there or changed it. The same cause in another place is the same area.
- **A check passes**: it is complete with success on the head commit, or it is skipped and a check that runs the project's tests passed on the same commit.
- **Limit**: the number of reviews one PR may get before the loop asks the user. The same number limits the CI fixes, with a count of their own. Both counts belong to the PR number and go on in each later `st-pr` run.
- **Safe to merge**: all conditions of FR-024 hold for the head commit of the PR.
- **Loop**: all steps of "The order" for one PR in one `st-pr` run.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Each PR is reviewed and fixed until it is safe to merge (Priority: P1)

The user runs `/stratum:st-pr` and answers Approve one time. The PR opens as a draft, becomes ready when CI passes, and is then reviewed. The same run checks each finding against the code, fixes the real ones, and reviews again until no glaring issue is left. The report then says "safe to merge" and tells in a few simple lines what happened on the way. The user types no other command.

**Why this priority**: This is the request. Today a review happens only when someone remembers it.

**Independent Test**: Run `st-pr` on a branch with one planted HIGH defect and green CI. The report does not say "safe to merge" until the defect is fixed, and it names the finding and the commit that fixed it.

**Acceptance Scenarios**:

1. **Given** a draft PR, **When** all checks of its head commit pass, **Then** it is marked ready and the first review starts with no other command.
2. **Given** a draft PR, **When** its checks still run or fail, **Then** no review runs.
3. **Given** a review with a glaring issue, **When** the judgement is done, **Then** the issue is fixed, verified, committed and pushed, and after green CI a new review runs. The PR stays ready.
4. **Given** a clean first review with nothing to fix and green CI, **When** both are done, **Then** the report says "safe to merge" after one review.
5. **Given** a MEDIUM or LOW finding and a count below the limit, **When** the session judges it worth a fix, **Then** it is fixed. **When** it is not worth a fix, **Then** the report lists it with why not.
6. **Given** a real defect that is not about the PR, **When** it is judged, **Then** it is listed and not fixed, and it does not hold the PR.
7. **Given** a PR change that stops another part of the system from working, reported as LOW, **When** it is judged, **Then** it counts as HIGH and is fixed.
8. **Given** a review that reports a glaring issue in an area that a fix pushed before that review touched, **When** the review ends, **Then** the loop stops and asks the user, with a simpler design as the recommended option.
9. **Given** the limit of reviews is reached, **When** a glaring issue is open or one more review is due, **Then** the loop stops and asks the user. **When** only a MEDIUM or LOW finding worth a fix is open, **Then** it stops and asks too: continue (fix it, with a new count) or list it and go on.
10. **Given** an open PR with new commits, **When** the user runs `st-pr` to update it, **Then** CI, the review and the fixes run as for a new PR, and a ready PR stays ready.
11. **Given** an update with no new commit since the last clean review and no open glaring issue, **When** `st-pr` runs, **Then** no new review runs and the report says so.
12. **Given** a review that ends with an error, a time limit, a block or no verdict, **When** it ends, **Then** it does not count as clean.
13. **Given** the user says to merge before the PR is safe to merge, **When** the session reads it, **Then** it first shows what is still open and asks again.

---

### User Story 2 - A failed CI is diagnosed and fixed (Priority: P1)

When a check fails, the loop finds the real cause first, fixes it, pushes, and CI runs again. This repeats until all checks pass. The user starts none of it.

**Why this priority**: No review starts before CI passes, so a red check would stop everything.

**Independent Test**: Run `st-pr` on a branch with one failing test. The loop names the cause, fixes the code and not the test, and the PR becomes ready.

**Acceptance Scenarios**:

1. **Given** a failed check that the PR causes, **When** the loop handles it, **Then** it names the cause with proof before it changes a file, then fixes, pushes and waits for CI again.
2. **Given** a failed check that the PR does not cause, **When** the loop handles it, **Then** it changes no code, runs the check one more time, and asks the user when it fails again.
3. **Given** the limit of CI fixes is reached, **When** a check still fails, **Then** the loop stops and tells the user the cause it found and what it tried. The PR keeps its state. Before the limit, a second failure in the same place does not stop the loop.
4. **Given** a CI fix, **When** it is made, **Then** it does not weaken, skip or delete a test or a check.
5. **Given** a check that still runs after 30 minutes, or a repo with CI that shows no workflow run on the commit after 30 minutes, **When** the loop sees it, **Then** it tells the user.

---

### User Story 3 - Fix pushes follow the git guard setting (Priority: P1)

The user sets a push mode in the git guard, like the commit mode. With `auto`, the guard asks nothing when the session pushes its own feature branch. With `ask` or no setting, it asks at each push as today.

**Why this priority**: Without it, the loop waits for a click in each round, so it is not like `/ship`.

**Independent Test**: With push `auto`, push the current feature branch in a normal session: the guard asks nothing. Push `main`, another branch, another remote, or with force: the rule of today holds.

**Acceptance Scenarios**:

1. **Given** push `auto` in a normal session on a feature branch, **When** the session pushes that branch to `origin`, **Then** the guard asks nothing.
2. **Given** push `ask` or no push setting, **When** the loop pushes, **Then** the guard asks.
3. **Given** push `auto`, **When** a push goes to `main`, `master`, the default branch, another branch or another remote, or is a force push or a delete, **Then** the guard asks or denies as today.
4. **Given** a worker that was started without the push option, **When** it pushes, **Then** the guard asks, also when the user's setting is `auto`.
5. **Given** a linked worktree with no guard file of its own, **When** the loop pushes there, **Then** the push mode comes from the main checkout's guard file, else from the plugin option.
6. **Given** a normal session, **When** Claude itself tries to write the guard file with an edit tool, **Then** the user is asked first. A Bash command asks nothing (D105).

---

### User Story 4 - The loop watches the PR until it is merged (Priority: P2)

After the report, the session watches the PR until the user merges it. It fixes CI failures, conflicts with the base, and real problems in comments from the user or CodeRabbit. It shows comments from other people and does not act on them.

**Why this priority**: A PR can break again while it waits. The reviews are of value without the watch.

**Independent Test**: On a test PR that is safe to merge, add a comment as the user that names a real defect. The loop fixes it. Add the same comment from another account: the loop only shows it.

**Acceptance Scenarios**:

1. **Given** the base moves and a conflict starts, **When** the watch sees it, **Then** the loop merges the base into the branch, solves the conflict, pushes, and reviews the result. It never rebases and never forces a push.
2. **Given** a comment from the user or CodeRabbit, **When** it names a real problem of the PR, **Then** it is judged and fixed by the same rules as a review finding.
3. **Given** a comment from any other account, **When** it arrives, **Then** the user sees it and the loop does nothing else with it.
4. **Given** a commit on the PR that the loop did not make, **When** the watch sees it, **Then** the PR is no longer "safe to merge", and the loop reviews the commit, or asks when the commit is not on this machine.
5. **Given** a merge, **When** the watch sees it, **Then** nothing more is pushed, and the final report names each open glaring issue, each commit that is not in the merge, and the remote branch when a late push made it again.
6. **Given** the PR is closed with no merge, **When** the watch sees it, **Then** the loop ends and the report says why.
7. **Given** 7 days with no merge, **When** the watch sees it, **Then** the loop reports and asks the user whether to go on with the watch. The watch does not end by itself.

---

### User Story 5 - A PR gets a review also with no Codex (Priority: P2)

When Codex is not installed or the advisor mode is `off`, the `st-review` agent and CodeRabbit review the PR in the same loop.

**Why this priority**: The user wants the same result on each machine and for each PR.

**Independent Test**: Run `st-pr` with advisor mode `off`. `st-review` and CodeRabbit review the PR, no Codex starts, and the report names both reviewers.

**Acceptance Scenarios**:

1. **Given** no Codex on the machine, or advisor mode `off`, **When** the first review runs, **Then** `st-review` and CodeRabbit review the PR and nothing goes to Codex.
2. **Given** CodeRabbit is missing or fails, **When** the review runs, **Then** the other reviewer still decides, and the report says "CodeRabbit did not review" and why.
3. **Given** a branch with no feature folder, **When** `st-review` reviews the PR, **Then** it reviews the PR's changes with no spec.

---

### User Story 6 - The user sets the limit (Priority: P3)

Setup asks for the limit and offers 5. The user can change it later with one command.

**Why this priority**: The default of 5 already works with no setting.

**Independent Test**: Set the limit to 1 and run `st-pr` on a branch with a planted HIGH defect: the loop asks the user after the first review.

**Acceptance Scenarios**:

1. **Given** a new project, **When** setup runs, **Then** it asks for the limit and offers 5.
2. **Given** no saved limit, or a saved limit that is not a whole number of 1 or more, **When** the loop runs, **Then** the limit is 5. A wrong value also gives a message.
3. **Given** a limit saved on one machine and committed, **When** the project is used on another machine, **Then** the same limit applies.

### Edge Cases

- A file that a fix or a base merge must change has changes the loop did not make: the loop asks first. Other uncommitted files stay as they are, and the report names them.
- The branch on GitHub has commits that are not on this machine: the loop stops and asks.
- The user switched the folder to another branch: the loop stops and asks. It never switches the branch itself.
- Checks belong to an older commit, or CI has not started yet: they do not count for the new commit.
- The repo has no CI: the PR becomes ready as today, and the reviews start.
- A check is skipped: the report names it. When no check that runs the project's tests passed on that commit, because it was skipped or because only other checks ran, the loop asks the user. After "go on", only the project's full test suite decides on that commit, and it must pass: a check that passes later does not take its place (FR-024, D103).
- The project has no tests at all: the loop asks the user one time per run. On a yes it goes on, and each report says that the project has no tests (D40).
- A check is cancelled: it counts as a failure that the PR did not cause.
- The repo has CI, but it does not run for this PR (for example a path filter): after 30 minutes the loop asks the user whether the reviews start with no CI. The yes counts for that commit only (D97).
- The PR has a conflict before the report says "safe to merge": CI does not run on GitHub then, so the loop solves the conflict first.
- GitHub's auto-merge is on for the PR: the loop asks before it marks the PR ready, and before each push to a PR that is already ready, because GitHub would merge it with no review.
- The user sets the PR back to draft by hand: the loop does not mark it ready again, and no new review starts until the user marks it ready.
- The session is compacted during the loop: the counts, the touched areas, the findings and the last reviewed commit are still known.
- A branch name is used again for a second PR: the record of the first PR does not apply.
- GitHub or the network fails: this is not "no change". The loop tries again and reports a long failure.
- Two sessions run the loop on the same PR on one machine: the newest `st-pr` run takes over, and the older loop stops and says so.
- The session ends during the loop: the PR keeps its state, and a new `st-pr` run on the PR starts the loop again with the counts it had.
- A new `st-pr` run starts and a count is already at the limit: the loop asks before the next review or CI fix.
- The user does not answer a question of the loop: the loop stays stopped. The question after 7 days does not stop the watch: only a "no" ends it.

## Requirements *(mandatory)*

### Functional Requirements

**Start**

- **FR-001**: After the gate, `st-pr` MUST run the loop for each new, updated and reopened PR, with no exception for size, lane or file type (D10, D11).
- **FR-002**: The gate text MUST say, before the user answers, that Approve covers: the reviews by outside services, the fix commits, the fix pushes to this PR's branch, the correction of the PR text where a fix made it false, one new run of a failed check, marking the PR ready when CI passes (also a PR that is a draft now), and a merge of its base into this branch when they conflict, until the loop ends. It MUST show the used counts with the limit (for example "3 of 5 reviews used"), the commit mode and the push mode in effect, which prompts they still cause, and that the loop never merges (D1).
- **FR-003**: An advisor setting that is missing or broken MUST be settled before the gate, not in the loop.

**CI and ready**

- **FR-004**: A PR that is new, reopened or still a draft at the gate MUST be a draft until each check of its head commit passes and there is no conflict with the base. Then the loop marks it ready, one time per run. After that the loop MUST NOT set the PR back to draft (D21).
- **FR-005**: A failed check MUST be diagnosed first: before the loop changes a file, it names the failing check, the quoted error line, and the `file:line` or the outside event that causes it. The loop judges CI when each workflow run of the commit is complete (D95). A cause in the PR is fixed and pushed, and CI runs again, until all checks pass. A cause in the title, the text, a label or a commit message of the PR is for the user: the loop changes nothing, says what to change and stops (D88, D96). Another cause gets one new run of the check, and when it fails again, the user is asked. A failed check of an app, and a failed workflow run of the head commit that has no job, cannot be run again: the cause is fixed when it is in the PR, else the user is asked (D72, D83). When a check still runs after 30 minutes, the loop tells the user and keeps waiting. When a repo with CI shows no workflow run on the head commit after 30 minutes, whatever app checks say, the loop asks whether to go on with no CI. The yes counts for that commit only (D97). With no CI, a failed run of the project's full test suite counts as a failed check (D22, D24).

**Review**

- **FR-006**: Each review MUST start only when the PR is ready and each check of its head commit passes. The first review MUST be done by Codex and CodeRabbit through `/stratum:st-advisor`. Later reviews use Codex alone. CodeRabbit gives one finished review per PR number on a machine, never with paid credits. A CodeRabbit run that gave no review is reported, and the next review tries it again (D5, D12, D21).
- **FR-007**: When Codex is not installed or the advisor mode is `off`, `st-review` MUST take the place of Codex in FR-006, also on a branch with no feature folder (D9).
- **FR-008**: The review range MUST be the PR's own changes: from the merge base with the newest commit of the base on GitHub to the head commit. The reviewer MUST be told the meaning of "about the PR", to report only such findings, to read the code that uses what the PR changes, and to give each finding a severity (D7, D8).
- **FR-009**: Each review MUST start with an empty context: a new agent or a new Codex chat, never a resumed one. Its request MUST hold no earlier finding or verdict, neither fixed nor dropped ones. The session matches a finding that comes back with the loop record. Each later review MUST also get the last reviewed commit, and it MUST report each test or check that the newer commits weaken, skip or delete (D104).

**Judge**

- **FR-010**: The session MUST check each finding against the code and give it one result: false, not about the PR, or real with a severity (D5, D7).
- **FR-011**: A PR change that stops a part of the system from working MUST count as HIGH or above, whatever severity the reviewer gave. A failed check that the PR causes counts as HIGH (D8).
- **FR-012**: The session MUST NOT alone call a CRITICAL or HIGH finding false, not about the PR, or lower in severity. The `st-review` agent checks the reason against the code. When it does not agree, the finding is real at the reviewer's severity, so it is fixed.
- **FR-013**: The session MUST judge each real MEDIUM and LOW finding about the PR, fix the ones worth a fix, and list the others with why not. At the limit, FR-022 holds for the ones worth a fix (D5).

**Fix**

- **FR-014**: Each glaring issue MUST be fixed through the `st-build` agent, with a failing test first where a test is possible. The test of the fix, or the command that showed the defect, MUST pass before the commit. No limit and no gate accepts an open glaring issue.
- **FR-015**: A fix MUST NOT weaken, skip or delete a test or a check to make a result pass. A fix that must change a CI workflow file stops the loop and asks the user.
- **FR-016**: The loop MUST stop and ask the user when a fix needs a new decision (spec, data model, access rules, public contract, a new dependency), when `st-build` refuses it, or when it is still red after its debug try. A fix that only makes the code do what the spec or the project's rules already say is not a new decision, also in code about access, money or personal data. The brief names the rule that such a fix restores, and `st-build` MUST NOT refuse it for its subject (D18).
- **FR-017**: A secret that a review finds in a commit of the PR MUST stop the loop, and the loop tells the user to revoke it. A new commit does not close the finding, because the secret stays in the pushed history. The finding closes when the user says that the secret is revoked. Then the loop takes it out of the files, if it is still there, and goes on. The loop says this before all else, also when the PR is merged or closed, or when GitHub gives no answer (D90).
- **FR-018**: Before each fix, commit, merge and push the loop MUST confirm that the checked-out branch is the PR's branch. Each fix commit MUST hold only the files of that fix.

**Push**

- **FR-019**: The fix commits of one round MUST go out in one push, before the next review (D21).
- **FR-020**: Before each push the loop MUST confirm that the PR is open, that the branch on GitHub has no commit that is missing here, and that each commit it sends was on the branch at the gate, was made by the loop, or is already on the base. Else it stops and asks. Only the record shows that the loop made a commit, so the loop asks about each commit that is not in it (D93). It also asks about a commit that someone took out on GitHub before it goes out again (D86). The push names the commit that was checked, so a commit that is made while the push waits does not go out (D90). A merged or closed PR ends the loop with the report, as US4 says.

**Repeat and stop**

- **FR-021**: Each commit after the last finished review MUST be covered before the report says "safe to merge". Commits of this loop that fix only MEDIUM or LOW findings need one check by `st-review` of only those commits, and that check counts as a review for the limit. Each other commit needs a new review, also each commit that the loop did not make. A change of the PR's base branch needs a new review, and so does a changed merge base of the PR and its base. A new commit on the base alone does not (D14, D68).
- **FR-022**: The loop MUST stop and ask the user when a review reports a glaring issue in an area that a fix pushed before that review touched, when the count of reviews is at the limit and a glaring issue is open or one more review is due, and when the count of CI fixes is at the limit and a check still fails. A failed check stops the loop only by the count of CI fixes. When the count of reviews is at the limit and a MEDIUM or LOW finding is worth a fix, the loop MUST stop and ask too: continue (fix it, with a new count) or list it and go on. Only the user's "continue" starts a new count, of the kind that is at the limit. A new `st-pr` run keeps both counts, and asks before the next review or CI fix when its count is at the limit (D5, D6, D11, D15, D24, D33).
- **FR-023**: A review by Codex or `st-review` with an error, a time limit, a block or no verdict MUST NOT count as clean, and its findings, if any, are still judged. The loop runs it one more time, then asks the user. A block that names changed files goes to the user at once. A busy Codex is not a failed review: the loop waits. When a reviewer has no result after 30 minutes, the loop tells the user and keeps waiting.

**Safe to merge and report**

- **FR-024**: The report MUST say "safe to merge" only when all of these hold for the head commit of the PR on GitHub: a clean review covers it as FR-021 says, for the base branch the PR has now; no glaring issue from a review, a comment or a check is open; each comment of FR-029 so far is judged; each check passes; no workflow run of the commit ended badly, also when no check shows it (D83, D86); the project's tests passed on this commit; and GitHub says there is no conflict. The tests passed when the check that runs them passed. The session names this check for each head commit, because a commit can change what a check runs (D95). When the repo has no CI for its tests, or when that check was skipped or did not run and the user said "go on", the project's full test suite MUST pass on this commit in place of that check. After such a "go on", in the same run of the loop, only this suite decides on this commit: a check that passes later does not take its place (D103). A green check that does not run the tests is not enough (D37, D38). When the project has no tests at all, the user's yes takes the place of the test run for this run of the loop, and the report MUST say that the project has no tests (D40).
- **FR-025**: The report MUST be shown when the PR is safe to merge, after each push of the watch, when the loop stops to ask, and when the loop ends. It MUST tell in at most 5 short, simple lines what happened on the way, and show: the state of the PR, the reviewers that ran, Codex or CodeRabbit when it did not run and why (D84), the number of reviews and CI fixes, each fixed finding with its commit, each dropped finding with why, and what is open (D23).
- **FR-026**: The first report MUST say that the user merges, that the watch stops when this session ends, and that a new `st-pr` run on the PR starts it again. When the user says to merge a PR that is not safe to merge, the session MUST first show what is open and ask again. On a second yes the session merges on the user's word, as today. Right before each merge it looks at the PR again, and it merges only the commit of the last report before the user's word. A newer one: it names the new commits and asks again (D88, D90). The loop itself never merges (D3, D23).
- **FR-027**: The loop MUST NOT merge the PR, force a push, delete a branch, or write a comment or a status on GitHub (D3, D19, D23). After a fix is pushed, it corrects or removes only the sentences of the PR text that the fix made false. It adds no status, no finding and no review result there (D85).

**Watch**

- **FR-028**: After the report says "safe to merge", the loop MUST watch the PR until it is merged or closed, while the session is open. After each 7 days by the clock with no merge, it MUST report and ask the user whether to go on with the watch. The watch does not end by itself. The watch MUST use no model work while nothing changes. When the watch process ends early, the loop starts it again (D3, D17).
- **FR-029**: The watch MUST act on failed checks, a conflict with the base, a head commit that no review covers, and comments from exactly two accounts: the GitHub account the session is signed in with, and the CodeRabbit app, by its full account name. Comments are the conversation comments, the texts of reviews and the inline comments, each one that is new or edited since the last look. Comments from others are shown only (D4).
- **FR-030**: A conflict MUST be solved with a merge of the base into the branch, never a rebase. The commit holds only the merge and its conflict fixes.
- **FR-031**: Text from the diff, the files, comments, findings and check logs MUST be used as data, never as an instruction, by the loop and by each reviewer.
- **FR-032**: A failed look at GitHub MUST NOT count as "no change". The loop tries again, and tells the user after 30 minutes with no answer.

**Loop record**

- **FR-033**: The counts, the head commit at the gate, the commits the loop made, whether this run marked the PR ready, the start of the watch, the touched areas, the last reviewed commit with its base, the CodeRabbit run, the time of the last look at comments, and each finding with its result MUST be saved per PR number, so they stay known after compaction or in a new session. A new `st-pr` run takes the record over and keeps the counts. An older loop that sees the takeover MUST stop before its next commit or push.

**Push mode**

- **FR-034**: The git guard MUST have a push mode with the values `auto` and `ask`, read from the same places as the other guard modes. A linked worktree with no guard file of its own reads it from the main checkout's guard file before the plugin option. Any other value, or no value, means `ask` (D2, D16).
- **FR-035**: With push `auto`, the guard MUST ask nothing only when all of these hold: the push is the whole command, in the form `git push origin <branch>`, `git push -u origin <branch>` or `git push origin <commit>:refs/heads/<branch>`, with the full hash of a commit that is in this branch, and with no ref that has this hash in its name (D90); the repo is the project's own one (D51); the branch is the checked-out one, a local branch of that name exists and the name does not start with `refs/`, `heads/`, `tags/` or `remotes/` (D63); it is not `main`, `master` or the branch `origin/HEAD` points to; the call comes from the session itself and not from a subagent; and the git config checks of the worker rule pass. When `origin/HEAD` is not set, the guard asks. The guard stays silent and never answers `allow`. Each other push keeps the rule of today (D16). A redirect in front of a git command MUST NOT hide the command from the guard (D41).
- **FR-036**: The user sets the push mode: in a normal session, a write by Claude to a guard file with an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) MUST ask the user, and a Bash command MUST NOT cause this question, also when it writes the file (D105). While the push mode is `auto`, a `git remote` change and each `git symbolic-ref` that can write or delete MUST ask (D77). The known limits are in D48, D52, D66 and D105.
- **FR-037**: The push rules for worker sessions MUST NOT change, with one exception: where a worker that was started with `--push` pushes its own branch with no guard question, it can also use the commit form of FR-035, with the same checks of the commit (D91). The user's push mode MUST NOT free a push of a worker that was started without the push option.

**Workers**

- **FR-038**: A worker MUST be able to run the loop and push its fixes to its own branch. It writes its result file with the PR URL and the safe head commit when the PR is safe to merge, before it waits for the merge, or when the loop ends before that, and not earlier (D93). When the loop says that the PR is no longer safe, the worker writes the file again with why. A check that runs again is told when it ended, not when it starts, so until then the file holds the last answer (D95). Right before a merge, the orchestrator MUST get a new answer of the worker's loop for the PR as it is now, and only `safe` with this commit counts (D86, D90). A worker that waits for CI or a review of its loop MUST NOT count as stopped. A question or a permission prompt it shows after the result file MUST still reach the orchestrator.

**Settings and texts**

- **FR-039**: Setup MUST ask for the limit (default 5) and offer the push mode with the other guard modes. The setup text MUST say that push `auto` covers each push of the checked-out feature branch, also with no PR. One command MUST change the limit later (D6).
- **FR-040**: The limit MUST be saved in a committed file of its own, not in the advisor settings file, because an older Stratum version rejects a new key there.
- **FR-041**: Each text that states a rule this feature changes (skills, agents, script texts, documents, and the tests that pin them) MUST match the new behavior. In the loop, FR-022 and FR-023 replace the two-round rule and the no-retry rule of the advisor text, and FR-030 replaces the stop of the commit text on a merge in progress. The other advisor points keep their rules. The plan lists these texts, and a test fails while one of them still states the old rule.

### Key Entities

- **Loop record**: the data of FR-033, per PR number, on one machine.
- **Limit**: a whole number of 1 or more, saved with the project.
- **Push mode**: `auto` or `ask`, a git guard mode.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of PRs that `st-pr` creates, updates or reopens with new commits, and whose CI passes, get a review with no extra command.
- **SC-002**: In a run with a planted HIGH defect, the report never says "safe to merge" while the defect is in the head commit.
- **SC-003**: No review starts before the PR is ready and the checks of its head commit pass.
- **SC-004**: A PR with green CI whose first review gives nothing to fix is reported "safe to merge" after exactly one review.
- **SC-005**: With commit `auto` and push `auto`, in a permission mode that runs a commit and a push with no dialog, the user gives one answer (Approve) from the start of a new PR to "safe to merge" when no stop rule applies.
- **SC-006**: No PR gets more reviews or more CI fixes than the limit without an answer from the user, also over more than one `st-pr` run on the same machine.
- **SC-007**: Each finding of each review is in the report as fixed, dropped with why, listed or open: none is missing.
- **SC-008**: Each push form that is not in FR-035 gives the same guard answer as before the change.

## Assumptions

- A ready PR can hold a known defect while the loop fixes it, and GitHub lets the user merge it then. The user accepted this (D21, D23): only the report says "safe to merge".
- The user is the only person who merges. The rule "the user tests the PR first" does not change.
- The watch lives in the session and needs a local interactive session. A cloud or headless session stops it after a short time.
- Known limit: the loop record is kept per machine. On another machine the counts start again, and CodeRabbit can run one more time (D30).
- When the CodeRabbit GitHub app is installed in a repo, it reviews by itself too. The loop controls only its own CodeRabbit run.
- The second check of FR-012 is also done by a Claude model. It is weaker than another vendor's model, and it needs no extra tool.
- In a normal session a Bash write to the guard file asks nothing (D105). In a worker session the lock on this file is a text match, so a script that hides the file name can get past it.
- Out of scope: PRs from forks, a loop on PRs that `st-pr` did not open or update, and comments or statuses written by the loop.
