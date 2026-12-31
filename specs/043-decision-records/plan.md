# Implementation Plan: records of the user's decisions

**Branch**: `stratum-198` | **Date**: 2026-12-31 | **Spec**: [spec.md](spec.md)

## Summary

The main session writes one private record for each answer to a recommendation. A small Python script writes the records, counts them and tells the session if it may ask "why". The start text sends the session to a rule file with the details. A hook that exists already lets the main session run exactly this one command and read exactly this one rule file with no permission question. It refuses the command for workers and subagents. The list of floor stops gets four more words.

## Technical Context

**Language**: Python 3 standard library, Bash, Markdown skills. No new dependency.
**Storage**: JSON lines and one JSON file in `~/.claude/stratum`, outside each project. See `data-model.md`.
**Tests**: `python3 tests/<name>.py`, `bash tests/<name>.sh`. shellcheck through `uvx --from shellcheck-py==0.11.0.1 shellcheck`.
**Platform**: Claude Code 2.1.358 on Linux, one account for each person. The script uses only POSIX calls.
**Limits**: the start sentence is in the first 2,000 characters of the start text. No version bump, no change of the CI file, no new plugin option, no new hook registration.
**Scale**: some thousand records for each person. The script reads the record files only when a limit can decide in `add`, and at each `reason` and `setting`.

## Constitution Check

The project has no constitution and no app ordinance. The spec has no program. The limits come from D1 to D38 in `decisions.md`. No decision is open. The check after the design gives the same result.

## Parts

1. **The script**, `scripts/st-decisions.py`: `add`, `reason`, `setting`. Contract: `contracts/decisions-script.md`.
2. **The hook**, `hooks/st-approve.py`: allows the exact record call and the read of the rule file (part 4) in the main session, refuses the call for a worker and a subagent. Contract: `contracts/record-hook.md`.
3. **The start sentence**, `hooks/st-session-start.sh`. Contract: `contracts/texts.md`, T1.
4. **The rule file**, `skills/st/record.md`, and one sentence each in the skills for the grill, the design, the handoff and the spec, and three in the worker skill. T2, T3.
5. **The setting**, target `why` of `/stratum:st-model`. T4.
6. **Codex**: the prompt and the read list name the folder as not allowed. T5.
7. **The floor stops**: the same sentence in `skills/st/SKILL.md` and `README.md`. T6.
8. **Docs**: README, DESIGN and the harness docs. T7.
9. **The live check**, `specs/043-decision-records/live.py`. Contract: `contracts/live-check.md`.

## Rules for the builders

- Add no comment that tells what the code or the change does. No code in this plan has one.
- Each text of `contracts/texts.md` goes in word for word. A text that must change goes back to the orchestrator first, because tests pin it.
- The smallest change that makes the tests green. No option, helper file or setting that the contracts do not name.
- Test data is invented. A test that runs the script sets its own `HOME` and `CLAUDE_CONFIG_DIR`. The approve hook writes nothing in the home folder, so its tests keep their present environment.

## Files

| Change | Files |
|---|---|
| New | `scripts/st-decisions.py`, `skills/st/record.md`, `tests/test_decisions.py`, `tests/test_decision_rules.sh`, `specs/043-decision-records/live.py` |
| Code | `hooks/st-approve.py`, `hooks/st-session-start.sh`, `scripts/st-advisor.sh` (one prompt line) |
| Skills | `skills/st/SKILL.md`, `skills/st-grill/SKILL.md`, `skills/st-design/SKILL.md`, `skills/st-handoff/SKILL.md`, `skills/st-define/SKILL.md`, `skills/st-worker/SKILL.md`, `skills/st-init/SKILL.md`, `skills/st-model/SKILL.md`, `skills/st-build/advisor.md` |
| Docs | `README.md`, `DESIGN.md`, `docs/commands.md`, `docs/harness/model/scripts.c4`, `data.c4`, `hooks.c4`, `skills-core.c4`, `skills-tools.c4`, `docs/harness/atlas/data.mjs`, the generated `docs/harness/README.md`, `atlas.html` and `SYSTEM.md`, and one sentence in `specs/037-goal-loop-batch3/contracts/interfaces.md` |
| Tests | `tests/test_approve_hook.py`, `test_session_hooks.sh`, `test_advisor.sh`, `test_advisor_rules.sh`, `test_advisor_config.sh`, `test_upstream_text_yaml.py`, `test_pr_loop_rules.sh`, `test_pin_unique.sh` |

