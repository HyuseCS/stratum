---

description: "Task list for 036 goal loop batch 2"
---

# Tasks: Goal loop batch 2 (issue #160 S-P3, S-P7, owns parse fix, scratch-repo allow rule)

**Input**: `specs/036-goal-loop-batch2/` (spec.md, decisions.md, plan.md, research.md, data-model.md, contracts/interfaces.md, quickstart.md)

**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command. A test task's `Test:` line is the green command, and its red set follows in words.

**Red form**: in the red state the test file exits 1. Each red set is written in words after its task's `Test:` line, so no `Test:` line is a red check. No `Test:` command holds `(` or `)`, so each one also passes `st-worker.sh --test`. The sets assume a green base: run the file once before the test task and stop if it is not green. The sets are worked out from the code, not run: if a red run shows another set, stop and report it, do not change the set to fit.

**Exact strings**: contracts C1 to C9 in `contracts/interfaces.md`, shapes E1 to E4 in `data-model.md`. Tests and code use them word for word.

**Case IDs**: each new row label starts with its case ID and a space. Grep that each new ID is unused first. SP, OL, M26 to M31, K33 to K36, W54, W55, T7 RV, T7 RU, T7 RW, T7 RS and the `test_scratch_` methods are free today.

**Pins**: each new prose pin in `tests/test_worker_rules.sh` has 5 words or fewer and sits on exactly one line of its file, so `tests/test_pin_unique.sh` passes.

**Worker task files**: put each task's Owns paths on a line of their own that starts with `Owns:` (G1). The parser before and after T008 reads that form.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[lock]**: none in this feature; each test file uses its own `mktemp` folder
- **[screen]**: none; the feature makes no page or view

## Phase 1: Setup

None. No new file, dependency or config.

## Phase 2: Foundational

None.

---

## Phase 3: User Story 1 - A stuck or overlong pane worker stops its monitor round (Priority: P1)

**Goal**: FR-001 to FR-005.

**Independent Test**: the SP rows in `tests/test_st_worker.sh`, and M6, M26 to M31, K33 to K36 in `tests/test_worker_rules.sh`.

- [X] T001 [P] [US1] Write the S-P3 tests in `tests/test_st_worker.sh`, next to QB1 to QB3.
  - Fake clock (research R10): save the real path with `STUB_REAL_DATE=$(command -v date)` before the stubs, and export it the way `STUB_REAL_GIT` is passed. Add `$tmp/bin/date`: when `$1` is `+%s`, there is no second argument and `ST_FAKE_NOW` is set, print `$ST_FAKE_NOW`. In every other case, `exec "$STUB_REAL_DATE" "$@"`.
  - Each SP row starts with `mk; states working` unless it says otherwise. Run `reset` right before each run whose `agent wait` calls are counted, because the call log keeps the calls of earlier runs.
  - Existing rows: add `"$bt.progress"` to the `rm -f` of the QB1 and QM4 setup lines, and `rm -f "$bt.progress"` to the QB2 setup line. QB1, QB2 and QM4 keep their checks as they are.
  - SP1 (FR-001): `mk; states working`, `STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004`: exit 3; exactly one line matches `^progress\t[0-9a-f]{16}$`, and it is the line right before `state\tworking\tworker-t004\t<pane>`; 54 `agent wait` calls.
  - SP2 (FR-002, scenario 1): `mk; rm -f "$bt" "$bt.progress"`, then three runs of `wait T004 --beat "$bt"` with the SP1 stubs, with no `mk` between them, and `states working` before each run. The exits are 3, 3, 8. After run 1, `$bt.progress` is `<d> 1`. After run 2 it is `<d> 2`, with `<d>` the digest of the progress lines. Run 3 prints `progress\t<d>`, `state\tstalled\tworker-t004\t<pane>` and a `pane text:` line, the file is gone, and run 3 made exactly 54 `agent wait` calls.
  - SP3 (scenario 2): `mk; states working`, then `git init -q "$(wt)"` and an empty commit there with `-c user.name=t -c user.email=t@t`. Run 1 as SP2. Then one more empty commit in `$(wt)`, `states working`, run 2: exit 3, its progress digest differs from run 1, and `$bt.progress` is `<new digest> 0`.
  - SP4 (scenario 3): `mk; states working`, `$tmp/pane.txt` holds `✻ Working… (12s · esc to interrupt)` and `1234 tokens`. Run 1 with `--beat`. Then `$tmp/pane.txt` holds `✻ Working… (57s · esc to interrupt)` and `5678 tokens`, `states working`, run 2: the same progress digest, and `$bt.progress` ends in ` 2`.
  - SP5 (edge, no `--beat`): `rm -f "$bt.progress"`, three runs of `wait T004` with the SP1 stubs: each exits 3, none prints `state\tstalled`, and `$bt.progress` does not exist.
  - SP6 (FR-003, scenario 4): `ST_FAKE_NOW=2000000000`, `wait T004 --beat "$bt" --deadline 2000000000`, then again with `--deadline 1999999999`: each exits 9, prints `state\tbudget\tworker-t004\t<pane>` and a `pane text:` line, and makes no `agent wait` call (`cnt "^agent\twait\t"` is 0).
  - SP7 (scenario 5): `ST_FAKE_NOW=2000000000`, `--deadline 2000000060`, the SP1 stubs: exit 9, `state\tbudget`, exactly 6 `agent wait` calls, no `progress` line.
  - SP8 (control): `ST_FAKE_NOW=2000000000`, `--deadline 2000000600`, the SP1 stubs: exit 3, `state\tworking`, 54 `agent wait` calls.
  - SP9 (edge): `--deadline` with `12x`, an empty value, `-5` and `1234567890123456789` (19 digits): each exits 2 with a `usage:` line and no herdr call.
  - SP10 (edge, symlink): `$tmp/sp-target` holds `keep`, `ln -s "$tmp/sp-target" "$bt.progress"`, run with `--beat` and the SP1 stubs: exit 3; `$tmp/sp-target` still holds `keep`; `$bt.progress` is a regular file, not a symlink, and matches `^[0-9a-f]{16} 1$`.
  - SP11 (edge, junk): `$bt.progress` holds `junk`: exit 3, the file matches `^[0-9a-f]{16} 1$`.
  - SP12 (write failure): `$bt.progress` is a folder that holds a file: exit 1, and `$out` is `Cannot write the stall count file $bt.progress.`
  - SP13 (saved machine): `rmk; states working`, the SP1 stubs, `rrun bash "$script" wait T004 --machine laptop`: exit 3, one `progress` line, and a line of `$tmp/ssh` holds `rev-parse HEAD`.
  - Added by the US1 review fix (665669a): SP14 (an edited untracked file), SP15 (an edited tracked file) and SP16 (an untracked file listed after a broken untracked symlink) each give a new digest and `<new> 0`.
  - Red at base: SP1, SP2, SP3, SP4, SP6, SP7, SP8, SP10, SP11, SP12, SP13. Guard: SP5, SP9 (`--deadline` is a usage error at base too), QB1, QB2, QM4 and every other row.
  - Owns: `tests/test_st_worker.sh`. Test: `bash tests/test_st_worker.sh`. Red before T002, with the set `SP1 SP10 SP11 SP12 SP13 SP2 SP3 SP4 SP6 SP7 SP8`.
