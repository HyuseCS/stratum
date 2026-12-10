# Data model: Three-issue run

This feature changes no code. Its data are files and states of the run.

## Worker task text

- File: `specs/030-three-issue-run/workers/<id>.md`. Form: `contracts/worker-task-text.md`.
- Fields: heading, `Owns:` line, Start, In scope, Out of scope, Test command, Gate answers, Rules R1 to R6, PR step.
- Rules: exactly one line holds `Owns:`. Each path is repo-relative, has no glob, and its folder is in the base commit. Check: `check text`.

## Owns list

- The paths that `check owns <task file>` prints.
- Rules: no path is in the lists of two workers that run at the same time (`check disjoint`). A path joins a list only by a `followup` round, and only when no running worker owns it.

## Roster

- File: `specs/030-three-issue-run/roster.tsv`. One line per worker: `worker-<id>`, `local`, branch, task id, split by TAB (`scripts/st-worker.sh:114-120`).
- Lines: `worker-140	local	stratum-140_140	140`, `worker-153	local	stratum-153	153`, `worker-143	local	stratum-143	143`.

## Task list line

- File: `specs/030-three-issue-run/tasks.md`.
- Form: `- [ ] T### [P?] [Story?] What. Owner: <owner>. State: <state>. Test: <cmd>.`
- Owner: `orchestrator`, `user`, `worker-140`, `worker-153` or `worker-143`.
- State, one of:
  - `todo`
  - `running` (with the phase of the worker when known, for example `running, Plan`)
  - `waits for <task id or event>`
  - `waits for the user`
  - `blocked: <reason>`
  - `done <YYYY-MM-DD>` (the box is `[x]`)
  - `dropped: <reason>`

## Worker event

A closed list. The orchestrator updates the task list in the same turn as each one (FR-010):

1. started (`start` exit 0)
2. first doc commit seen (FR-018 probe)
3. lane phase changed (Define, Plan, Inspect, Build, Close)
4. monitor report `needs you`, and the answer to it
5. finished (`result.md` read)
6. review round done (count, real findings, open HIGH or CRITICAL)
7. follow-up round sent
8. PR open
9. ready to test
10. merged
11. stopped or gone

## State flow of one worker

`todo` → `running` → `finished` → review round 1 → fix round → review round 2 → `ready to push` → (user back) PR round → `ready to test` → merged → closed. For #153 and #143 the PR round is one main and PR round, after the merge of the PR before it. A `blocked` state can come at any point and goes to "Needs the user".

## Decision record

- File: `specs/030-three-issue-run/decisions.md`.
- A #143 decision line: `- D<n> (#143 item <k>) (<YYYY-MM-DD>): <change | no change | wait for data>: <decision>. Your words: "<quote>". Rejected: <other>.` One line per item k from 1 to 8. Check: `check decisions`.
