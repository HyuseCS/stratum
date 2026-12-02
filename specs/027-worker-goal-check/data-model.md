# Data Model: Worker goal check that can end

No stored data changes. Two texts change. The exact texts are in [contracts/goal-prompt.md](contracts/goal-prompt.md).

## Goal prompt

- Made by: `goalp <branch>` in `scripts/st-worker.sh`, from `$test` and the branch.
- Sent by: `start`, `goal`, `followup` (with `herdr agent prompt`). `resend` presses Enter on the prompt that is already in the input box.
- Fields: test command (one line, no `(` or `)`, checked before `goalp`), branch name.
- Rules:
  - One line. Starts with `/goal `.
  - At most 4000 characters. Over the limit: `The /goal prompt is over 4000 characters.`, exit 1. `start` makes no herdr call before the refusal. `goal` and `followup` first read the worker's tab list (`find_worker`), then refuse before any prompt is sent or brief is written.
  - The same text for the same branch and test command, in every command and every round.
  - Parts: the condition (four facts), the newest-round rule, the start step (labelled as not part of the condition).

## Round

- Made by: `followup`. It writes `## Round <n>`, a blank line, the round header, a blank line, the task file, a blank line, then the old `brief.md`.
- `<n>` = number of `result-round*.md` files + 2. Round 1 is the `start` brief, which starts with `# Brief: <name>` and has no `## Round` line.
- Newest round: from the first line of `brief.md` to the next line that starts with `## Round ` or `# Brief:`, else to the end of the file.
- State: the newest round is open until its tasks are done or named on the Open line of `result.md` as given to the orchestrator by `brief.md`. Earlier rounds are closed.
