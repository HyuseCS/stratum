# Contract: worker task text

A worker task text is the file that `st-worker.sh start --task <file>` and `st-worker.sh followup --task <file>` read. `start` copies it into `brief.md` under `## Task <id>` (`scripts/st-worker.sh:370-371`) and reads its `Owns:` block (`scripts/st-worker.sh:329`). This file holds what is the same for all workers. The round-1 texts are `specs/030-three-issue-run/workers/140.md` and `workers/153.md`. `workers/143.md` is written after the grill.

## Parse rules from the script

1. `owns()` starts at the first line of the file that holds the text `Owns:`. It takes every backtick span from that point to a blank line, a line that starts with `- [`, or the text `Test:`.
2. So the `Owns:` paragraph is one line, it is the first line in the file that holds `Owns:`, and a blank line follows it. No other line of the file holds the text `Owns:` or `Test:`. Write "Owns list" and "Test command" in every other place.
3. Each path is repo-relative, with no glob, and its folder is in the base commit (`scripts/st-worker.sh:335-337`). A path in the worker's new spec folder cannot be in the list: that folder is not in the base commit.
4. The first heading of the file gives the workspace words, cut at 30 characters (`scripts/st-worker.sh:395`).

## Start options

| Worker | id | Options | Branch | Worktree | Spec folder | Task text |
|---|---|---|---|---|---|---|
| #140 | `140` | `--issue 140 --issue-task` | `stratum-140_140` | `/home/hyuse/Desktop/stratum-140_140` | `specs/031-<short-name>/` | `workers/140.md` |
| #153 | `153` | `--issue 153` | `stratum-153` | `/home/hyuse/Desktop/stratum-153` | `specs/032-<short-name>/` | `workers/153.md` |
| #143 | `143` | `--issue 143` | `stratum-143` | `/home/hyuse/Desktop/stratum-143` | `specs/033-<short-name>/` | `workers/143.md` |

The branch `stratum-140` has the merged PR #154, so the #140 worker takes `--issue-task` and the branch `stratum-140_140`.

Each `start` also gets: `--test '<full test command>' --lane "/stratum:st-full" --roster specs/030-three-issue-run/roster.tsv --model opus --autonomous`.

Put the test command in single quotes in each `start` and `followup` call. It holds `$t` and `$f`: in double quotes the orchestrator's shell makes them empty, and the test then always exits 0. Check after each `start`: `grep -qF 'bash $t' <worktree>/brief.md`.

Full test command (the CI loop of `.github/workflows/ci.yml:26-36` in one line with no `(` or `)`, as `scripts/st-worker.sh:103` needs):

```text
f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f
```

## Round 1 form

Write the text in this order. `<id>`, `<n>` and `<NNN>` come from the table above.

```text
# <id> <issue words, 30 characters at most>

Worker for GitHub issue #<n>, run 030 of the Stratum repo.

Owns: `<path>` `<path>` ...

## Start

Task <id> is this whole run. The tasks in the tasks.md of your own spec folder are part of task <id>: build all of them, tick them, and commit them with their files. The brief line about tasks.md and .stratum/state.json means specs/030-three-issue-run/tasks.md and a hand edit of state.json. The Stratum hook writes state.json, and you never stage it.

Start /stratum:st-full with the Skill tool. Give it the "In scope" and "Out of scope" parts of this text as its args. When the lane starts /stratum:st-define, give it the same text as its description, never an empty one. With no description, Define works on the wrong feature (specs/009-design-lane).

Make your spec folder specs/<NNN>-<short-name>/, with <NNN> in place of the next free number. Use no other number and make no other folder in specs/.

## In scope

<numbered issue parts, with the triage facts and file:line cites. A decided design is written as decided.>

## Out of scope

<issue parts not built, each with its reason>

## Test command

<full test command>

The round ends when this command exits 0 and the work is committed.

## Gate answers

Ask the user nothing and wait for no one. In the Define grill, answer each question yourself with your Recommended answer and write it to decisions.md. At the spec gate, agree the spec. At each open decision of Plan and Inspect, take the Recommended option. OK the build. At the Close gate, do not push: go on to the result file.

A Recommended option never accepts a real HIGH or CRITICAL finding of your own reviews, also at a round limit: fix it. If the fix needs a file outside your Owns list, stop and name the file and the finding on the Open line of result.md.

## Rules

R1. Change only the files of your Owns list and the files of your own spec folder. When a part needs another file, change nothing in that file and do not ask: stop that part, name the file and the part on the Open line of result.md, and go on with the rest. The orchestrator decides who changes the file.
R2. Change no version: make no change to .claude-plugin/plugin.json.
R3. Do not push. Do not run /stratum:st-pr in this round.
R4. Use the spec folder specs/<NNN>-<short-name>/ only.
R5. Commit with the st-git agent, with exact paths only. Never stage .stratum/state.json, brief.md or result.md.
R6. Add no new file under scripts/, hooks/, skills/, agents/, procedures/ or statusline/.

## PR step

The PR step is a later round. The orchestrator starts it when the user is back. Do not push in this round.
```

The "Gate answers" part is D153: D146 with the grill, the spec gate and the Close gate added, and the PR gate moved to the PR round.

The #143 text: each "In scope" part comes from one decision line `(#143 item <n>)` of `decisions.md`, with its D number. Each item decided "no change" or "wait for data" is under "Out of scope" with its reason. A part that changes a file of an unmerged worker branch is not in the text: it waits in `tasks.md`.

## Later round forms

Each later round is a `followup` task file in `specs/030-three-issue-run/workers/`. Its first heading names the round. Its `Owns:` line is the first line with that text, as above. `followup` needs at least one path, and the folder of each new path must be on the worker branch (`scripts/st-worker.sh:518-525`). The rules R1 to R6 of round 1 stay in `brief.md` and still apply, except R3 in a PR round.

- Review fix round, `<id>-fix<n>.md`: `Owns:` with the files the fixes touch. Then one numbered item per real finding: the `file:line`, the defect, the fix. Then: "Test command: as in round 1. Do not push."
- PR round, `<id>-pr.md`, for the first PR only (#140): `Owns:` with the round-1 list. Then: "Run /stratum:st-pr main. At step 1.4, take the Recommended answer. At the gate, Approve. The push asks for one key: wait for it, the user gives it. The PR body says `Part of #<n>`, never `Closes #<n>`, unless every part of the issue is built."
- Main and PR round, `<id>-main-pr.md`, for each later PR (#153 after the #140 merge, #143 after the #153 merge, FR-014): `Owns:` with the round-1 list. Then: "Run git merge main. Fix a conflict only in a file of your Owns list or your spec folder. A conflict in another file: stop and ask, as R1 says. Run the test command and see exit 0. Commit. Then run /stratum:st-pr main as in the PR round: one push key from the user."
