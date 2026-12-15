# Implementation Plan: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Branch**: `stratum-160` | **Date**: 2026-12-15 | **Spec**: [spec.md](spec.md) | **Decisions**: [decisions.md](decisions.md) G1 to G20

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

There is no `.stratum/constitution.md` and no app `ORDINANCE.md` in this project. The spec has no `Program:` line, so no program decisions file was read. Gates: the spec's FRs and decisions G1 to G20. The plan follows each of them, and none is broken. Post-design check: still no violation.

## Security notes

- **Owns list (access rule, US3)**: `.stratum/approve/owns` is what the approve hook lets an autonomous worker commit. The fix narrows the parse: a prose line can no longer add paths. A task file whose Owns paths sit only inside a tasks.md task line now fails closed with the existing line `The task has no Owns: paths. Autonomous mode needs them.` (G1).
- **Git guard scratch rule (access rule, US4)**: it lifts only `ask`, never a deny, under G19 and G20, which keep one exact allowed form. Each segment must be exactly `git -C <dir> <local subcommand> <args...>`, with no other global option and no prefix word. Every segment must use the same absolute `-C` values, and the target must be exactly its own top folder after realpath. The raw `command` and `joined` texts may hold only the allowed character set (no newline, `$`, braces, `~`, globs, backslash, backtick, `#`, `!`, `<` or `>`), and no parenthesis may stand outside quotes. The hook input must have a `cwd`. `GIT_DIR`, `GIT_WORK_TREE` and `GIT_COMMON_DIR` must not be set in the hook environment, and `hooks/st-approve.py` must have loaded. Each target must resolve, and its top folder and git common folder must sit (realpath) inside the calling session's scratchpad. A line the guard cannot parse is never lifted (G18). The scratchpad is computed from the hook's `session_id` (G12). It must be a real folder owned by the user, with no symlink in its path, else the rule is off. Known limits (G17 C, defined by G20): a crafted repo, meaning the repo's own config and hooks (`core.hooksPath`, the hooks folder, repo-config aliases or filters, `rebase -x`), and a partial-clone fetch. A tracked symlink is not a limit, because G20 item 1 closes it. The guard is a guard against mistakes, and `bash -c "..."` already gets no decision today. Known limit: the folder naming follows Claude Code 2.1.337 (checked live: session `1d683a19-7e48-4e95-9275-8618e1bdaf4b` gives `/tmp/claude-1000/s/227096066002/scratchpad`). A later naming only turns the rule off (`ponytail:` marker).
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
| 1. Setup and dependencies | PASS | Checked again: bash 5.3.20, zsh 5.9.2, jq 1.8.2, git 2.56.1, python3 3.14.10, sha256sum and timeout (coreutils 9.12), herdr 0.9.5, Claude Code 2.1.337. No new dependency. |
| 2. Test coverage per requirement | CONCERN | F4. Each FR has a test task, and each named test file and runner exists. The 4 touched test files pass today (run: 3 bash files exit 0, `test_git_guard.py` 109 tests OK). Pass 3 F4 and F5 are closed: T009 has a load-error row and must-ask rows with a covered target for `--git-dir`, `--exec-path` and `--config-env`. |
| 3. Breaking changes | PASS | No change since pass 3. G1 fails closed with the existing message. Exits 8 and 9 come only with `--beat` or `--deadline`. The `needs-user` refusal text has no other caller. `monitor_folder_of` takes `--deadline` as a pair. No stored data and no migration. |
| 4. Security and privacy | FAIL | F1, F2 (high), F3 (medium). G19 closes pass 3 F1, F2, F3 and F6: braces, `$`, backtick and every global option other than `-C` fail items 5 and 6 (checked with the guard's own `segments()`). No command in the allowed form reaches a remote, other than the accepted G17 C limits. But the rule judges each target before the command runs, and it judges a text that is not the text the shell runs. So it can still lift an ask for a repo outside the scratchpad (F1, F2) and hide a deny (F3). |

F1. contracts/interfaces.md:143-145 High. The rule checks every target before the command runs, but an earlier segment of the same command can change what a later target is. A scratch repo `r` has the folder `d/` on `main` and, on branch `b`, `d` as a tracked symlink to an outside repo `/p`. The symlink needs no prompt: `ln -s` is not git, and `git -C r add d` and the commit sit in the scratchpad. Then `git -C <scratch>/r checkout -q b && git -C <scratch>/r/d reset --hard` passes items 1 to 7: at hook time `<scratch>/r/d` is a real folder, its top is `<scratch>/r` and its common folder is `<scratch>/r/.git`. Run with fresh repos: the checkout made `d` a symlink, and the reset ran in `/p`. It discarded the uncommitted change in `/p` (`keep.txt` went from `UNCOMMITTED WORK` back to `orig`). The lift itself is traced from C8, because T010 is not built. This breaks FR-011 ("a symlink out of it"), and the same works with `mv`, `stash`, `merge`, `reset` or `&` in place of the checkout. -> User decision: is this inside the G17 C "crafted repo" limit? If not, st-plan picks one: O1, one segment per command. O2, every segment has the same `-C` values, and the target is its own `--show-toplevel`, with realpath equal to the path as given. Git in `r` cannot replace `r` or a folder above it. O2 keeps `git -C r add f && git -C r commit -m 'fix: x'`. Recommended: O2.
F2. contracts/interfaces.md:136, 143-144; hooks/st-git-guard.py:81 High. `ALLOWED` allows a newline, and `segments()` changes each newline to ` ; ` before shlex, also inside quotes. So for `git -C '<scratch>/x<newline>' reset --hard` the guard judges the folder `<scratch>/x ; `, but the shell gives git `<scratch>/x<newline>`. Probe: the guard's `segments()` gave the target `<scratch>/x ; `, and zsh gave git the path with the real newline. With a scratch repo named `x ; ` and a symlink named `x<newline>` to an outside repo (both need no prompt), the rule would lift the reset for the outside repo. The lift is traced from C8. -> st-plan: remove `\n` from `ALLOWED`, so only a one-line command is lifted.
F3. contracts/interfaces.md:136, 143 Medium. The Bash tool on this machine runs zsh, not bash (`ps` shows `/usr/bin/zsh -c ... eval`, with `NO_BARE_GLOB_QUAL` and `NO_EQUALS` set). zsh keeps a glob group `(...)` with spaces inside one word, but shlex splits at `(`, `)` and `|`. Probe: for `git -C r commit -m 'fix: x' x(git -C HEAD status|)git -C HEAD status -n`, with a file `xgit` and a folder `HEAD` in the cwd, zsh ran one git with the arguments `-C r commit -m 'fix: x' xgit -C HEAD status -n`. The guard sees 3 segments, each in the G19 form. The `-n` (`--no-verify`) sits in a `status` segment, so no deny fires. Today's guard answers `ask`, not `deny` (run), and a plain `git -C r commit -n -m 'fix: x'` gets `deny` (run). Under C8 the ask would be lifted. A `--trailer=Co-authored-by:a` is hidden the same way. The hidden words come after the subcommand, so they stay in the scratch repo. No global option and no outside target could be hidden (probed). -> st-plan: the rule fails when shlex gives a `(` or `)` token. Parentheses inside quotes, as in `-m 'fix(scope): x'`, stay allowed.
F4. tasks.md:147-190 Medium. T009 has no row for F1, F2 or F3. -> st-plan: add must-ask rows, each from covered targets. (a) The F1 setup with `<p>` = `<self.repo>/sub`: `git -C <scratch>/r checkout -q b && git -C <scratch>/r/d reset --hard` gives `ask`. (b) A scratch repo `<scratch>/x ; ` and a symlink `<scratch>/x\n` to `<p>`: `git -C '<scratch>/x\n' reset --hard` (a real newline) gives `ask`. (c) `git -C <scratch>/r commit -m 'fix: x' x(git -C <scratch>/r status|)git -C <scratch>/r status -n` gives a decision that is not `None`. Each one asks at base too, so they are guard rows.
