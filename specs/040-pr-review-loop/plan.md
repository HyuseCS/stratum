# Implementation Plan: st-pr reviews each PR and fixes it until no glaring issue is left

**Branch**: `feat/185-st-pr-review-loop` | **Date**: 2026-12-24 | **Spec**: [spec.md](spec.md)

**Input**: `specs/040-pr-review-loop/spec.md`, `decisions.md` (D1 to D37)

## Summary

After the gate, `st-pr` opens a draft PR as today. Then a new script, `scripts/st-pr-loop.sh`, keeps a record per PR and answers one question, "what is next?". A new text, `skills/st-pr/loop.md`, says how to do each step: fix CI, mark ready, review, judge, fix, push, watch. The git guard learns a push mode for a normal session, and a write to a guard file asks the user. Workers can run the loop and wait in it.

The size: 1 new script, 1 new skill text, 4 changed code files (`hooks/st-git-guard.py`, `hooks/st-approve.py`, `scripts/st-advisor.sh`, `scripts/st-worker.sh`), 1 plugin option, 1 new committed settings file, and the texts of contract C6.

## Technical Context

**Language/Version**: Bash, Python 3 (stdlib only; 3.14.10 here), Markdown, LikeC4.

**Primary Dependencies**: `git` 2.98.0, `gh` 2.108.0, `jq`, optional `codex` and `coderabbit` (1.20261221.1 here). None is new. `likec4` 1.60.0 through `npx` only rebuilds `docs/harness/README.md`.

**Storage**: `<main checkout>/.stratum/advisor/pr/<n>.json` (git-ignored) and `.stratum/review-limit` (committed). See [data-model.md](data-model.md).

**Testing**: two new test files for the script, one new file for the text pins, new cases in `tests/test_git_guard.py`, `tests/test_approve_hook.py`, `tests/test_advisor.sh` and `tests/test_st_worker.sh`. Fakes stand in for `gh`, `sleep`, `codex` and `herdr`. The live checks are in [quickstart.md](quickstart.md).

**Target Platform**: Linux and macOS shells that run Claude Code, on the PC and the laptop.

**Project Type**: Claude Code plugin (hooks, scripts, skills, agents).

**Performance Goals**: no model work while the watch waits. A look each 20 s (waiting) or 60 s (safe). A look reads only what the row it is at needs: 1 GitHub request while a review runs, 8 while CI runs, 12 when the PR is safe (research.md R2).

**Constraints**: the guard never answers `allow`. The push rules of workers do not change. The loop script writes to GitHub only with `gh pr ready` and `gh run rerun`.

**Scale/Scope**: 41 FRs. No NEEDS CLARIFICATION is left (research.md R1 to R12).

## Constitution Check

The project has no `.stratum/constitution.md` and no `apps/*/ORDINANCE.md`, so no rule file can be broken. The spec has no `Program:` line. The lessons in `.stratum/lessons.md` were used: L2, L3, L10, L17, L21 to L24, L26 to L29, L31, L38 to L40. Result before and after the design: pass.

## Security notes

- **S1. Push mode (T004, T011)**: security code. Each condition of FR-035 has its own row in contract C2.2, and the review of T011 takes each condition out one time and sees its row go red. A worker session leaves the new rule at once. The guard answers nothing or asks, never `allow`.
- **S2. Guard file (T005, T012)**: a write by Claude asks in a normal session. Known limits, both named in the spec or in research R8 and R9: the match reads text, so a hidden file name gets past it, and a plugin option in the user's own `~/.claude/settings.json` is not a guard file.
- **S3. Text from outside (T002, T009, T015)**: comments, findings and check logs come from other people. They go into the script as a JSON file, come out as JSON strings, and no command line holds them (PL33). The prompts say that they are data (C3, C4).
- **S4. Who may ask for a change (T003, T010)**: only the signed-in account and `coderabbitai[bot]` with type `Bot`. All else is shown only (PW11).
- **S5. Outside services (T006, T013, T016)**: the loop sends the PR's diff and the brief to OpenAI at each review, and the diff to CodeRabbit one time. The gate says so before the answer (LT38), and README names it (LT70), as lesson 1 asks. No paid credits (LT46).
- **S6. GitHub writes (T009, T010)**: PL31 checks the log of the fake `gh` over a whole file: no merge, no comment, no status, no delete.
- **S7. Secrets (T009, T015)**: a secret in a commit stops the loop until the user says that it is revoked (PL15). The brief and the record must not quote a secret value: Codex is told this today, and LT17 says it for the session.
- **S8. Workers (T007, T014, T017)**: the marker file can only stop a `stopped` or `stalled` report. It approves nothing. A worker's push still asks when it has no `--push`.
- **S9. Settings (T011, T018)**: the new option `push` has the default `ask`, so an update changes nothing for a user who sets nothing.

