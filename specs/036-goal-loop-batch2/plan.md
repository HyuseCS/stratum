# Implementation Plan: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Branch**: `stratum-160` | **Date**: 2026-12-15 | **Spec**: [spec.md](spec.md) | **Decisions**: [decisions.md](decisions.md) G1 to G22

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

**Performance Goals**: no new wait. `wait` adds one pane read and one worktree read per bound (9 minutes), and one more at the start with `--beat` when no count is kept. The worktree read also hashes the content of each untracked file (research R5).

**Constraints**: `scripts/st-advisor.sh` and `hooks/st-approve.py` do not change. The monitor's `wait ... --beat <f> --deadline <n>` call passes `monitor_folder_of` as is (`hooks/st-approve.py`, flags in pairs, `MONITOR_CHARS` allows digits). No code comments except a `ponytail:` marker.

**Scale/Scope**: 4 parts, 12 owned files.

## Constitution Check

There is no `.stratum/constitution.md` and no app `ORDINANCE.md` in this project. The spec has no `Program:` line, so no program decisions file was read. Gates: the spec's FRs and decisions G1 to G22. The plan follows each of them, and none is broken. Post-design check: still no violation.

## Security notes

- **Owns list (access rule, US3)**: `.stratum/approve/owns` is what the approve hook lets an autonomous worker commit. The fix narrows where the list starts: only a line that starts with `Owns:` after optional white space starts it, so a prose line above the real Owns line adds no paths. A backticked path on the line right below an Owns line still joins the list, as before, until a blank line or a `- [` line. A task file whose Owns paths sit only inside a tasks.md task line now fails closed with the existing line `The task has no Owns: paths. Autonomous mode needs them.` (G1).
- **Git guard scratch rule (access rule, US4)**: it lifts only `ask`, never a deny, under G21 and G22, which lift only one git command. The whole raw text must match one strict pattern: `git -C <p> <subcommand>`, then plain words or single-quoted words, separated by single spaces (C8 `FORM`). The subcommand is one of `add`, `commit`, `reset`, `checkout`, `switch`, `restore`, `clean`, `branch`, `tag`, `stash`, `rm` or `mv`, so `rebase`, `merge`, `cherry-pick`, `revert` and `am`, which can run programs, are never lifted. A single-quoted word holds only letters, digits, spaces and `._/=:@,+%-`. So there is one segment, and no shell character even inside quotes. `<p>` must be absolute, with no `.`, `..` or `//` part, and equal to its own realpath and to its repo's top folder. The repo's git folder must be a real `<p>/.git` folder (not a symlink, not a gitfile) with no symlink anywhere under it. The hook input must have a `cwd`. No environment variable whose name starts with `GIT_` may be set in the hook environment, and `hooks/st-approve.py` must have loaded. Each target must resolve, and its top folder and git common folder must sit (realpath) inside the calling session's scratchpad. A line the guard cannot parse is never lifted (G18). The scratchpad is computed from the hook's `session_id` (G12). It must be a real folder owned by the user, with no symlink in its path, else the rule is off. Known limits (G17 C, G20 item 4, G21 item 4): a crafted repo, meaning the repo's own config and hooks (`core.hooksPath`, the hooks folder, repo-config aliases or filters), a partial-clone fetch, and a parallel Bash call that swaps a folder between the hook and git. A `GIT_DIR` or `GIT_WORK_TREE` set only in the Bash shell is not seen, because item 3 reads the hook's environment. Each needs a deliberate act. The guard is a guard against mistakes, and `bash -c "..."` already gets no decision today. Known limit: the folder naming follows Claude Code 2.1.337 (checked live: session `1d683a19-7e48-4e95-9275-8618e1bdaf4b` gives `/tmp/claude-1000/s/227096066002/scratchpad`). A later naming only turns the rule off (`ponytail:` marker). Known issue for later, not built here (G22 item 6): today's guard splits a single-quoted word made only of `|;&()` into separate segments, in any repo.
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
specs/022-worker-monitors/contracts/monitor-agent.md  US1 monitor ends and run deadline (changed with agents/st-monitor.md; not edited at Close)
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

Date: 2026-12-15. Verdict: PASS

