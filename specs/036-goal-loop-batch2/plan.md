# Implementation Plan: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Branch**: `stratum-160` | **Date**: 2026-12-15 | **Spec**: [spec.md](spec.md) | **Decisions**: [decisions.md](decisions.md) G1 to G18

## Summary

Four small parts, each test first:

1. S-P3 (US1): `st-worker.sh wait` prints a `progress` digest at its bound, keeps a stall count beside the monitor's beat file, and ends with `state stalled` (exit 8) or `state budget` (exit 9, `--deadline`). The monitor maps them to two new ends; the orchestrator shows the user and never stops the worker.
2. S-P7 (US2): `st-goal-check.sh review-goal` prints a `/goal` line; `review` prints `REVIEW PASS <run> <sha>` only when the newest `st-advisor.sh review` record matches the current `base..HEAD` diff and has no open HIGH or CRITICAL. `st-build` gets a short "Review-fix goal" section.
3. Owns fix (US3): `owns()` starts the list only on a line that starts with `Owns:`.
4. Scratch rule (US4): the git guard lifts an `ask` for local git in the session's own scratchpad repo. Every deny stays.

Exact strings: [contracts/interfaces.md](contracts/interfaces.md). Files and rules: [data-model.md](data-model.md). Readings of the decisions: [research.md](research.md).

## Technical Context

**Language/Version**: bash 5 (`scripts/`), Python 3 stdlib (`hooks/st-git-guard.py`), git 2.56.1 (checked).

**Primary Dependencies**: herdr (stubbed in tests), jq, git. No new dependency.

**Storage**: files only. `<beat file>.progress` (monitor folder), the review record that `scripts/st-advisor.sh` writes (read only).

**Testing**: `bash tests/test_st_worker.sh`, `bash tests/test_worker_rules.sh`, `bash tests/test_goal_check.sh`, `python3 tests/test_git_guard.py`, plus the text tests that grep each edited skill or doc.

**Target Platform**: Linux and macOS shells, local and saved herdr machines.

**Project Type**: Claude Code plugin (scripts, hooks, skills, agents).

**Performance Goals**: no new wait. `wait` adds one pane read and one worktree read per bound (9 minutes), and one more at the start with `--beat` when no count is kept.

**Constraints**: `scripts/st-advisor.sh` and `hooks/st-approve.py` do not change. The monitor's `wait ... --beat <f> --deadline <n>` call passes `monitor_folder_of` as is (`hooks/st-approve.py`, flags in pairs, `MONITOR_CHARS` allows digits). No code comments except a `ponytail:` marker.

**Scale/Scope**: 4 parts, 12 owned files.

## Constitution Check

There is no `.stratum/constitution.md` and no app `ORDINANCE.md` in this project. The spec has no `Program:` line, so no program decisions file was read. Gates: the spec's FRs and decisions G1 to G18. The plan follows each of them, and none is broken. Post-design check: still no violation.

## Security notes

- **Owns list (access rule, US3)**: `.stratum/approve/owns` is what the approve hook lets an autonomous worker commit. The fix narrows the parse: a prose line can no longer add paths. A task file whose Owns paths sit only inside a tasks.md task line now fails closed with the existing line `The task has no Owns: paths. Autonomous mode needs them.` (G1).
- **Git guard scratch rule (access rule, US4)**: it lifts only `ask`, never a deny, under G17 part A and G18. A parsed command is lifted only when all of these hold: every segment is git, with no wrapper and no assignment word before it; the text has no `GIT_`, no `cd`, `pushd`, `popd` or `chdir` word, and no substitution; the hook input has a `cwd`; and every target resolves. Each target's top folder and git common folder must resolve (realpath) inside the calling session's scratchpad, with a local-list subcommand and no `-c`, `--config-env`, `--git-dir` or `--work-tree`. A line the guard cannot parse is never lifted (G18). The scratchpad is computed from the hook's `session_id` (G12). It must be a real folder owned by the user, with no symlink in its path, else the rule is off. Known limits (G17 C): a crafted repo, and git's own hooks, `rebase -x` and a partial-clone fetch. The guard is a guard against mistakes, and `bash -c "..."` already gets no decision today. Known limit: the folder naming follows Claude Code 2.1.337 (checked live: session `1d683a19-7e48-4e95-9275-8618e1bdaf4b` gives `/tmp/claude-1000/s/227096066002/scratchpad`). A later naming only turns the rule off (`ponytail:` marker).
- **Review receipt (US2)**: the receipt proves the record file, not that Codex ran. A session can edit the record by hand (G9, known limit). A record that is a symlink, or sits under a symlinked `.stratum/advisor` folder, gives no receipt. No Codex call in tests.
- **Stall count file (US1)**: it lives beside the beat file in the monitor's folder, outside the worker's worktree (G4). A symlink or junk at that path counts as no count and is replaced, never followed.
- No secrets, personal data or minors' data. No external service is added. The worktree read for the digest uses `git --no-optional-locks`, so it never takes the worker's index lock.