No change: `hooks/commands.json` (the matcher has Bash and Read already), `hooks/st-phase.py`, `.claude-plugin/plugin.json` (D15), `.github/workflows/ci.yml` (it finds new tests by their name).

## Security note

The feature touches a permission rule, personal data and the text for an outside service.

| Part | Risk | What holds it | Check |
|---|---|---|---|
| The hook allows a command with no question (T002, T010) | A second command, a redirect or another script gets in with it | A full match of the whole text, values only as `\w+` or in single quotes, the real path of this plugin's script, only three keys in the tool input. The user's own deny and ask rules still win | RH1 to RH5, RH9, RH10, SC-006 live |
| The hook allows a Read outside the project with no question (T002, T010) | Another file is read with it | Only the main session, only when the real path is `skills/st/record.md` of this plugin. That file is public text and holds no data of the user | RH11 to RH13, L18 |
| The allow stands before the lock on the grant file names | A record call that also writes such a file | A full match has no redirect, and the script writes only in its folder. Each other form meets the lock as today. The new lines never raise, so odd input still reaches the locks | RH2, RH4, RH14 |
| A worker or a subagent writes records in the user's name (T002, T010) | False records, which a later phase would learn from | The hook refuses it. This is a check of the text: a path that is put together at run time gets past it, as with the other locks of this file | RH6 to RH8 |
| The records are personal (T001, T009) | Another account reads them, or git takes them | Folder 0700, files 0600, a `.gitignore` with `*`. A folder whose `.gitignore` is another one is a fault | DS21, DS22 |
| The reason holds a name or a secret (T004, T012) | It lands in a public project | Rules in `record.md` and five skills. No script checks this: the session follows the text. A secret value becomes `<redacted>` by the same text rule | DT6, DT7, DT9 to DT13, SC-003 live |
| Codex is an outside service (T006, T014) | It reads the folder | The prompt and the read list forbid it. Codex can still read what its sandbox can read: this is a rule, no wall | `test_advisor.sh`, A19 |
| A test or a live check changes the real records (T001, T008) | Lost or false data | Own `HOME` for each run of the script, a first session that proves it in the live check, and a picture of the real folder before and after | DS24, L17, quickstart step 3 |
| The place of the folder (T009) | A project points the folder into itself | The script has no variable or flag for the place (research.md R5). A home folder that is kept in git does not take the records | DS22, DS24, RH3 |
| The floor stops (T004, T015) | A run goes on where the user must decide | Four more words, fixed in the text. No script reads them, as with the present floor stops | FS1 to FS3 |

Not covered: the words of the user also stay in the transcript of Claude Code. The text of the command is in the process list while it runs (spec, Assumptions).

## Requirements that no test can prove

FR-001, FR-003, FR-004, FR-006, FR-010, FR-011 and FR-020 tell the session what to do. A text test shows only that the rule is there. The live cases L1 to L15 show that a session follows it in the cases that they run. These have no live case: `relay` and `unsure`, one message with several answers, a gate at the end of a reply, and a secret value. The issue measures missed answers after one month (A8).

## Validate

Date: 2026-12-31. Verdict: PASS

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none |
| 2. Test coverage per requirement | PASS | none open. F3, F5, F8 closed |
| 3. Breaking changes | PASS | none open. F1 closed |
| 4. Security and privacy | PASS | none open. F2, F4, F6 closed |

Closed on 2026-12-31, checked again on a trial build of the fixed contracts in a scratch folder:

F1. contracts/texts.md, T7, the row of `model/hooks.c4`. The second relation line of `st-approve-py` -> LT88, LT90, the summaries, the links and `likec4 validate` are green.
F2. contracts/record-hook.md, "The match". `record_call` never raises -> RH14 is green, and red without `except ValueError` and without the text check.
F3. contracts/decisions-script.md, DS11. The four new broken lines -> each kind alone and all together are skipped. Red without the offset check.
F4. contracts/texts.md, T2. The search for a lost id -> only the last records of this repo, with the exception in FR-007.
F5. contracts/record-hook.md, "Negative controls" -> each of the 14 controls of that day makes exactly the rows of its line red.
F6. contracts/record-hook.md, "The order in `main()`". The monitor with no `agent_id` -> the calls are refused, and the read keeps the monitor's deny.
F8. tasks.md, T016. shellcheck of the test files -> it is in its `Test:` line, and it is clean on the trial files.
