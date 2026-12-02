# Research: Worker goal check that can end

## Sources

- Claude Code docs, "Keep Claude working toward a goal" (https://code.claude.com/docs/en/goal.md), read 2026-12-02. Installed Claude Code: 2.1.332.
- `scripts/st-worker.sh` on branch `stratum-129`.
- `tests/test_st_worker.sh` on branch `stratum-129`, baseline run green (1027 ok, about 90 s).
- The evidence in [spec.md](spec.md) (worker `parafibr-prod-2841`).

## Decisions

### R0.1 What the goal check can see

- Decision: write the condition only from facts that tool calls and their output show: the test run, the commit, the `result.md` write, and the `brief.md` read.
- Rationale: the docs say the check "doesn't run commands or read files independently" and "judges your condition against what Claude has surfaced in the conversation". It gets "the condition and the conversation so far". A goal set with `followup` lands in the same session, so round 1's tool output is still in the conversation in round 2. That explains the evidence: rounds 3 to 5 judged round 1's task list.
- Alternatives considered: a goal written per round by `followup` with the task ids in it (rejected by the user in the spec), a `--leave-open` id list on `start` (rejected by the user).

### R0.2 Where the start step goes

- Decision: put "read brief.md in this folder first and follow it" last, after the label "Start step, not part of the condition:".
- Rationale: "Setting a goal starts a turn immediately, with the condition itself as the directive." The worker still reads the start step in that first directive. The label tells the check that "follow it" is not a fact to judge (FR-002).
- Alternatives considered: drop the start step (the worker would not know to read the brief), keep it as today (the check judges "follow it" as "do every task in the brief").

### R0.3 How the newest round is named

- Decision: the goal defines the newest round by the file layout: from the first line of `brief.md` to the next line that starts with `## Round ` or `# Brief:`, else to the end of the file.
- Rationale: `followup` puts `## Round <n>` on top and keeps the old brief below it. The round 1 brief starts with `# Brief: <name>`. So one rule covers round 1 (whole file) and every later round, with no round number in the goal (FR-005: same text for the same branch and test command).
- Alternatives considered: a round number in the goal (the goal text would change per round and `goal` has no round number to send).

### R0.4 Evidence from earlier rounds

- Decision: the condition is "judged only on what this conversation shows after this /goal was set".
- Rationale: in round 2 the conversation already holds round 1's test exit 0, commit and `result.md` write. Without this clause the check can say met before the round 2 task is done (SC-003).
- Alternatives considered: none smaller. A round number would break FR-005.

### R0.5 Round header

- Decision: `Round <n>: do this task now. The tasks of earlier rounds below are closed and are not part of this round. The facts, team rules and result format below still apply. Write result.md again when done.`
- Rationale: FR-004. The header is the first thing the worker reads in a later round. It names what still applies (CHK007).
- Alternatives considered: no header text change (the old "The rest of this brief still applies" tells the worker that round 1's tasks apply again).

### R0.6 Length

- Decision: keep the existing 4000-character refusal. Add a test at exactly 4000 (starts) and 4001 (refused).
- Rationale: the new fixed part is 563 characters (measured with `${#P}` on the new text). The old one was 128. The edge tests fail on the old text, so they can fail first.
- Alternatives considered: no new test (the old P6 check of a 4100-character test command passes on both texts, so it proves nothing about the new text).

## Risks

- R1: the check sees the newest round's task list and the hand-back words only through the worker's `brief.md` read in the conversation. After a context compaction that read may be gone (the evidence holds the reason "The transcript does not show that brief.md was read"). Then the check must trust the Open line. The live run in [quickstart.md](quickstart.md) judges it. If the live run fails on this, the next step is a new spec choice (for example, the worker quotes the brief words on the Open line), not a silent change.
- R3: the live run covers less than real briefs. Its hand-back uses the words the new SKILL.md sentence asks for ("<task id> is given to the orchestrator"). A brief that says only "do not run T049", as an orchestrator that does not follow the skill may write, is not proven. Its round 1 newest round is the whole brief, Roster table included, and the quickstart roster has a teammate row so the check sees a Task column with another task. A real brief with a long task list is not proven either.
- R4: known limit, accepted, no code. A task file line that starts with `## Round ` or `# Brief:` ends the newest round early, so the check can miss tasks below that line.
- R2: the 9 blocked-turn cap in the evidence is not in the docs. The docs say the loop stops after "no tool use for several turns in a row". The quickstart checks for the stop warning, whatever its count.
