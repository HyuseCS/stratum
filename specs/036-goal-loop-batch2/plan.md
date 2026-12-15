# Implementation Plan: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Branch**: `stratum-160` | **Date**: 2026-12-15 | **Spec**: [spec.md](spec.md) | **Decisions**: [decisions.md](decisions.md) G1 to G19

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

There is no `.stratum/constitution.md` and no app `ORDINANCE.md` in this project. The spec has no `Program:` line, so no program decisions file was read. Gates: the spec's FRs and decisions G1 to G19. The plan follows each of them, and none is broken. Post-design check: still no violation.

## Security notes

- **Owns list (access rule, US3)**: `.stratum/approve/owns` is what the approve hook lets an autonomous worker commit. The fix narrows the parse: a prose line can no longer add paths. A task file whose Owns paths sit only inside a tasks.md task line now fails closed with the existing line `The task has no Owns: paths. Autonomous mode needs them.` (G1).
- **Git guard scratch rule (access rule, US4)**: it lifts only `ask`, never a deny, under G19, which keeps one exact allowed form. Each segment must be exactly `git -C <dir> <local subcommand> <args...>`, with no other global option and no prefix word. The raw `command` and `joined` texts may hold only the G19 character set (no `$`, braces, `~`, globs, backslash, backtick, `#`, `!`, `<` or `>`). The hook input must have a `cwd`. `GIT_DIR`, `GIT_WORK_TREE` and `GIT_COMMON_DIR` must not be set in the hook environment, and `hooks/st-approve.py` must have loaded. Each target must resolve, and its top folder and git common folder must sit (realpath) inside the calling session's scratchpad. A line the guard cannot parse is never lifted (G18). The scratchpad is computed from the hook's `session_id` (G12). It must be a real folder owned by the user, with no symlink in its path, else the rule is off. Known limits (G17 C): a crafted repo, and git's own hooks, `rebase -x` and a partial-clone fetch. The guard is a guard against mistakes, and `bash -c "..."` already gets no decision today. Known limit: the folder naming follows Claude Code 2.1.337 (checked live: session `1d683a19-7e48-4e95-9275-8618e1bdaf4b` gives `/tmp/claude-1000/s/227096066002/scratchpad`). A later naming only turns the rule off (`ponytail:` marker).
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

**Structure Decision**: edit the files in place. No new source file. `docs/commands.md` gets no change (research R9). `docs/harness/model/skills-core.c4` is outside Owns and stays as it is. It goes on the Open line of `result.md` (Inspect F16). The brief's clause "including a command the guard cannot parse" is not built (G18): it also goes on the Open line. The worker that builds this batch runs the full SC-001 command from `spec.md` before it writes its result file, not after the merge (Inspect F11).

## Complexity Tracking

None.

## Validate

Date: 2026-12-15. Verdict: BLOCKED

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | Checked again: bash 5.3.20, jq 1.8.2, git 2.56.1, python3 3.14.10, sha256sum and timeout (coreutils 9.12), herdr 0.9.5, Claude Code 2.1.337. No new dependency. |
| 2. Test coverage per requirement | CONCERN | F4, F5. Each FR has a test task, and each named test file and runner exists. The 4 touched test files pass today (run again: 3 bash files exit 0, `test_git_guard.py` 109 tests OK). Pass 2 F6 is closed for A1, substitution, `-c` and assignment. |
| 3. Breaking changes | PASS | No change since pass 2. G1 fails closed with the existing message. Exits 8 and 9 come only with `--beat` or `--deadline`. The `needs-user` refusal text change has no other caller (grep of scripts, tests, hooks, agents, skills, docs). `monitor_folder_of` takes `--deadline` as a pair. No stored data and no migration. |
| 4. Security and privacy | FAIL | F1, F2 (high), F3 (medium), F6 (low). G18 closes pass 2 F1 to F5: no unparsed line is lifted, and substitution, `-c`, `--config-env`, assignment words and a missing `cwd` stop the rule. But shell expansion after the parse still lets the rule lift an ask for an outside repo (F1) and for a push (F2). No deny that the guard computes is dropped. |