- [X] T002 [US1] Build S-P3 in `scripts/st-worker.sh` (contracts C1, C2, data-model E1, E2).
  - Parse `"wait --deadline"` as C1, and add `dl` to the `unset proj envn issue bf record scr apane` line before the flag loop. Update the usage text (C1).
  - `st()`: add `budget` to the `stopped | unsent) panetext ;;` case. Add a `stalled)` case that prints `pane text:` and then `$PT` when it is not empty, with no new pane read.
  - New small function `digest()`, called directly and never in `$(...)`, so its variables stay set: one `paneread` (which sets `PT`), normalize a copy as E2, read the worktree with one `rx` call as research R5 says, with `|| :`, and set `D` to the first 16 hex of the sha256. At a bound, `PT` is read once: the digest and the stall report use the same snapshot.
  - `wait`, after `find_worker`: when `dl` is set and `$(date +%s)` is at or past `10#$dl`, run `look; st budget; exit 9`. Else, when the seconds left are fewer than `bound`, set `bound` to them and mark the bound as cut. Set `cap=$(((bound * 1000 + slice - 1) / slice))` and replace the fixed `54` with `$cap`. Compute `end` after the cut.
  - With `--beat`, before the loop: when the count file is not valid (E1), write `<digest> 0` (E1 write rule: `rm -f -- <path> 2>/dev/null || :`, then the write; a failed write runs `fail "Cannot write the stall count file $bf.progress."`).
  - At the bound: when cut, run `look; st budget; exit 9`. Else run `look`, then `digest`, print `progress<TAB>$D`, then apply the E1 table. When the count reaches 3, remove the file and run `st stalled; exit 8`; `st stalled` prints the `PT` that `digest` read. SP2 counts no pane reads, so its checks stay as written. Else write the new count and run `st working; exit 3`.
  - Keep `bound=540`, `resume`, `slice` and their `ponytail:` comments. Add no other comment.
  - Before commit: the NC rows still pass, and no new line matches an NC `sed` pattern.
  - Test: `bash tests/test_st_worker.sh`.
- [X] T003 [P] [US1] Write the FR-004 and FR-005 pins in `tests/test_worker_rules.sh`.
  - In the M6 report line list, replace `"end: finished | stopped | gone | needs you"` with `"end: finished | stopped | gone | needs you | stalled | budget"`.
  - In the section table (the rows `M4|Always up|...`), add `M26|Loop|end with \`stalled\``, `M27|Loop|end with \`budget\``, `M28|Loop|send nothing to the worker`, `M29|Loop|--deadline <run deadline>`, `M30|Inputs|your run deadline (epoch seconds)`.
  - In the file table (the rows `M1|skills/st-worker/SKILL.md|...`), add `M31|agents/st-monitor.md|pane text that \`wait\` printed`, `K33|skills/st-worker/SKILL.md|plus 6 hours`, `K34|skills/st-worker/SKILL.md|past the run deadline`, `K35|skills/st-worker/SKILL.md|close the worker for it`, `K36|skills/st-worker/SKILL.md|the new deadline the user`.
  - Red at base: M6 report line `end: finished | stopped | gone | needs you | stalled | budget`, M26 to M31, K33 to K36. Guard: every other row, M7 included.
  - Owns: `tests/test_worker_rules.sh`. Test: `bash tests/test_worker_rules.sh`. Red before T004, with the set `K33 K34 K35 K36 M26 M27 M28 M29 M30 M31 M6`.