## Project Structure

### Documentation (this feature)

```text
specs/040-pr-review-loop/
├── spec.md, decisions.md
├── plan.md              this file
├── research.md          R1 to R12
├── data-model.md        record, finding, limit, push mode, marker
├── contracts/
│   ├── pr-loop-cli.md   C1: commands, next, wait, cases PL and PW
│   ├── push-guard.md    C2: rows NG and GF
│   ├── advisor-worker.md C3 to C5: prompt, brief, workers, cases AB and SH
│   └── texts.md         C6: each text and its pins, LT rows
├── quickstart.md        tests per part, live checks
└── tasks.md
```

### Source Code (repository root)

```text
scripts/st-pr-loop.sh            NEW  record, next, wait, limit
scripts/st-advisor.sh            review <base> --brief <file>
scripts/st-worker.sh             marker in wait and watch, brief texts
hooks/st-git-guard.py            push mode, own-branch push, git remote
hooks/st-approve.py              ask on a guard file write
.claude-plugin/plugin.json       userConfig push
skills/st-pr/loop.md             NEW  how to do each step
skills/st-pr/SKILL.md            steps 5 to 7
skills/st-advisor/SKILL.md, skills/st-build/advisor.md, skills/st/commit.md
skills/st-worker/SKILL.md, skills/st-init/SKILL.md, skills/st-model/SKILL.md
skills/st-status/SKILL.md, skills/st/SKILL.md
agents/st-review.md, agents/st-build.md, agents/st-monitor.md
specs/022-worker-monitors/contracts/monitor-agent.md   copy of st-monitor.md
README.md, DESIGN.md, docs/commands.md, docs/workflow-architecture.svg
docs/harness/                    model, README, atlas
tests/test_pr_loop.sh, tests/test_pr_watch.sh, tests/pr-loop-fakes.bash   NEW
tests/test_pr_loop_rules.sh      NEW  text pins
tests/ (changed) test_git_guard.py, test_approve_hook.py, test_advisor.sh,
  test_st_worker.sh, test_pr_skill.sh, test_pin_unique.sh, test_worker_rules.sh,
  test_advisor_config.sh, test_upstream_text_yaml.py
```

**Structure Decision**: the work is split by file, not by story, because D20 asks for many agents at the same time and most stories meet in `scripts/st-pr-loop.sh`. Each phase in tasks.md is a wave. Each task keeps the label of the story it serves most.

## Design in short

1. **`next` is the one decision function.** It reads the record, git and GitHub, and prints the first step that fits (contract C1, 23 rows). The session does this step and runs `next` again. So a compacted session needs no memory, and "safe to merge" cannot be said while a row before it fits.
2. **The record is the only state.** A new run takes it over with its counts. An older loop gets `end taken over` at its next command, and it runs a command before each commit and each push.
3. **`wait` is `next` in a loop**, in the background. It is the CI wait, the review timer and the watch.
4. **The script computes, it does not believe.** It works out which commits are light, which commits it made, whether a check passed on this head, and which count goes up. It refuses to drop a CRITICAL or HIGH with no answer of `st-review`.
5. **Codex and CodeRabbit run through `/stratum:st-advisor`** in a new Loop form. The forms of today stay byte for byte.
6. **A skipped test check (D37, FR-024).** The loop asks. After "go on", the full test suite runs on the machine and must pass on that commit, then the loop goes on. The answer alone passes nothing (PL29b, PL29c, PW4b, PW4c).
7. **The "same area" stop (D6).** Each review has a number. A finding holds the number of the review that reported it last, and an area holds the number at its first fix. So a finding that comes back is asked about like a new one, whether it has its old id or a new one (PL22a to PL22j).

Known limit of 7: the script compares the area text word for word. The session must name the same place in the same way, so `record` prints `area touched`, and LT16 tells it to read the touched areas first.

## Texts that change (FR-041)

The new text and its pins are in contract C6. This table has the place now and the test that holds the old text.

