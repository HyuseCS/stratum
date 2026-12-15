# Quickstart: 036 goal loop batch 2

Run every command from the checkout root. Each test file uses its own `mktemp` folder and never calls Codex or a live herdr.

## 1. US1 stall and budget stop (FR-001 to FR-005)

```bash
bash tests/test_st_worker.sh
bash tests/test_worker_rules.sh
```

Expected: every row `ok`, exit 0. The SP rows show: three `wait --beat` calls on a still pane and tree end with `state stalled` and exit 8 on the third. A new commit between bounds resets the count. A spinner timer or token count alone keeps the digest. A passed `--deadline` gives `state budget` and exit 9 with no `agent wait` call. A deadline 60 s away stops after 6 slices. The count file holds the lines of `data-model.md` E1.

## 2. US2 review receipt (FR-006 to FR-008)

```bash
bash tests/test_goal_check.sh
```

Expected: every row `ok`, exit 0. The T7 RV rows give `REVIEW PASS <run> <sha>` only for an `APPROVED` record, or a `REVISE` record with only MEDIUM and LOW findings, at the current head. They give `REVIEW FAIL <run> stale`, `open-high`, `no-record`, `blocked` or `tree` in the other cases. The T7 RW rows pin the goal line of contract C6.

By hand, in a feature branch with a commit over `main`:

```bash
bash scripts/st-goal-check.sh review-goal main
```

Expected: one line that starts `Condition, judged only on` and holds an `r-<seconds>-<4 hex>` run id. Then:

```bash
bash scripts/st-goal-check.sh review "$PWD" r-1700000000-abcd "$(git rev-parse main)"
```

Expected: the last line is `REVIEW PASS r-1700000000-abcd <HEAD sha>` (exit 0) only when the newest review record of this branch matches the current `main..HEAD` diff with no open HIGH or CRITICAL. Else it is `REVIEW FAIL r-1700000000-abcd <reason>` with a reason from contract C5 (exit 1). A branch with an older review gives `stale`.

## 3. US3 Owns line (FR-009)

```bash
bash tests/test_st_worker.sh
```

Expected: the OL rows pass. A prose `Owns:` line above the real line gives only the real line's paths. An indented `Owns:` line starts the list. A tasks.md-style task line alone stops with `The task has no Owns: paths. Autonomous mode needs them.`

## 4. US4 scratch rule (FR-010, FR-011)

```bash
python3 tests/test_git_guard.py
```

Expected: `OK`. The `test_scratch_*` cases build a fake temp root, so the session's real scratchpad is never touched. `git -C <scratch repo> commit` gives no decision. An outside repo, a symlink out, a worktree of an outside repo, another session's scratchpad, a push, or a missing `session_id` asks. These also ask (G18, G21, G22):
- any text that is not one command `git -C <p> <subcommand>` followed by plain or single-quoted words, such as two commands joined by `&&`, the form without `-C`, a `cd`, `eval`, an assignment word, `--git-dir`, `--exec-path`, `--config-env`, `-c` or brace options;
- a subcommand outside `add`, `commit`, `reset`, `checkout`, `switch`, `restore`, `clean`, `branch`, `tag`, `stash`, `rm` and `mv`, such as `rebase -x 'true' main`;
- any newline, `$`, `{`, `~`, glob, backslash, double quote or parenthesis, such as `x(|)git`, and any punctuation beyond `._/=:@,+%-` inside single quotes, such as `-m 'fix: a | b'` or `-m 'fix(scope): x'`;
- a `<p>` that is relative, has a `.` or `..` part (such as `<scratch>/r/d/..`), is a subfolder of the repo, or goes through a symlink (such as a tracked symlink `self` used as `<scratch>/r/self`);
- a repo whose `.git` is a file (a gitfile) or holds a symlink (such as `.git/refs/heads` linked to an outside repo);
- a target that does not resolve, or a hook input with no `cwd`;
- any `GIT_` variable in the hook environment, or a guard that could not load `hooks/st-approve.py`;
- any line the guard cannot parse.

An attribution line or `--no-verify` is still denied.

## 5. Docs (G16)

```bash
grep -cF "Git in the session's own scratchpad" README.md
```

Expected: `1`.

## 6. Operator check (gates the first release of this batch)

Operator check D3 (G7), gates the first release of this batch: in a live Claude Code session, start one pane worker with its `/goal` set, and have the worker run `echo STALLED` and `echo BUDGET` as Bash commands. Its `/goal` must not end, and the goal judge must keep the worker running. This needs a live session, so no test file runs it. The worker that builds this batch does not run it: it names the check on the Open line of `result.md` in the worktree root as given to the orchestrator, and the orchestrator runs it.

## 7. Open-line items

- `docs/harness/model/skills-core.c4:122` names only the goal, ready, pass and needs-user forms of `st-goal-check.sh`. It is outside Owns and stays as it is (Inspect F16).
- The worker that builds this batch runs the full test command of SC-001 in `spec.md` before it writes its result file, not after the merge.
- The brief's clause "including a command the guard cannot parse" is not built: a line the guard cannot parse always keeps its normal decision (G18).