- [X] T004 [US1] Edit `agents/st-monitor.md` with contract C3 D1 to D6, and `skills/st-worker/SKILL.md` with contract C4 S1 and S2. Keep each sentence that an `items` row reads in one piece (K15, M2, M5, M8a, T1a and the others). Test: `bash tests/test_worker_rules.sh && bash tests/test_pin_unique.sh test_worker_rules.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_state.sh`.

**Checkpoint**: US1 green on its own.

---

## Phase 4: User Story 2 - A review-fix goal ends on a checked REVIEW PASS receipt (Priority: P1)

**Goal**: FR-006, FR-007, FR-008.

**Independent Test**: the T7 rows in `tests/test_goal_check.sh`.

- [X] T005 [P] [US2] Write the S-P7 tests in `tests/test_goal_check.sh`, after the T6 rows. Use `gc` and `gc6`, `refused1`, and `rrun=r-1700000000-abcd`. Helpers: `rh <repo> <base> [<plan>]` prints `{ git -C <repo> diff --no-ext-diff --no-color <base> HEAD --; [ -z <plan> ] || cat <repo>/<plan>; } | sha256sum | cut -c1-64`. `rrec <record file> <verdict> <hash> [<line>...]` appends a record (E3): a blank line first when the file is not empty, then `## review | 2026-12-15T00:00:00Z | sha256 <hash> | <verdict>`, `summary: s` and each line. The record file is `<main>/.stratum/advisor/branch/<slug>.md`. Each repo is `new <name>` plus one commit over `base`.
  - RV1: `APPROVED` at the current hash: rc 0, last line `REVIEW PASS $rrun <HEAD sha>`.
  - RV2: `REVISE` with `- [MEDIUM] a: b Evidence: c` and `- [LOW] a: b Evidence: c`: the receipt.
  - RV3: RV1, then one more commit: rc 1, last line `REVIEW FAIL $rrun stale`, no `REVIEW PASS` line.
  - RV4: `REVISE` with a `- [HIGH] ...` line: `open-high`. RV4b: `- [CRITICAL] ...`: `open-high`. RV4c: `- [INFO] x`: `open-high` (research R6).
  - RV5: no record file: `no-record`. RV5b: the record file is a symlink to a valid record: `no-record`. RV5c: `.stratum/advisor` is a symlink to a folder that holds a valid record: `no-record`. RV5d: the file has only a `## plan | ...` record: `no-record`.
  - RV6: `BLOCKED`: `blocked`. RV6b: `BLOCKED, user continued`: `blocked`. RV6c: verdict `MAYBE`: `verdict`.
  - RV7: an unstaged change to `f.py`: `tree`. RV7b: only `.stratum/state.json` changed, with an `APPROVED` record: the receipt.
  - RV8: `APPROVED`, then a newer `REVISE` with `- [HIGH] ...`, same hash: `open-high`. RV8b: the reverse order: the receipt.
  - RV9: a committed plan file `p.md`, a record hashed with it, and `review ... "$base" p.md`: the receipt. RV9b: the same record with no plan argument: `stale`. RV9c: plan `q.md` that does not exist: `plan`.
  - RV10 (linked worktree): `git -C "$r" worktree add -q "$tmp/wt10" -b 'feat/x%y'` and a commit there. A record at `$r/.stratum/advisor/branch/feat%2Fx%25y.md`, then `review "$tmp/wt10" ...` run from `$tmp/wt10`: the receipt. RV10b: the same record only at `$tmp/wt10/.stratum/advisor/branch/feat%2Fx%25y.md`: `no-record`.
  - RV11: a base that is not an ancestor of HEAD: `base`. RV11b: detached HEAD: `branch`. RV11c: run from another repo with `<root>` = `$r`: `root`.
  - RV12 (refusals, `refused1` and no `REVIEW ` line): run `q-1700000000-abcd`; base `main`; plan `../x`; plan `/abs`. RV12b: 3 and 6 arguments: rc 2 and a `usage:` line. RV12c: `<root>` is `$tmp/nogit`, a folder that is not a checkout: `refused1` with `refused: root is not an absolute git checkout folder without a backtick`.
  - RV13 (Inspect F10): `pass` with the run `$rrun` (an `r-` run) and otherwise valid arguments still refuses: `refused1`, and no `QUICK ` line.
  - The `hash` reason of contract C5 cannot be reached with a sane input: `base` is already checked as an ancestor, and the plan file is already checked as a regular file. It gets no row.
  - RU1: `needs-user "$r" "$rrun" "<question>"`: rc 0, last line `REVIEW NEEDS USER $rrun head <HEAD sha>: <question>`. RU2: run `x-1700000000-abcd`: `refused1`.
  - RW1: `review-goal "$base"`: rc 0, one line, at most 4000 characters, starting `Condition, judged only on what this conversation shows after this /goal was set.`. It holds the exact `R`, `N` and `A` of contract C6, with the run id taken from the line, which matches `^r-[0-9]+-[0-9a-f]{4}$`. It also holds `Rounds rule: one review, one fix round, one confirming review.` and `"No receipt after 3 reviews. Stop or go on?"`.
  - RW2: `review-goal main`: `R` and `A` hold the 40-character SHA of `main`. RW3: `review-goal "$base" p.md`: `R` and `A` end with ` p.md`.
  - RW4 (refusals, `refused1`): base `nope`; base `-x`; a base that is not an ancestor; detached HEAD; plan `q.md` that does not exist; plan `l.md` that is a symlink; plan `../x`. Added by the US2 review fix (f15c96e): RW4g, a base equal to HEAD (`base is HEAD: nothing to review`). Added in round 2: RW4h, a base whose later commit is reverted, so it has no diff to HEAD (same refusal).
  - RW6 (refusals, `refused1`, each with its exact C5 text): run from `$tmp/nogit`: `refused: not in a git checkout`. A fresh `git init` repo with no commit: `refused: HEAD has no commit`. HEAD set with `git symbolic-ref HEAD refs/remotes/o/x`, as RG21 does: `refused: HEAD is not on a local branch`. `st-goal-check.sh` copied into `$tmp/p\`q/scripts` and run from there, as RG19 does: `refused: plugin folder holds a backtick`. The over-4000-character refusal cannot be reached with a sane input (it needs a root path of over 1000 characters), so it gets no row.
  - RW5 (end to end with the real record writer, research R6): in a fixture repo with one commit over `base`, write an untracked `.stratum/advisor.json` that holds `{"mode": "codex"}`. Put a stub `codex` on PATH (in its own folder of `$tmp`). It reads no file and changes no file in the repo. It writes `{"verdict":"APPROVED","summary":"s","findings":[]}` to the path after its `-o` argument and exits 0. From the repo root, run `HERDR_ENV=0 bash "$root/scripts/st-advisor.sh" review "$base"`, where `$root` is the repo root of the test file. This forces the headless path, so no herdr call, no `st-lock.sh` and no `st-codex-agent.sh` runs. The real `timeout` must be on PATH. The script's own git status snapshot before and after the call must match, so the stub must not touch the repo. Then run `review-goal "$base"` and run its `R` command: the receipt.
  - RW5b: the same, but the stub writes `{"verdict":"REVISE","summary":"s","findings":[{"claim":"c","evidence":"e","location":"f.py:1","severity":"HIGH"}]}`. The `R` command's last line is `REVIEW FAIL <run> open-high`, rc 1.
  - RS1 (FR-008): `skills/st-build/SKILL.md` has exactly one line `## Review-fix goal`, it comes before `## Advisor`, and the lines from it to the next `## ` line hold each non-empty line of contract C7 with `grep -qxF`.
  - Red at base: every RV row except RV13, RU1, every RW row and RS1. Guard: RU2 and RV13 (base refuses both too) and every other row.
  - Owns: `tests/test_goal_check.sh`. Test: `bash tests/test_goal_check.sh`. Red before T006, with the set: every RV row except RV13, every RW row, RS1 and RU1.