Closed after pass 7: F1 (High), F2, F5 and F6 are fixed in a1a7a20 (the scratch rows strip every `GIT_` variable and check `GIT_EDITOR=true`, G19 item 2 and the known limits name shell-only variables, G22 and R8 say "take no program from the command text", and `local_asks_lifted` uses `restore .`). T010 built the rule in e018bf1 with `tests/test_git_guard.py` green. The pass 7 record below was BLOCKED.

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | Pass 7. Checked again: bash 5.3.20, zsh 5.9.2, jq 1.8.2, git 2.56.1, python3 3.14.10, herdr 0.9.5. No new dependency. |
| 2. Test coverage per requirement | FAIL | F1, F6. Each FR has a test task, and each named test file and runner exists. Tests were not run: another agent edits `tests/test_git_guard.py` now. Pass 6 F3 is closed by G22 item 4 and the C8 "Safety checks" line. Pass 6 F1 and F2 now have must-ask rows that fail if T010 keeps the G21 quoted word or the old list (`test_scratch_punct_quote_asks`, `test_scratch_quoted_pipe_asks`, `test_scratch_rebase_exec_asks`). |
| 3. Breaking changes | PASS | G22 only narrows the lift. No stored data and no migration. |
| 4. Security and privacy | CONCERN | F2 (low), F5 (low). Pass 6 F1, F2 and F4 are closed in spec, C8, C9, E4, R8, quickstart section 4 and T009/T010. Pass 6 F5 is a recorded known issue (G22 item 6, this plan, R8). No FORM text was found that lifts an ask for an outside repo, reaches a remote, runs a program named in the command text, or hides a deny. Probes, run in the scratchpad: (a) 400 random FORM texts: `segments()` gives one segment equal to `shlex.split`, and both zsh as the Bash tool runs it (the shell snapshot plus its `setopt ... NO_EQUALS` line) and bash give the same words. There were 0 differences. Plain zsh differs only for a word that starts with `=` (26 of 400), and the Bash tool turns that off. (b) 41 FORM texts through today's guard: the asks are `commit`, `reset --hard`, `clean -f`, `checkout .`, `restore .`, `checkout` or `switch` with `-f` or `--discard-changes`, and `branch -D`, `-f` or `-M`. `add`, `tag`, `stash`, `rm`, `mv` and the other option sets never ask, so a lift changes nothing for them. Every deny form stays `deny` (`--no-verify` plain or quoted, `-nm`, `-vn`, `--no-veri`, attribution in `-m` or `--trailer`, `add -A`, `--all`, `.`). (c) `reset --hard --recurse-submodules` (run first, also with a dirty outside file), `reset --hard` with `submodule.recurse=true`, and `checkout -f --recurse-submodules`, each with a worktree gitfile `sub/.git` that points to an outside repo or to an outside superproject's `.git/modules/sub`. With no submodule config there is no recursion. With config, git aborts (`BUG: submodule name 'sub' not a suffix`), or its `absorbgitdirs` rewrites the gitfile to the scratch repo's own `.git/modules/sub` and the update fails there. A hash of every outside file was the same before and after. `GIT_TRACE` showed no fetch. The only program other than git was git's own fixed `submodule foreach 'test -f .git'`. |

F1. tasks.md:148-149; tasks.md:204; contracts/interfaces.md:142 High. C8 item 3 turns the rule off when any `GIT_` variable is set in the hook environment. The Claude Code Bash tool sets `GIT_EDITOR=true` (seen with `env` in the Bash tool). The live hook process `python3 .../hooks/st-git-guard.py` has no `GIT_` variable (seen in `/proc/<pid>/environ`). `run_guard` copies `os.environ`, and `scratch_run` adds only `CLAUDE_CODE_TMPDIR`. Guard processes that `tests/test_git_guard.py` started from the Bash tool had `GIT_EDITOR=true` (seen in `/proc`). So with a correct T010, the lift rows `test_scratch_commit_dash_c`, `test_scratch_tmpdir_fallback` and `test_scratch_local_asks_lifted` stay `ask` when the build worker runs the tests or SC-001 from Claude Code. T010 cannot go green, or the worker weakens item 3 (traced from C8 and the captured environments; the tests were not run). -> st-plan: in T009, the scratch rows remove every key that starts with `GIT_` from the copied environment before `env` is applied. `test_scratch_git_env_asks` also gets a `GIT_EDITOR=true` case, to show that any `GIT_` name turns the rule off.
F2. decisions.md:23; contracts/interfaces.md:142,149; research.md:53 Low. G19 item 2 says the Bash shell inherits the hook's environment. It does not: `GIT_EDITOR=true` is in the Bash tool shell and not in the hook. Item 3 cannot see a `GIT_` variable that only the shell gets: one from Claude Code itself, an export in the shell profile that the snapshot loads, or a SessionStart env file. A shell-only `GIT_DIR` or `GIT_WORK_TREE` would point git elsewhere after the hook checked `<p>`. The snapshot in use has no `GIT_` export. Each route needs a deliberate setup. -> st-plan: add it to the known limits in C8, R8, this plan and the spec, and reword G19 item 2.
F5. research.md:52; decisions.md:26 Low. R8 and G22 item 2 say that the 12 subcommands "run no program". `commit -S` runs gpg (`GIT_TRACE`: `/usr/bin/gpg --status-fd=2 -bsau`), and `commit` with no `-m` runs the editor (`true` in the Bash tool). Neither takes a program name from the command text. -> st-plan: reword to "take no program from the command text". A user decision only if `-S` must ask.
F6. tasks.md:202 Low. In `test_scratch_local_asks_lifted`, the case `restore f` gives no decision today too (`judge()` asks for `restore` only with `.`), so that case cannot fail. The row still fails at base through its other cases. -> st-plan: use `restore .` (it asks under `discard`) in place of `restore f`.