## Project Structure

### Documentation (this feature)

```text
specs/036-goal-loop-batch2/
├── spec.md, decisions.md   (Define)
├── plan.md                 (this file)
├── research.md
├── data-model.md
├── contracts/interfaces.md
├── quickstart.md
└── tasks.md
```

### Source Code (repository root)

```text
scripts/st-worker.sh          US1 wait, US3 owns()
scripts/st-goal-check.sh      US2 review, review-goal, needs-user r- runs
hooks/st-git-guard.py         US4 scratch rule
agents/st-monitor.md          US1 ends stalled and budget, --deadline
skills/st-worker/SKILL.md     US1 run deadline and the two ends, US3 Owns line rule
skills/st-build/SKILL.md      US2 Review-fix goal section
README.md                     US4 one line in the Git guard paragraph (G16)
tests/test_st_worker.sh       US1, US3 rows
tests/test_worker_rules.sh    US1, US3 pins
tests/test_goal_check.sh      US2 rows and st-build pins
tests/test_git_guard.py       US4 rows
```

**Structure Decision**: edit the files in place. No new source file. `docs/commands.md` gets no change (research R9). `docs/harness/model/skills-core.c4` is outside Owns and stays as it is. It goes on the Open line of `result.md` (Inspect F16). The brief's clause "including a command the guard cannot parse" is not built (G18): it also goes on the Open line.

## Complexity Tracking

None.

## Validate

Date: 2026-12-15. Verdict: BLOCKED

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | Checked again: bash 5.3.20, jq 1.8.2, git 2.56.1, python3 3.14.10, sha256sum and timeout (coreutils 9.12), herdr 0.9.5, Claude Code 2.1.337. No new dependency. The saved-machine `sha256sum` need is gone (E2 and R5 use `git hash-object --stdin`). |
| 2. Test coverage per requirement | CONCERN | F6. Each FR has a test task. Every test file that a `Test:` line names exists. The 4 touched test files pass today (green base, run again). |
| 3. Breaking changes | PASS | No change since the first pass. G1 fails closed with the existing message, and C4 S3 tells the orchestrator to put Owns on a line of its own. Exits 8 and 9 come only with `--beat` or `--deadline`. `pass` still refuses an `r-` run (RV13). No stored data and no migration. |
| 4. Security and privacy | FAIL | F1, F2, F3 (high), F4, F5 (medium). Can G17 lift an ask for an outside repo or a remote? A: yes, through a quoted substitution or a backtick (F4) and a `-c` key that runs a program (F5). B: yes, and it also drops denies (F1, F2, F3). |