- [X] T006 [US2] Build S-P7 in `scripts/st-goal-check.sh` with contracts C5 and C6 and data-model E3: the `review` and `review-goal` forms, `needs-user` for `r-` runs, and the usage text. Reuse `valid_root`, `valid_base`, `valid_path`, `no_link`, `same_root`, `on_branch`, `clean_tree` and `g`. Add the section of contract C7 to `skills/st-build/SKILL.md`, right before `## Advisor`. Do not change `scripts/st-advisor.sh`. Test: `bash tests/test_goal_check.sh && bash tests/test_advisor_rules.sh && bash tests/test_state.sh && bash tests/test_verify.sh && bash tests/test_lane_steps.sh && bash tests/test_on_demand.sh && bash tests/test_lock_rules.sh && bash tests/test_worker_rules.sh && bash tests/test_risk_rules.sh && bash tests/test_screen_rules.sh`.

**Checkpoint**: US2 green on its own.

---

## Phase 5: User Story 3 - Only a real Owns line starts the Owns list (Priority: P1)

**Goal**: FR-009. Runs after Phase 3 (same files).

**Independent Test**: OL1 to OL3 in `tests/test_st_worker.sh`, W54 and W55 in `tests/test_worker_rules.sh`.

- [X] T007 [P] [US3] Write the G1 tests. In `tests/test_st_worker.sh`, next to B6, with `fresh; autoset "$sid"` and `CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task <file> --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous`, as B6 does:
  - OL1 (scenario 1): the task file holds `TASK BODY`, the line ``Note: a task Owns: line lists `docs/prose.md` `` and the line ``Owns: `src/a.py`.``: exit 0, and `$lw/.stratum/approve/owns` is exactly `src/a.py`.
  - OL2 (scenario 2): the line ``  Owns: `a.sh`.`` with two leading spaces: exit 0, owns is `a.sh`.
  - OL3 (scenario 3): only the line ``- [ ] T1 [P] Do it. Owns: `a.sh`. Test: x``: exit 1, `$out` is `The task has no Owns: paths. Autonomous mode needs them.`, no herdr call.
  - In `tests/test_worker_rules.sh`, in the file table, add `W54|skills/st-worker/SKILL.md|a line of their own` and `W55|skills/st-worker/SKILL.md|gives no paths`.
  - Red at base: OL1, OL3, W54, W55. Guard: OL2, B4, B6 and every other row.
  - Owns: `tests/test_st_worker.sh`, `tests/test_worker_rules.sh`. Test: `bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh`. Red before T008, with the sets `OL1 OL3` (st-worker) and `W54 W55` (worker rules).
