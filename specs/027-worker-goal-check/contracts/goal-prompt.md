# Contract: worker goal prompt and round header

`<test>` is the `--test` value. `<branch>` is the worker's branch. Both texts are one line.

## Goal prompt

Sent by `start`, `goal` and `followup` of `scripts/st-worker.sh`. `resend` sends the prompt that is already typed in the input box:

```text
/goal Condition, judged only on what this conversation shows after this /goal was set: `<test>` exits 0, the change is committed on branch <branch>, result.md is written, and each task of the newest round of brief.md is done or is named on the Open line of result.md as given to the orchestrator by brief.md. The newest round runs from the first line of brief.md to the next line that starts with `## Round ` or `# Brief:`, or to the end of the file; tasks of earlier rounds do not count. Start step, not part of the condition: read brief.md in this folder first and follow it.
```

The backticks around `<test>`, `## Round ` and `# Brief:` are part of the text. In the shell string of `goalp` they are written as `` \` ``.

Length: 563 characters plus the length of `<test>` and `<branch>`. Over 4000: `The /goal prompt is over 4000 characters.`, exit 1 (unchanged). `start` makes no herdr call before the refusal. `goal` and `followup` first read the worker's tab list (`find_worker`), then refuse before any prompt is sent or brief is written.

Replaces:

```text
/goal `<test>` exits 0, the change is committed on branch <branch>, and result.md is written; read brief.md in this folder first and follow it
```

## Round header

Line 3 of `brief.md` after `followup` round `<n>` (line 1 is `## Round <n>`, line 2 is blank):

```text
Round <n>: do this task now. The tasks of earlier rounds below are closed and are not part of this round. The facts, team rules and result format below still apply. Write result.md again when done.
```

Replaces:

```text
Round <n>: do this task now. The rest of this brief still applies. Write result.md again when done.
```

## Hand-back sentence (skills/st-worker/SKILL.md step 2)

One sentence, added right after the sentence that ends `then write the result file with the PR URL on the Open line."`:

```text
Write each task the worker must not do (for example an operator check) in its task text as "<task id> is given to the orchestrator: do not run it, and name it on the Open line of result.md."
```

It uses the goal's words, "given to the orchestrator" and "name it on the Open line of result.md", so the brief and the goal match.

## Unchanged

- The headless goal (`HP` in `headless`).
- The brief's `## When done` part and the four `result.md` lines (`Built:`, `Tests:`, `Commit:`, `Open:`).
- The `round\t<name>\t<n>` output line of `followup`.
