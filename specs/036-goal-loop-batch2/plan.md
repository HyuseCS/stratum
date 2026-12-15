# Implementation Plan: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Branch**: `stratum-160` | **Date**: 2026-12-15 | **Spec**: [spec.md](spec.md) | **Decisions**: [decisions.md](decisions.md) G1 to G16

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

There is no `.stratum/constitution.md` and no app `ORDINANCE.md` in this project. The spec has no `Program:` line, so no program decisions file was read. Gates: the spec's FRs and decisions G1 to G16. The plan follows each of them, and none is broken. Post-design check: still no violation.

## Security notes

- **Owns list (access rule, US3)**: `.stratum/approve/owns` is what the approve hook lets an autonomous worker commit. The fix narrows the parse: a prose line can no longer add paths. A task file whose Owns paths sit only inside a tasks.md task line now fails closed with the existing line `The task has no Owns: paths. Autonomous mode needs them.` (G1).
- **Git guard scratch rule (access rule, US4)**: it lifts only `ask`, never a deny, under G17 (which replaces G15 and narrows G13 and G14). A parsed command is lifted only when every segment is git, the text has no `GIT_` and no `cd`, `pushd`, `popd` or `chdir` word, and every target resolves. Each target's top folder and git common folder must resolve (realpath) inside the calling session's scratchpad, with a local-list subcommand and no `-c alias.*`, `--git-dir`, `--work-tree` or `--config-env`. A line the guard cannot parse is lifted only under the G17 B text rule. The scratchpad is computed from the hook's `session_id` (G12). It must be a real folder owned by the user, with no symlink in its path, else the rule is off. Known limits (G17 C): a command that swaps the target inside `$( )`, or a crafted repo, and git's own hooks, `rebase -x` and a partial-clone fetch. The guard is a guard against mistakes, and `bash -c "..."` already gets no decision today. Known limit: the folder naming follows Claude Code 2.1.337 (checked live: session `1d683a19-7e48-4e95-9275-8618e1bdaf4b` gives `/tmp/claude-1000/s/227096066002/scratchpad`). A later naming only turns the rule off (`ponytail:` marker).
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

**Structure Decision**: edit the files in place. No new source file. `docs/commands.md` gets no change (research R9). `docs/harness/model/skills-core.c4` is outside Owns and stays as it is. It goes on the Open line of `result.md` (Inspect F16).

## Complexity Tracking

None.

## Validate

Date: 2026-12-15. Verdict: BLOCKED

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | CONCERN | F11. Checked here: bash 5.3.20, jq 1.8.2, git 2.56.1, python3 3.14.10, sha256sum and timeout (coreutils 9.12), herdr 0.9.5, Claude Code 2.1.337. No new local dependency. |
| 2. Test coverage per requirement | CONCERN | F8, F9, F10. Each FR has a test task, and each runner exists. The 4 touched test files pass today (green base). |
| 3. Breaking changes | PASS | No caller breaks. G1 fails closed with the existing message, and every current `Owns:` fixture in tests/test_st_worker.sh starts its line. `start`, `adopt` and `followup` all use the same `owns()`. No test pins the `needs-user` refusal text or the usage text (they use `refused1`). Exits 8 and 9 come only with `--beat` or `--deadline`. A direct `wait` (skills/st-worker/SKILL.md:36) gets one more `progress` line. `monitor_folder_of` accepts `--deadline` in both orders (probe with `monitor_folder` stubbed). No stored data and no migration. |
| 4. Security and privacy | FAIL | F1, F2, F3, F4, F5, F6, F7 |

