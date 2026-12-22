# Research: Approve-hook test allow list (038)

## Sources

- No `research/` folder and no st-research file for this feature. Facts below come from reading the code at the branch base (commit 922b834, the parent of 97d604d) and from probes run in the planner's scratchpad.
- Inputs: `spec.md`, `decisions.md` (D1 to D18, D10 and D11 changed by D12), `.stratum/161-plan.md` section P3 inputs 2 to 5 (input 1 overruled by D12).

## Facts checked in the code

- F-a. `hooks/st-approve.py` `request()`: a non-commit Bash command that passes `bash_ok()` on both forms gets a `.req`. Probe: `python3 -c "print(1)"` in a live autonomous folder wrote a `.req` (scratchpad probe, 2026-12-22).
- F-b. `lock2()` already denies a Write of `.stratum/approve/test` and `sed -i s/a/b/ .stratum/approve/test` in a worker session (probe). A copy of the hook whose `lock2` returns `False` at once gives no output for the same Write (probe). The FR-006 pins are green on the base; the mutation is their negative control.
- F-c. `shell_tokens()` (shlex, `punctuation_chars=True`) keeps a quoted `make lint && make test` as one word and splits an unquoted `&&`, `|`, `>` or `;` into its own token (probe).
- F-d. `commit_check()` skips a segment with no `git` word and the words before `git` (the `if not any(is_git(w) ...)` and `i = next(...)` lines). `test_comment_quotes_do_not_hide_a_commit_command` and the `DROPS` table expect `flag`, `git-word`, `commit-never` and `unjudgeable` for commands whose first segment is not git.
- F-e. `scripts/st-worker.sh` one-line check (the line `Test command must be one line with no ( or ).`) already runs for `start`, `goal`, `followup` and `headless`, so FR-004 for `start` and `followup` holds on the base. `adopt` takes no `--test` (the option `case` has no `adopt --test` row; ADP65 pins that it is a usage error).
- F-f. `answer` calls only `look`: it knows `$N` and `$PANE`, not the worktree. `find_worker` finds the worktree and sets `$Q`.
- F-g. The fake `ssh` in `tests/test_st_worker.sh` exits 0 with no output for a command it does not know, unless `STUB_SSH_EXEC=1`. AN14 (remote answer) and the remote `goal` run at "rrun bash "$script" goal T004 --machine laptop" use it without `STUB_SSH_EXEC`.
- F-h. `start` launches the worker with `herdr agent start ... -- --permission-mode auto -n <name> [--model]`, with no `--plugin-dir`. `~/.claude/settings.json` enables `stratum@stratum` and `installed_plugins.json` holds a user-scope install. A `start` worker therefore loads the installed plugin copy, not this branch.
- F-i. Claude Code 2.1.353, Python 3.14.10, node v24.14.1 on this machine. `tests/test_harness_model.sh` pins likec4 1.60.0 and rebuilds `docs/harness/README.md` with `npx -y likec4@1.60.0 export markdown <dir>`.

## Decisions

- R1. Store reader.
  - Decision: a new `stored_test(root)` reads the whole of `<root>/.stratum/approve/test`. It removes one final `\n`. The rest is the test only when it is not empty, not only white space, and has no `\n`. A read error gives no test.
  - Rationale: FR-007 needs a two-line file to give no test. `first_line()` takes line 1 and strips it, so it would accept a two-line file.
  - Alternatives: `first_line()` (rejected, above).
- R2. Lock form match.
  - Decision (changed by D15, Inspect F3): the command matches when it equals the test, or when it is `bash <W>` followed by exactly ` -- bash -c '` + the test with each `'` written as `'\''` + `'`, where `<W>` (quotes stripped) resolves to `LOCK` the way `bash_ok()` resolves its first word (contract C2).
  - Rationale: D3 fixes the form. A text compare with the single-quoted inner part means the outer shell expands nothing, so the inner `bash -c` gets the stored text unchanged. Any redirect, pipe, `;`, `&`, flag or extra word is a mismatch.
  - Alternatives: shell words through `shell_tokens` (rejected by D15: a double-quoted inner part has the same words but the outer shell expands `$` and backticks in it). A text compare with `shlex.quote` (rejected: it leaves a plain word unquoted, so it does not give the brief's `'<test>'` form).
  - Limit: a plugin root path with white space in it never matches the lock form (`\S+`); the exact form still works.
- R3. A never-list non-commit command writes a `dropped` line with rule `not-test`.
  - Decision: every non-commit Bash command that gets no request writes `not-test` (empty detail). A commit that the never list stops keeps rule `never-list` as today.
  - Rationale: FR-008 says "a non-commit command that FR-005 keeps out", and FR-005 keeps out never-list commands too. One rule for all non-commit drops is the smallest code. The line holds only the command text, which the pane dialog shows anyway.
  - Alternatives: no line for a never-list non-commit, as today (rejected: FR-008 wording).
- R4. Commit segment rule.
  - Decision: after the existing loop over segments in `commit_check()`, the first segment whose first word is not exactly `git` drops the request with rule `segment` and that word as the detail. The loop stays as it is.
  - Rationale: FR-009 says "`git` as its first word", so `./git` (a script the worker could write) fails it. An absolute `/usr/bin/git` is already stopped by the path check in `bash_ok()`. After the loop, `commit-never`, `unjudgeable`, `git-word` and `flag` fire first, so `DROPS` and `test_comment_quotes_do_not_hide_a_commit_command` keep their rules (F-d).
  - Alternatives: the check inside the loop (rejected: it changes the rule of existing pins). `is_git()` path form (rejected: FR-009 wording).
- R5. `answer` refusal.
  - Decision: only when the chosen key is a one-time yes (`y` is set), `answer` runs `find_worker`, then `rx "[ ! -e $Q/.stratum/approve ] && [ ! -L $Q/.stratum/approve ]"`. A non-zero exit refuses the key with the contract C6 line.
  - Rationale: FR-010. The "No" key and `--text` do not reach the check. An exit-status check fails closed on a real error, and the fake `ssh` (F-g) keeps AN14 as it is. `find_worker` fails closed: no worker found means no key.
  - Alternatives: a check on the pane's cwd (rejected: `find_worker` is the code's way to find a worktree).