F1. contracts/interfaces.md:137-142 High. C8 judges the words that shlex gives, but the shell expands them after the parse. A word that starts with `-` between `git` and the subcommand is skipped by `parse_git` (hooks/st-git-guard.py:113-129), and `resolve()` checks `$`, backtick and `*?[` only in the `-C` value. So `git -C <scratch>/r -{-git-dir=/p/.git,-work-tree=/p} reset --hard`, `git -C <scratch>/r -${Z:--git-dir=/p/.git} commit -m 'fix: x'` and `git -C <scratch>/r -$'-git-dir=/p/.git' commit -m 'fix: x'` pass items 1 to 5. Probes: `printf` shows that the shell gives git `--git-dir=/p/.git` (and `--work-tree=/p`). The guard's own `parse_git` records `elsewhere` False, `conf` empty, subcommand `reset` or `commit`, and target `<scratch>/r`. `SUBSTITUTION` does not match. Today's guard asks on each of the 3 lines (run). With two fresh repos `a` and `b`, `git -C a -{-git-dir=b/.git,-work-tree=b} rev-parse --absolute-git-dir --show-toplevel` printed the folders of `b` (run). Under C8 each line would be lifted, and git would reset or commit in `/p`, outside the scratchpad. Nothing on disk must be crafted. The lift itself is traced from the contract, because T010 is not built. This breaks FR-011. This is the third pass with a new way around a list of barred words. -> st-plan: replace the barred-word list with one exact form. Lift only when every segment is `git`, then only `-C <dir>` pairs, then a `LOCAL` subcommand and its words, and the raw text has only the characters of an allow-list (letters, digits, space and `_./:=@%+,'"-`, plus `;`, `&`, `|` between segments). The cost: a commit subject with `( )`, such as `fix(scope): x`, and any `$`, `{`, `~` or glob keeps the ask. Add the three lines as must-ask rows.
F2. contracts/interfaces.md:137-142 High. The same gap reaches a remote. `--namespace` takes a value, so `parse_git` skips the next word. In `git -C <scratch>/r --namespace {x,-C,/p,push,origin,main,--repo} rebase` the guard sees the subcommand `rebase` (in `LOCAL`, always asks) on a covered target. `printf` shows that the shell gives git `--namespace x -C /p push origin main --repo rebase`. Today's guard asks. Under C8 it would be lifted and would push `/p` to its origin. The push result is traced from git's `--repo` option, not run. -> st-plan: the F1 fix closes it. Add this line as a must-ask row.
F3. contracts/interfaces.md:142 Medium. Item 5 does not bar `--exec-path`. A probe showed that `git --exec-path=/nonexistent/probe <alias>` puts `/nonexistent/probe` first on the PATH of its child commands. A `LOCAL` subcommand that starts a `git` child (for example the auto maintenance after `commit`, or `stash -u`) would then run `<dir>/git`. This has the same effect as the `PATH=` word that G18 bars. It needs a file written first. The child start after `commit` is traced, not run (this agent runs no commit). -> st-plan: the "only `-C <dir>` pairs" part of the F1 fix closes it. Add a must-ask row.
F4. contracts/interfaces.md:139, 143 Medium. C8 line 143 says that nothing is lifted when `hooks/st-approve.py` does not load, but no T009 row checks it. The existing load-error tests run with no `session_id`, so the rule is off there. C8 also allows "use the loaded `_approve.SUBSTITUTION`". When the load fails, `_approve` exists but has no `SUBSTITUTION` (hooks/st-git-guard.py:49-56). If T010 reads it before it checks the load, the hook raises `AttributeError` and exits 1, and Claude Code treats that as a non-blocking error: the load-error ask is lost. That part depends on the order T010 picks (traced, not run). -> st-plan: copy the pattern (the F1 allow-list also covers it), judge the rule only when `unjudgeable` is not `None`, and add a row: broken `st-approve.py`, valid session, `git -C <scratch>/r commit -m 'fix: x'` gives exit 0 and `ask` with the load-error reason.
F5. tasks.md:178 Medium. Some must-ask rows cannot fail for the bar they name. The `--git-dir` and `env -C` rows of `test_scratch_other_asks_stay` run from cwd `self.repo`, so their target is outside the scratchpad and item 4 asks anyway. The `export GIT_WORK_TREE` row fails item 1 first. No row has `--config-env`. If T010 forgets the `--git-dir`, `--work-tree` or wrapper bar, no test turns red. -> st-plan: add must-ask rows `git -C <scratch>/r --work-tree=<self.repo>/sub reset --hard`, `git -C <scratch>/r --git-dir=<self.repo>/sub/.git commit -m 'fix: x'`, `git -C <scratch>/r --config-env=core.fsmonitor=HOME commit -m 'fix: x'`, and, with cwd `<scratch>` and a scratch repo `<scratch>/sub`, `env -C <self.repo> git -C sub reset --hard`. Add the F1, F2, F3 and F4 rows.
F6. contracts/interfaces.md:143 Low. No deny that the guard computes is dropped: a deny outranks the ask, and the form deny is set after the parse. But an expanded word hides `--no-verify` or an attribution line from the guard. `parse_git` keeps `--no-{verify,edit}`, `$'--no-verify'` and `$'Co\x2dAuthored-By: a'` as other words, so no deny fires. Today's guard asks on each of these commits in `commit: ask` mode, with no deny (run). Under C8 they would be lifted. The effect stays in the scratch repo. -> st-plan: the F1 allow-list closes it.