F1. contracts/interfaces.md:143-149 High. The unparsed rule removes the only check that a line the guard cannot parse gets. In that path `judge()`, the attribution check and the `add -A` check never run (hooks/st-git-guard.py:564-569). The "could not parse" ask is the only stop. From a covered cwd, these lines pass B1 to B6: `git add -A && x="$(echo "c")"`, `git commit --no-verify -m 'fix: x' && echo $'a\'b'`, and `git commit -m 'fix: x' -m 'Co-Authored-By: a <a@b.c>' && echo $'a\'b'`. The two commit lines escape the form deny: `$'a\'b'` does not match `SUBSTITUTION` (hooks/st-approve.py:42). Traced from the source, not run (the probe was blocked): today each one asks. Under G17 B none asks, and in their parsed forms each one is a deny. This breaks FR-010 ("MUST keep every deny"), scenario 7 and the C9 words "Every block stays". -> User decision: O1 drop G17 B (spec scenario 2 and `test_scratch_unparsed_line` go, and the parsed `git -C <scratch>/r ...` form stays). O2 keep B, but lift only when the unquoted text also has no `--no-v` prefix, no `-A`, `--all` or ` . ` after `add`, no short flag with `n` after `commit` or `am`, and no `ATTRIBUTION` or `CO_AUTHOR` match. I recommend O1: it is smaller, and F2 and F3 also go away.
F2. contracts/interfaces.md:147 High. G17 B blocks only listed words. Any shell alias or function that changes the folder gets through. In this user's shell, `-` is an alias for `cd -`. A probe in the Bash tool shell showed that `-` changes the folder, and that OLDPWD at the start of a call was the project root. From a covered cwd, `- && git reset --hard && x="$(echo "c")"` would be lifted (traced, not run) and would reset the OLDPWD repo. G17 A is safe here, because A1 needs every segment to be git. Not verified: the OLDPWD value when the session cwd is a scratch repo, and if the session cwd can be in the scratchpad at all. -> User decision with F1: O1 closes it. With O2, B must also need every command word of the unquoted text (at the start, and after `;`, `&`, `|` or `(`) to be `git`, `echo`, `printf` or `true`.
F3. contracts/interfaces.md:136, 146-149 High. C8 does not say which text B3 to B6 check, and line 136 says that whole words match "in the raw command text". Today's fallback matches `GIT_WORD` on `translate(UNQUOTE)` (hooks/st-git-guard.py:562). On the raw text, `"git"` and `\git` are no `GIT_WORD` match (the look-behind rejects `"` and `\`), and `c''d` is no whole-word `cd`. So `git status; "git" push; echo $'a\'b'` from a covered cwd would be lifted and would push (traced, not run). -> st-plan: run B3 to B6 on `command.translate(UNQUOTE)`, and add that line as an ask row (needed only if F1 picks O2).
F4. contracts/interfaces.md:137-142 Medium. G17 A lifts the outer ask while a quoted `$( )` or a backtick runs another command that is not checked. In `git -C <scratch>/r reset --hard "$(git -C <project> push --force origin main)"`, shlex keeps the quoted part as one word. A shlex run on neutral words showed this for `"$(b c)"`, `` `b c` `` and `` "`b c`" ``. Only an unquoted `$(b c)` splits. Today the reset ask shows the line (traced, not run). Under G17 A nothing asks. G17 C accepts only a target swap inside `$( )`, not a second command. -> st-plan: A (and B with O2) lift nothing when the raw text holds a `SUBSTITUTION` match (st-approve.py:42). Or the user widens G17 C.
F5. contracts/interfaces.md:142, 139 Medium. A5 rejects only `-c alias.*`. A probe in the scratchpad showed that `git -C <repo> -c core.fsmonitor="<cmd>" status` runs `<cmd>`. `core.editor`, `core.pager`, `diff.external` and `sequence.editor` work the same way. A2 rejects only `GIT_`, so a `PATH=<dir>` or `HOME=<dir>` word before `git` also gets through. A probe showed that `-c core.worktree=<outside>` is not honored, so a `-c` key cannot redirect the target. -> st-plan: A lifts only with no `-c` and no `--config-env` at all (like B5), and with no assignment word before `git`.
F6. tasks.md:147-175 Medium. No T009 row can fail for F1, F4 or F5, and no row checks F2 or F3. No row isolates A1 either: each parsed row with a segment that is not git also has a `cd` word, a `GIT_` word or a target that does not resolve. -> st-plan, after the F1 decision: ask rows for `true && git -C <scratch>/r commit -m 'fix: x'` (A1), `git -C <scratch>/r reset --hard "$(true)"`, `git -C <scratch>/r -c core.fsmonitor=x commit -m 'fix: x'`, `PATH=/x git -C <scratch>/r commit -m 'fix: x'`, and (only with F1 O2) the three F1 lines from a covered cwd, with `deny` or `ask` and never `None`.