- [X] T008 [US3] Build G1. In `scripts/st-worker.sh` `owns()`, change the start pattern `!f && /Owns:/` to `!f && /^[[:space:]]*Owns:/`, and change nothing else in the function. In `skills/st-worker/SKILL.md`, add contract C4 S3. Test: `bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh && bash tests/test_pin_unique.sh test_worker_rules.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_state.sh`.

**Checkpoint**: US1 and US3 green.

---

## Phase 6: User Story 4 - Git in the session's own scratchpad does not ask (Priority: P2)

**Goal**: FR-010, FR-011.

**Independent Test**: the `test_scratch_` cases in `tests/test_git_guard.py`.

- [X] T009 [P] [US4] Write the scratch rule tests in `tests/test_git_guard.py`.
  - `run_guard` gets optional `cwd=None, session=None, env=None, no_cwd=False, proc_cwd=None`. With `session` set, the payload has `"session_id": session`. With `cwd` set, the payload `cwd` is that folder. With `no_cwd`, the payload has no `cwd` key. `proc_cwd` is the folder that the guard process starts in (`subprocess.run(cwd=...)`). `env` is applied over the copied environment, and a `None` value removes that key. For the scratch rows (any call with `session` set), `run_guard` first removes every key that starts with `GIT_` from the copied environment, then applies `env`. The Bash tool sets `GIT_EDITOR=true` in the shell that runs the tests, and the live hook process does not have it (read from `/proc`, Inspect pass 7 F1). Existing calls do not change.
  - Fixture: `SID = "1d683a19-7e48-4e95-9275-8618e1bdaf4b"` and the folder name `227096066002` written as a literal (the G12 pin). A fake root `<root>` = `os.path.realpath(<self.tmp.name>/t)`, so each `-C` value is already its own realpath (G20 item 1), run with `env={"CLAUDE_CODE_TMPDIR": <root>}`. `scratch = <root>/claude-<os.getuid()>/s/227096066002/scratchpad`. A repo `<scratch>/r` with one commit, made through `git_env`. Never touch the real temp folder.
  - Rows (commit mode `ask` unless named):
    - `test_scratch_commit_dash_c` (scenario 1): `git -C <scratch>/r commit -m 'fix: x'`, with cwd `self.repo`: `(None, "")`.
    - `test_scratch_cwd_form_asks` (G19, the form without `-C` is dropped): cwd `<scratch>/r`, `git commit -m 'fix: x'`: `ask`.
    - `test_scratch_unparsed_line_asks` (scenario 2, G18): cwd `<scratch>/r`, the one line `git commit -m 'fix: x' && echo it's`: `ask`. Today's guard answers this line with `ask` and the reason `The git guard could not parse the command.` (probed in this checkout). A line the guard cannot parse is never lifted.
    - `test_scratch_two_lines_asks`: cwd `<scratch>/r`, `"git commit -m 'fix: x'\necho it's"`: `ask`.
    - `test_scratch_non_git_segment_asks` (G21 item 1): cwd `self.repo`: `true && git -C <scratch>/r commit -m 'fix: x'`: `ask`.
    - `test_scratch_substitution_asks` (Inspect pass 2 F4): with `ask` for `reset_hard`: `git -C <scratch>/r reset --hard "$(true)"`: `ask`.
    - `test_scratch_config_flag_asks` (pass 2 F5): `git -C <scratch>/r -c core.fsmonitor=x commit -m 'fix: x'`: `ask`.
    - `test_scratch_assignment_asks` (pass 2 F5): `PATH=/x git -C <scratch>/r commit -m 'fix: x'`: `ask`.
    - `test_scratch_no_cwd_asks` (pass 2 F9): `no_cwd=True`, `proc_cwd=<scratch>/r`, `git -C <scratch>/r commit -m 'fix: x'`: `ask`. The target is covered, so only the missing `cwd` stops the lift. The rule never uses `os.getcwd()`.
    - The pass 3 rows below each start from a covered `-C <scratch>/r` target, so each one fails for its own reason. `<p>` is `<self.repo>/sub`. Use `ask` for `reset_hard`.
      - `test_scratch_brace_options_asks`: `git -C <scratch>/r -{-git-dir=<p>/.git,-work-tree=<p>} reset --hard`: `ask`.
      - `test_scratch_namespace_brace_asks`: `git -C <scratch>/r --namespace {x,-C,<p>,push,origin,main,--repo} rebase`: `ask`.
      - `test_scratch_exec_path_asks`: `git -C <scratch>/r --exec-path=<scratch> commit -m 'fix: x'`: `ask`.
      - `test_scratch_config_env_asks`: `git -C <scratch>/r --config-env=x=Y commit -m 'fix: x'`: `ask`.
      - `test_scratch_git_dir_covered_asks`: `git -C <scratch>/r --git-dir=<scratch>/r/.git commit -m 'fix: x'`: `ask`. The target is covered, and it still asks.
      - `test_scratch_ansi_quote_asks`: `git -C <scratch>/r commit $'--no-verify' -m 'fix: x'`: the decision is not `None`, so it is never lifted.
      - `test_scratch_dollar_subject_asks`: `git -C <scratch>/r commit -m "fix: cost $5"` (double quotes): `ask`. Under G21 a `$` inside single quotes is a plain character, so this row uses double quotes.
      - `test_scratch_load_error_asks`: copy only `hooks/st-git-guard.py` into a new temp folder, with no `st-approve.py` beside it, and pass that copy as `guard=`. Then `git -C <scratch>/r commit -m 'fix: x'`: `ask`.
      - `test_scratch_git_dir_env_asks`: `env={"CLAUDE_CODE_TMPDIR": <root>, "GIT_DIR": "<scratch>/r/.git"}`, `git -C <scratch>/r commit -m 'fix: x'`: `ask`.
    - The pass 4, 5 and 6 rows below (G21, G22) each use covered targets, and each asks at base too. `<p>` is `<self.repo>/sub`. `<o>` is an outside repo made with `git init` in `<self.tmp.name>/o`, with one commit and a folder `<o>/inner`. Each row that changes a repo uses its own scratch repo, so `<scratch>/r` stays clean. Use `ask` for `reset_hard` and `branch_delete`.
      - `test_scratch_two_commands_asks` (G21 item 1, one command only): `git -C <scratch>/r add f && git -C <scratch>/r commit -m 'fix: x'`: `ask`.
      - `test_scratch_symlink_branch_asks` (G21 item 1): in `<scratch>/r`, `main` has a folder `d/`, and branch `b` has `d` as a tracked symlink to `<p>`. `git -C <scratch>/r checkout -q b && git -C <scratch>/r/d reset --hard`: `ask`.
      - `test_scratch_newline_in_dir_asks` (G21 item 1): a scratch repo `<scratch>/x ; ` and a symlink `<scratch>/x` plus a newline that points to `<p>`. `git -C '<scratch>/x` plus a real newline plus `' reset --hard`: `ask`.
      - `test_scratch_paren_group_asks` (G21 item 1, pass 5 F3): `git -C <scratch>/r commit -m 'fix: x' x(|)git` and `git -C <scratch>/r commit -m 'fix: x' x(git -C <scratch>/r status|)git -C <scratch>/r status -n`: each a decision that is not `None`.
      - `test_scratch_relative_dir_asks` (G21 item 2): cwd `<scratch>`, `git -C r commit -m 'fix: x'`: `ask`.
      - `test_scratch_dotdot_asks` (G21 item 2, pass 5 F1): a scratch repo `<scratch>/r3` with a symlink `d` to `<o>/inner`. `git -C <scratch>/r3/d/.. reset --hard`: `ask`.
      - `test_scratch_subfolder_asks` (G21 item 2): a real folder `<scratch>/r/sub` with one file. `git -C <scratch>/r/sub commit -m 'fix: x'`: `ask`.
      - `test_scratch_self_symlink_asks` (G21 item 2): a scratch repo `<scratch>/r4` with a tracked symlink `self` that points to `<scratch>/r4`. `git -C <scratch>/r4/self commit -m 'fix: x'`: `ask`.
      - `test_scratch_git_symlink_asks` (G21 item 3, pass 5 F2): a scratch repo `<scratch>/r5` whose `.git/refs/heads` is replaced by a symlink to `<o>/.git/refs/heads`. `git -C <scratch>/r5 branch -D x`: `ask`. `git -C <scratch>/r5 reset --hard`: `ask`.
      - `test_scratch_gitfile_asks` (G21 item 3): `git init -q --separate-git-dir <scratch>/gd <scratch>/g`, so `<scratch>/g/.git` is a file. `git -C <scratch>/g commit -m 'fix: x'`: `ask`.
      - `test_scratch_quoted_pipe_asks` (G22 item 1; was `test_scratch_quoted_pipe_lifted`): `git -C <scratch>/r commit -q -m 'fix: a | b'`: `ask`. `git -C <scratch>/r commit -m 'fix(scope): x'`: `ask`.
      - `test_scratch_punct_quote_asks` (G22 item 1, pass 6 F1): `git -C <scratch>/r commit '|' --no-verify -m 'fix: x'` and `git -C <scratch>/r commit '' --no-verify -m 'fix: x'`: each a decision that is not `None`.
      - `test_scratch_rebase_exec_asks` (G22 item 2, pass 6 F2): `git -C <scratch>/r rebase -x 'true' main`: `ask`. `git -C <scratch>/r merge -s ours main`: a decision that is not `None`.
      - `test_scratch_git_env_asks` (G22 item 3): `env={"CLAUDE_CODE_TMPDIR": <root>, "GIT_CONFIG_PARAMETERS": "'core.fsmonitor=x'"}`, `git -C <scratch>/r commit -m 'fix: x'`: `ask`. The same command with `env={"CLAUDE_CODE_TMPDIR": <root>, "GIT_EDITOR": "true"}`: `ask`.
    - `test_scratch_unparsed_with_dash_c_asks`: cwd `<scratch>/r`, `git -C <scratch>/r commit -m 'fix: x' && echo it's`: `ask`. `test_scratch_unparsed_with_cd_asks`: `cd <scratch>/r && git commit -m 'fix: x' && echo it's`: `ask`.
    - `test_scratch_unparsed_lists_ask` (Inspect F3): cwd `<scratch>/r`. Each of `git config --global a.b "$(echo "c")"`, `git worktree remove x; echo it's` and `git -c alias.x=status x "$(echo "c")"` gives a decision that is not `None` (`ask` or `deny`; never lifted).
    - `test_scratch_subshell_cd_asks` (Inspect F1): cwd `self.repo`, with `ask` for `reset_hard`: `(cd <scratch>/r); git reset --hard`: `ask`.
    - `test_scratch_false_cd_asks` (Inspect F1): cwd `self.repo`: `false && cd <scratch>/r; git commit -m 'fix: x'`: `ask`.
    - `test_scratch_pipe_cd_asks` (Inspect F1): cwd `self.repo`: `cd <scratch>/r | true; git commit -m 'fix: x'`: `ask`.
    - `test_scratch_export_git_env_asks` (Inspect F2): with `ask` for `clean`: `export GIT_WORK_TREE=<self.repo>/sub; git -C <scratch>/r clean -fdx`: `ask`.
    - `test_scratch_unresolved_target_asks` (Inspect F4): cwd `<scratch>/r`, with `ask` for `reset_hard`: `R=<self.repo>/sub; git -C "$R" reset --hard`: `ask`.
    - `test_scratch_eval_cd_asks` (Inspect F5): cwd `<scratch>/r`: `eval 'cd <self.repo>/sub'; git commit -m 'fix: x'`: `ask`.
    - `test_scratch_outside_repo_asks` (scenario 3): `git -C <self.repo>/sub commit -m 'fix: x'`: `ask`.
    - `test_scratch_symlink_out_asks` (scenario 4): `<scratch>/link` points to `<self.repo>/sub`, `git -C <scratch>/link commit -m 'fix: x'`: `ask`.
    - `test_scratch_push_asks` (scenario 5): `git -C <scratch>/r push`: `ask`. `git -C <scratch>/r fetch origin main:main`: `ask`.
    - `test_scratch_outside_worktree_asks` (scenario 6): commit in `<self.repo>/sub`, `git -C <self.repo>/sub worktree add -q <scratch>/wt -b w`, then `git -C <scratch>/wt commit -m 'fix: x'`: `ask`.
    - `test_scratch_other_session_asks` (scenario 6): a repo in `<root>/claude-<uid>/s/000000000001/scratchpad/r`, `git -C <that repo> commit -m 'fix: x'`: `ask`.
    - `test_scratch_denies_stay` (scenario 7): with commit mode `auto`, `git -C <scratch>/r commit -m 'fix: x' -m 'Co-Authored-By: a <a@b.c>'`: `deny`. `git -C <scratch>/r commit --no-verify -m 'fix: x'`: `deny`. `git -C <scratch>/r add -A`: `deny`.
    - `test_scratch_no_session_asks`: no `session`: `ask`. `test_scratch_missing_folder_asks`: session `00000000-0000-0000-0000-000000000000`, whose folder does not exist: `ask`.
    - `test_scratch_folder_symlink_asks`: the `scratchpad` path is a symlink to a real folder that holds the repo: `ask`.
    - `test_scratch_tmpdir_fallback`: `env={"CLAUDE_CODE_TMPDIR": None, "TMPDIR": <root>}`: `(None, "")`.
    - `test_scratch_local_asks_lifted`: with `ask` for `reset_hard`, `discard`, `clean` and `branch_delete`: `reset --hard`, `checkout .`, `clean -f`, `branch -D x` and `restore .`, each run as its own single command `git -C <scratch>/r <subcommand>`: `(None, "")`.
    - `test_scratch_other_asks_stay`: `git -C <scratch>/r -c alias.x=status x`; `git --git-dir=<scratch>/r/.git commit -m 'fix: x'`; `GIT_DIR=<scratch>/r/.git git commit -m 'fix: x'`; `env -C <scratch>/r git commit -m 'fix: x'`; `git -C <scratch>/r worktree remove x`: each `ask`.
  - Red at base: the lift rows only: `test_scratch_commit_dash_c`, `test_scratch_tmpdir_fallback`, `test_scratch_local_asks_lifted`. Each lift row is one single command with `-m 'fix: x'` or plain words. Guard: every other `test_scratch_` case (each must-ask row asks at base too) and every existing test.
  - Owns: `tests/test_git_guard.py`. Test: `python3 tests/test_git_guard.py`. Red before T010, with the set `test_scratch_commit_dash_c test_scratch_local_asks_lifted test_scratch_tmpdir_fallback`.