F1. contracts/interfaces.md:135 High. The segment rule takes the target from `here`, and `check()` moves `here` on every `cd` segment. A `cd` in `( )`, after `false &&` or in a pipe does not move the real shell. From the project cwd, `(cd <scratch>/r); git reset --hard` and `false && cd <scratch>/r; git reset --hard` would be lifted, and they reset the project. This breaks FR-011. -> User decision with F5 and F6: O1 lift only a fully parsed command whose segments are all git segments (no `cd`, so `cd <scratch>/r && git commit` asks). O2 keep `cd`, but lift only when no `cd`, `chdir`, `pushd`, `popd`, `eval`, `source` or `.` word is in the command.
F2. contracts/interfaces.md:135 High. The segment rule looks for `GIT_` only in the words before `git` in the same segment. `export GIT_WORK_TREE=<outside>; git -C <scratch>/r clean -fdx` would be lifted. A probe showed that git uses an exported `GIT_WORK_TREE`: `git -C <scratch>/r clean -n -d -x` listed a file of the outside folder. -> st-plan: in both paths, lift nothing when the raw command holds `GIT_`.
F3. contracts/interfaces.md:136-137 High. A "could not parse" ask is lifted on the text rule alone, so the G14 list never applies (the risk that research.md:52 names). The guard was run today in a scratch repo on `git config --global a.b "$(echo "c")"`, `git worktree remove x; echo it's` and `git -c alias.x=status x "$(echo "c")"`. Each one asks, and none holds a text-rule word, so C8 would lift all three. One is a global config write, which is a deny in its parsed form. -> User decision: O1 never lift a "could not parse" ask (this drops spec scenario 2 and `test_scratch_unparsed_line`). O2 lift it only when each `git` word in the line comes right before a `LOCAL` subcommand, and the line has no `-c`, `--config-env`, `config` or `worktree`.
F4. data-model.md:51, contracts/interfaces.md:135 High. C8 and E4 do not say what to do with a target that does not resolve. `resolve()` gives None for `-C "$R"`, `cd "$R"`, `cd -` and a bare `cd`. `check()` already passes `gitdir or cwd` to `judge`, and `git(args, None)` runs in the hook's own folder. From a scratch cwd, `R=<outside>; git -C "$R" reset --hard` would then be lifted. -> st-plan: state that a None target is never covered, and add a T009 row for it.
F5. contracts/interfaces.md:136 Medium. With the session cwd in a scratch repo, zsh `chdir`, `popd`, `eval 'cd ...'` and `source` move the shell where the parser cannot see it. The text rule bans only `cd` and `pushd`. -> User decision with F1 (O1 closes it).
F6. contracts/interfaces.md:135-137 Medium. A command can swap the target between the check and the run, for example `rm -rf <scratch>/r && ln -s <outside> <scratch>/r && git -C <scratch>/r reset --hard`. A write of `<scratch>/r/.git` or of `core.worktree` earlier in the same command does the same. -> User decision: close it with F1 O1, or accept it as a known limit in Security notes.
F7. plan.md:43 Low. A local command can still reach an outside repo or a remote through text the guard does not judge: `rebase -x "git -C <outside> push"`, repo hooks, or a lazy fetch in a partial clone. This is the same exposure as today, where `bash -c "git push --force"` gets no decision (checked). -> st-plan: name it as a known limit in Security notes.
F8. tasks.md:144-163 Medium. No T009 row can fail for F1 to F6. -> st-plan: add ask rows for `(cd <scratch>/r); git reset --hard` and `false && cd <scratch>/r; git reset --hard` from `self.repo`, for `export GIT_WORK_TREE=<self.repo>/sub; git -C <scratch>/r clean -f`, for `R=<self.repo>/sub; git -C "$R" reset --hard` from a scratch cwd, and for the three F3 lines from a scratch cwd.
F9. spec.md:114 Low. SC-001 names "the brief's full test command", which no feature file defines. -> st-plan: name the command, or point SC-001 at the T011 command.
F10. contracts/interfaces.md:56 Low. `valid_run` (scripts/st-goal-check.sh:22) is shared by `needs-user` (line 83), `goal` (line 134) and `pass` (line 152). C5 widens only `needs-user`, but no row shows that `pass` still refuses an `r-` run. -> st-plan: add that row to T005.
F11. data-model.md:36 Low. The digest's `rx` call runs `sha256sum` on a saved machine, which is a new remote dependency. Without it, the diff part is lost (`|| :`), so a new edit to a file that was already changed looks still, and a false stall can follow. -> st-plan: use `git diff HEAD | git hash-object --stdin`.