- R6. `goal` check.
  - Decision: right after `find_worker`, when `rx "[ ! -e $Q/.stratum/approve ] && [ ! -L $Q/.stratum/approve ]"` fails, `goal` compares `$(rx "cat -- $Q/.stratum/approve/test")` with `--test` and stops with the contract C6 line on any difference, a missing file included.
  - Rationale: FR-003 and D1. Same exit-status rule as R5, so the remote `goal` pin with the fake `ssh` stays green.
- R7. FR-006 negative control.
  - Decision: a repeatable test, case TL9 in `tests/test_approve_hook.py`. It copies the hook to a temp plugin folder (as `test_never_strips_a_plugin_root_under_dot_claude` does), replaces `def lock2(data, cwd):\n` with the same line plus `    return False\n` (asserting one match), and runs every TL8 pin against the copy: no deny. The same pins against `hooks/st-approve.py`: deny.
  - Rationale: the user's condition in D12 asks for a test that goes red when the guard is removed. A test runs on every build; a quickstart step runs once.
  - Alternatives: a quickstart step (rejected, above).
- R8. Brief line for FR-011 names the test command of the round.
  - Decision: the new Facts line points at the test command in the `/goal` condition, not at the round 1 Facts line.
  - Rationale: `followup` writes a round header but no new Facts, so after a follow-up the `- Test command:` fact is the round 1 command. The `/goal` prompt holds the current `--test` (`goalp`).
- R9. Live trace (SC-003) uses a hand-started worker and `adopt`.
  - Decision: the worker session is started by the user as `claude --plugin-dir /home/hyuse/Desktop/stratum-161_p3` in a herdr pane, then registered with `adopt --autonomous --task --test`. The trace's pass line needs the `dropped` `not-test` line, which only the new hook writes.
  - Rationale: a `start` worker loads the installed plugin (F-h), so its PermissionRequest hook would be the old one. The hand session runs in default permission mode, so each command that is not on an allow rule prompts.
  - Alternatives: `start` (rejected, F-h).
- R10. The hook does not check whether `.stratum/approve/test` is a symlink.
  - Decision: no symlink check in the hook. `followup` refuses to write through a symlink, as it does for `owns`.
  - Rationale: a worker can make that symlink only by getting past lock 2, and then it can write the file itself (D19 limit). A check adds code and no guard.
- R11. FR-004 for `adopt` joins the existing one-line check, with its message. That check also refuses `(` and `)`, as it does for `start`.
- R13. Lock 2 for split names, real paths and `$'` (D14, D16, D17, D18, D19, D20, Inspect F1).
  - Decision: lock 2 also splits each Bash word on `/`, `{`, `}` and `,`, and denies when one piece names `.stratum` and one piece names `approve`, `autonomous` or `worker`, by equality or by a glob piece; a glob piece with no letters counts only right after a `.stratum` piece in the same word (D17). It also resolves each word with `os.path.realpath(os.path.join(cwd, w))` and denies when `locked_path()` is true (D16 a). It denies any command whose raw text holds `$'` and that has a piece naming `.stratum` (D18, replaces the `$'`-as-quote step of D16). Contract C3b.
  - Rationale: probes of the base hook showed no deny for `cd .stratum && echo x > approve/test`, `echo x > .stratum/appr*/test`, `echo x > .stratum/{approve,x}/test`, `ln -s .stratum s && echo x > s/approve/test`, `echo x > approve/test` with cwd `<wt>/.stratum`, `echo x > s/approve/test` with `s` a symlink to `.stratum`, `echo x > .stratum/$'approve'/test`, `echo x > .stratum/$'\x61pprove'/test`, `echo x > .stratum/$'\141pprove'/test` and `ls .stratum/*`. With O3 (D12) a write to the stored test makes any command the approved test, so these must be denied. A draft of the rule, run in a scratch copy, denied all of them and let `ls .stratum`, `cat .stratum/state.json`, `bash tests/test_st_worker.sh`, `grep -r approve src`, `ls src/*`, `cat .stratum/state.json && ls src/*` and `printf $'a\tb\n'` through. In the same scratch copy, `tests/test_approve_hook.py` failed the same 59 subtests with and without the draft (12 methods name the real plugin path, so they cannot run against a copy).
  - Alternatives: OS-level isolation (rejected for now: the existing lock-2 ponytail says to move there only if workers turn hostile). O8, keep the code and widen the limit text (rejected by D16). O9 and O10 (rejected by D17). O13, decode the escapes inside `$'...'` (rejected by D18). O15, deny any `$'` in a worker command and any brace in a word that names `.stratum` (rejected by D19).
  - Known limit (D19, D20): lock 2 is a text check, not a wall. Shell tricks get past it, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall.
- R12. Existing pins that change. Hook: `make_approve` gets a `test` argument with default `bash tests/x.sh\n`; `test_non_ascii_command_is_sent_under_cp1252`, `test_test_runners_are_sent`, `test_test_lock_from_the_plugin_root_is_judged_by_its_rest` and `test_quoted_hash_commit_and_commented_command_are_sent` change as tasks.md T002 says. Worker: `adoptusage` and each `adopt ... --autonomous --task` call gain `--test`. Docs: W15, W3b and K15 items, `#153 adopt` in `tests/test_on_demand.sh`.