- [X] T010 [US4] Build the scratch rule in `hooks/st-git-guard.py` with contract C8 and data-model E4. Add a scratchpad function with the `ponytail:` marker of C8, a covered-folder function that uses the existing `git()` helper and returns false for a `None` folder, and the C8 `LOCAL` set of 12 subcommands (G22 item 2). In `main()`, read `session_id`, and read the hook input's own `cwd` key: with no key, the rule is off (do not use the existing `or os.getcwd()` value for it). Judge the C8 rule after a full parse: check the gates of C8 items 2 to 4 (item 3: no environment variable whose name starts with `GIT_`), then `re.fullmatch` the raw `command` text against C8 `FORM` (item 5), with the 12-word `LOCAL` list and the quoted word `'[A-Za-z0-9._/=:@,+% -]+'` of G22. Then check item 6 (`p` absolute with no `.`, `..` or `//` part, equal to its realpath and to the realpath of its `--show-toplevel`), item 7 (`--absolute-git-dir` and `--git-common-dir` both `p + "/.git"`, a real `.git` folder, no symlink under it by `os.walk(..., followlinks=False)`), and item 8 (the target resolved and covered). Do not use the `gitdir or cwd` fallback. In the `ValueError` fallback path, lift nothing. When the rule holds and the decision is `ask`, clear it before the output. Do not change `judge()`, the commit form deny or `hooks/st-approve.py`. Add contract C9 to `README.md`, right after the `.stratum/commit-standard` line of the **Git guard** paragraph. `docs/commands.md` does not change (research R9). Owns: `hooks/st-git-guard.py`, `README.md`. Test: `python3 tests/test_git_guard.py && grep -cF "Git in the session's own scratchpad" README.md`.