| File and line now | What is old | Pinned today by | New rows |
|-------------------|-------------|-----------------|----------|
| skills/st-pr/SKILL.md:3 | "ready when CI passes" is the end | none | LT36 |
| skills/st-pr/SKILL.md:75-82 | the gate names only the body and the warnings | none | LT37 to LT39 |
| skills/st-pr/SKILL.md:93-95 | reopen and update keep the draft state | none | LT40 |
| skills/st-pr/SKILL.md:96-118 | checks are only reported, "Do not fix code here" | `test_pr_skill.sh` rows named in C6.2 | LT41, LT1 to LT35, LT79 to LT81 |
| skills/st-pr/SKILL.md:120-129 | the report, "Never merge the PR" | `test_on_demand.sh:381-383` | LT41, LT42 |
| skills/st-advisor/SKILL.md:17-25 | no Codex means no CodeRabbit; the base from `baseRefOid` | `test_on_demand.sh:411-467` | LT43 to LT46 (added, old form stays) |
| skills/st-build/advisor.md:35, 40 | two rounds, no retry | `test_advisor_rules.sh` A4, A29 | LT47 |
| skills/st/commit.md:9 | stop on a merge in progress | none found | LT48 |
| agents/st-review.md:13-24, 57 | a story and a spec are needed; other files are notes | `test_on_demand.sh:133-139` | LT49, LT50 |
| agents/st-build.md:70-73 | refuses a brief for its subject | `test_on_demand.sh:211-217` | LT51 |
| skills/st-worker/SKILL.md:15, 38, 57 | the result file comes right after `st-pr` | `test_on_demand.sh:384-404`, `test_worker_rules.sh` K16 | LT52 to LT56 |
| agents/st-monitor.md:48 and its copy in 022 | the gate list has no loop question | `test_worker_rules.sh` M4, D1 | LT57 |
| scripts/st-worker.sh:442, 445-446 | one push only; result at the end | `test_st_worker.sh:286` | SH8 |
| skills/st-init/SKILL.md:19, 86-87, 90-91 | eight keys, no limit | `test_on_demand.sh:332-352`, `test_advisor_config.sh`, `test_model_files.sh` | LT58 to LT60 |
| skills/st-model/SKILL.md:3, 24, end | two targets | `test_advisor_config.sh` K1 to K3, `test_upstream_text_yaml.py` | LT61 |
| skills/st-status/SKILL.md:19-20 | eight keys | none for the list | LT62 |
| skills/st/SKILL.md:96-99 | Approve is one push; the merge word | `test_on_demand.sh:374-380, 405-406` | LT63, LT64 |
| README.md:51, 74, 90, 151, 218, 221, 237-242, 276-279 | see C6.6 | `test_worker_rules.sh` PU1 (line 242) | LT65 to LT73 |
| DESIGN.md:101, 140, 212-213, 258-264 | see C6.6 | `test_local_files.sh` for the table | LT74 to LT76 |
| docs/commands.md:16, 24, 30 | see C6.6 | `test_advisor_config.sh` D2 (line 24) | LT77 |
| docs/workflow-architecture.svg:157-163 | "Check CI if configured" | none | LT78 |
| .claude-plugin/plugin.json `userConfig` | eight options | none for the list | NG15 and `claude plugin validate` |
| hooks/st-approve.py, orchestrator rule | a guard file write is silent | `test_approve_hook.py` `test_orchestrator_guard_file_write_is_silent` | GF1 to GF7 |
| docs/harness/model/*.c4, README.md, atlas | see C6.7 | `test_harness_model.sh`, C4A, C4B | T020 |

"None found" means: a grep of `tests/` for the file name gave no row on that line.

## Rules for builders

- Smallest change. No comment that explains the code. A known shortcut gets `ponytail: <limit>, <when to upgrade>`.
- The contracts are fixed. A builder who cannot meet one stops and says so, and changes no contract (L2). T017 changes the 022 contract, because a test wants it equal to the agent file.
- The tests of hooks and scripts drop each `GIT_` variable and each `CLAUDE_PLUGIN_OPTION_` variable of the caller (L29).
- A test row that skips its case prints `SKIP`, never `ok` (L28).
- A red test is committed alone and merged before its build starts (tasks.md, "Commits" and "Worktrees").
- A test name of `tests/test_git_guard.py` or `tests/test_approve_hook.py` holds its row ID.
- Never run the full suite, Codex or CodeRabbit from a task, except T022.

## Complexity Tracking

No rule is broken. One new script and one new text file are the only new product files besides the settings file.