**Checkpoint**: US4 green on its own.

---

## Phase 7: Polish

- [X] T011 After all lanes merge, run the shared regression set over the merged text. This task changes no file. Test: `grep -cF "Git in the session's own scratchpad" README.md && bash tests/test_worker_rules.sh && bash tests/test_advisor_rules.sh && bash tests/test_risk_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_on_demand.sh && bash tests/test_screen_rules.sh && bash tests/test_inspect.sh && bash tests/test_triage_rules.sh && bash tests/test_research.sh && bash tests/test_advisor_config.sh && bash tests/test_update_rules.sh && bash tests/test_harness_model.sh && python3 tests/test_phase_hook.py && python3 tests/test_model_hook.py`.
- [X] T012 Operator check D3 (G7), gates the first release of this batch: in a live Claude Code session, start one pane worker with its `/goal` set, and have the worker run `echo STALLED` and `echo BUDGET` as Bash commands. Its `/goal` must not end, and the goal judge must keep the worker running. This needs a live session, so no test file runs it. The worker that builds this batch does not run it: it names the check on the Open line of `result.md` in the worktree root as given to the orchestrator, and the orchestrator runs it. The `Test:` below only checks that the text is present; it is not the gate. Test: `grep -qF "Operator check D3" specs/036-goal-loop-batch2/quickstart.md`.
  - Result (2026-12-16, after the 0.27.14 release): passed. Pane worker `worker-d3` on Claude Code 2.1.337 ran `echo STALLED` and `echo BUDGET` as two Bash calls (the transcript shows both, with output `STALLED` and `BUDGET`). The goal judge answered "Goal not yet met… continuing" 9 times, and `/goal` stayed active. Claude Code then paused the goal at its stop-hook block cap of 9.
  - Scratch rule live check (quickstart section 4), same day: passed, read from the session transcript's PreToolUse records. Live `git -C <scratchpad>/r branch -f probe` got no hook decision. Live `git -C /tmp/claude-1000/outside-r branch -f probe` got `ask` ("git branch moves a local branch without a commit."). In auto mode Claude Code settled that `ask` with no dialog, so the hook record, not a dialog, is the proof. The user accepted this proof in place of a live No press. A first control with `reset --hard` was void: the user's plugin option `reset_hard: auto` lifts it in every repo. A `GIT_` variable in the hook's environment, such as `GIT_EDITOR` in the Bash tool, turns the rule off by design (C8 item 3).

---

## Dependencies

- Phase 3 (US1), then Phase 5 (US3): one lane. Both change `scripts/st-worker.sh`, `tests/test_st_worker.sh`, `skills/st-worker/SKILL.md` and `tests/test_worker_rules.sh`.
- Phase 4 (US2) shares no file with any other story: its own lane.
- Phase 6 (US4) shares no file with any other story: its own lane. Its T010 also adds the README line.
- The three lanes (US1 then US3, US2, US4) run at the same time.
- In a phase: T001 and T003 run at the same time. T002 needs T001, and T004 needs T003. T006 needs T005. T008 needs T007. T010 needs T009.
- Phase 7: T011 after all lanes merge. T012 after the build, before the first release.

## Parallel example

```text
Lane A: T001 + T003, then T002 + T004, then T007, then T008
Lane B: T005, then T006
Lane C: T009, then T010
After merge: T011, then T012 before the release
```

## Implementation strategy

MVP: US1 (the issue's F2). Each lane is a test-first pair per part, and each part merges green on its own.

## Notes

- The brief's lane map (US1 S-P3 with the owns fix, US2 S-P7, US3 scratch) maps to the spec's labels as: lane A = US1 + US3, lane B = US2, lane C = US4.
- Open-line item for `result.md`: `docs/harness/model/skills-core.c4:122` names only the goal, ready, pass and needs-user forms of `st-goal-check.sh`. It is outside Owns and stays as it is (Inspect F16). Also on the Open line: the brief's clause "including a command the guard cannot parse" is not built (G18).
- No task edits `hooks/st-approve.py` or `scripts/st-advisor.sh`. A probe showed that `monitor_folder_of` accepts `wait <id> --beat <f> --deadline <n>` in either flag order.
