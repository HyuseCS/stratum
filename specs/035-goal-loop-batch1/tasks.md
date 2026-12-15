---

description: "Task list for 035 goal loop batch 1"
---

# Tasks: Goal loop batch 1 (issue #160 S-P2, S-P4, S-P5, S-P6)

**Input**: `specs/035-goal-loop-batch1/` (spec.md, decisions.md, plan.md, research.md, data-model.md, contracts/interfaces.md, quickstart.md)

**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command. A test task's `Test:` line is the green command, and its red set follows in words.

**Red form**: in the red state the test file exits 1. Each red set is written in words after its task's `Test:` line, so no `Test:` line is a red check. No `Test:` command holds `(` or `)`, so each one also passes `st-worker.sh --test`. The sets assume a green base: run the file once before the test task and stop if it is not green. The sets are worked out from the code, not run: if a red run shows another set, stop and report it, do not change the set to fit.

**Exact strings**: contracts C1 to C8 in `contracts/interfaces.md`. Tests and code use them word for word.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[lock]**: none in this feature; each test file uses its own `mktemp` folder (as `specs/014-prompt-answers/tasks.md` says for `tests/test_st_worker.sh`)
- **[screen]**: none; the feature makes no page or view

## Phase 1: Setup

None. No new file, dependency or config.

## Phase 2: Foundational

None.

---

## Phase 3: User Story 1 - Headless goal judged on a visible PASS line (Priority: P1)

**Goal**: FR-001, FR-002, FR-003.

**Independent Test**: H1 in `tests/test_st_worker.sh` pins the exact prompt and argv.

- [X] T001 [US1] Write the S-P2 tests. In `tests/test_st_worker.sh`: (a) change the `claude` stub's brief-path `sed` from `s/.*; read (.*) first and follow it$/\1/` to `s/.*[;:] read (.*) first and follow it\.?$/\1/`, which matches the old and the new prompt (research R6); (b) in `h1()`, set `hp` to contract C1 with `$testcmd` and `$bp`, so the "H1 claude argv is exactly the contract flags, in order" row pins it, with `--max-turns 30` and the `-k 10 540` timeout row as they are (FR-003); (c) add the C2 line to the "H1 brief facts" row with `grep -qxF --`. In `tests/test_worker_rules.sh` add the row ``W50|skills/st-worker/SKILL.md|ends in a line `PASS` `` (one line, no trailing space). Pin rule for every new skill pin of this feature: 5 words or fewer, on exactly one line of its file, so `tests/test_pin_unique.sh` passes. Red at base: H1 (argv and brief facts rows), NC6 (`nc NC6 h1` runs `h1` on the real script first, and that base run is red), W50. Guard: every other row, the other H1 rows, H5, H9, M5 and M6 included (the stub finds the brief in both prompt forms). Test: `bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh`. Red before T002, with the sets `H1 NC6` (st-worker) and `W50` (worker rules).
- [X] T002 [US1] Build S-P2. In `scripts/st-worker.sh` `headless`: set `HP` to contract C1, and add the C2 line to the Facts `printf '%s\n'` list right after `'- Run the test command exactly as written, as one Bash call.'`. Keep `bound=540`, `turns=30` and their `ponytail:` comments. In `skills/st-worker/SKILL.md`, end the Headless paragraph (it starts `Headless: run`) with the C6 headless sentences on the same line. Test: `bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_state.sh && bash tests/test_on_demand.sh && bash tests/test_pin_unique.sh test_worker_rules.sh`.

**Checkpoint**: US1 green on its own.

---

## Phase 4: User Story 2 - Owns paths: new folders, a deny list, no overlap (Priority: P1)

**Goal**: FR-004 to FR-008. Runs after Phase 3 (same files).

**Independent Test**: B7 to B17, B9c, B9u, B11b to B11d, FU8, FU11, FU12, ADP27, ADP99, ADP100 in `tests/test_st_worker.sh`.

- [X] T003 [US2] Write the S-P4 tests in `tests/test_st_worker.sh`, next to B7/B8, FU8 and ADP27. Keep B7, FU8 and ADP27 as they are (FR-008). Lines are contract C3. B8 to B13 and B11b to B11d run as B4 does (`fresh; autoset "$sid"`, then `CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start ... --autonomous`). ADP99 and ADP100 run as ADP27 does (`CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task <file>`).
  - B8 (flip, FR-004): `Owns: apps/crm/a.ts` with `--autonomous`: exit 0 and `$lw/.stratum/approve/owns` is `apps/crm/a.ts`. Keep the second B8 row (no `--autonomous`, exit 0).
  - B9 (FR-005): one row each for `.git/config`, `src/.stratum/x`, `.claude`, `.githooks/pre-commit`, `.husky/h`: exit 1, `$out` is `Owns path <p> names a protected folder.`, `[ ! -s "$tmp/calls" ]`.
  - B9u (FR-005, any letter case, G13): one row each for `.Claude/x` and `src/.GIT/x`: exit 1, the protected line, no herdr call.
  - B9c (control): `.github/x` and `src/.gitkeep`: exit 0. `.github/x` is red at base, because base `chkowns` refuses a folder that is not in the fixture's base commit.
  - B10 (FR-006, commit): commit a symlink `lnk -> src` in `$repo` with `-c user.name=t -c user.email=t@t`, then one row each for `lnk/a.py` and `lnk/sub/a.py`: exit 1, `Owns path <p>: a parent folder is a symlink.`, no herdr call. Then `git -C "$repo" reset -q --hard "$sha"`, as the H9 rows do.
  - Stubs (G10): the `git` stub of this file fakes only `fetch`, `-C <d> worktree add -q -b`, `-C <d> worktree remove`, `remote get-url` and `-C <d> branch -D`, and passes every other call, `worktree list` included, to the real git. The `ssh` stub with `STUB_SSH_EXEC=1` runs the command with `bash -c` under the same PATH, so a remote `git -C <repo> worktree list --porcelain` also reaches the real git. A worker worktree made by the stubbed `start` is a plain folder, not a git worktree, so these rows add real worktrees with the real git in the test body and remove them after. Helpers: `lwp="$tmp/else where \$x-t005"` (a space and a literal `$x` in the folder name, so a missing `printf %q` breaks the read). `lwt <owns line>` runs `git -C "$repo" worktree add -q "$lwp" -b worker-t005` and writes the line to `$lwp/.stratum/approve/owns`; `lwt` with no argument writes no owns file. `lwtrm` runs `git -C "$repo" worktree remove --force "$lwp"` and `git -C "$repo" branch -q -D worker-t005`, as the ADP20 rows do. The folder is not `<repo parent>/<branch>`, so the rows show that the check finds a worktree by its branch. Add a case `list)` to the `git` stub: with `STUB_GIT_FAIL=list`, a call whose third and fourth arguments are `worktree list` prints `fatal: stub list refused` to stderr and exits 128 (the script's own herdr `worktree list` calls do not go through git).
  - B11 (FR-007, local row): `lwt src/a.py`, run `start "${oargs[@]}"`: exit 1, `Owns path src/a.py is owned by worker-t005.`, `[ "$(cnt "^workspace\tcreate\t")" = 0 ]`, `[ ! -e "$lw" ]`. Then `lwtrm`.
  - B11c (control, live worktree with no owns file): `lwt` with no argument: exit 0. Then `lwtrm`.
  - B11d (local worktree list failure): `lwt src/a.py`, run `start "${oargs[@]}"` with `STUB_GIT_FAIL=list`: exit 1, `$out` is `Cannot list the worktrees on local.`, `[ ! -e "$lw" ]`. Then `lwtrm`.
  - B11b (control, no worktree for the branch): no `lwt`; write `src/a.py` to `$tmp/worker-t005/.stratum/approve/owns` (the `<repo parent>/<branch>` folder): exit 0. Then `rm -rf "$tmp/worker-t005"` (`fresh()` does not remove it).
  - B12 (control): `lwt src/a.pyx`: exit 0. Then `lwtrm`.
  - B13 (third machine skipped): `lwt src/a.py` and a roster with worker-t005 on machine `desk`, branch `worker-t005`: exit 0. Then `lwtrm`.
  - B14 (saved machine, local row): `ax`, `lwt src/a.py`, `axrun`: exit 1, the owned-by line, `[ ! -e "$rrepo/.stratum/autonomous" ]`, `[ ! -e "$rw" ]`. Then `lwtrm`.
  - B15 (saved machine, machine row): after `ax`, make `$rrepo` a real repo (`git -C "$rrepo" init -q`, an empty commit with `-c user.name=t -c user.email=t@t`) and run `git -C "$rrepo" worktree add -q "$rwp" -b rrepo-t005` with `rwp="$tmp/else where \$y-r5"`; write `src/a.py` to `$rwp/.stratum/approve/owns`. Use a roster with worker-t004 on laptop (branch `rrepo-t004`, fifth field `$rrepo`) and worker-t005 on laptop (branch `rrepo-t005`), and run start as `axrun` does with that roster: exit 1, the owned-by line naming worker-t005, no autonomous entry, `[ ! -e "$rw" ]`. Then `rm -rf "$rwp"` (the next `xsetup` removes `$rrepo`).
  - B16 (owns read failure): the B15 setup, with `STUB_SSH_RC=3 STUB_SSH_ON=approve/owns` added to that run: exit 1, `$out` is `Cannot read the Owns list of worker-t005.`, no autonomous entry, `[ ! -e "$rw" ]`.
  - B17 (worktree list failure): the B15 setup, with `STUB_SSH_RC=3 STUB_SSH_ON='worktree list'`: exit 1, `$out` is `Cannot list the worktrees on laptop.`, no autonomous entry, `[ ! -e "$rw" ]`.
  - FU11 (FR-006, worktree): as FU8, with `ln -s "$tmp" "$lw/lnk"` and round `Owns: lnk/a.py`: exit 1, `Owns path lnk/a.py: a parent folder is a symlink.`, `result.md` kept, `never 0 0`.
  - FU12 (FR-005): as FU8 with round `Owns: .claude/settings.json`: exit 1, the protected line, `result.md` kept, `never 0 0`.
  - ADP99 (FR-005): `adoptset; autoset "$sid"`, task `Owns: .husky/h`, `CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task <file>`: `adoptrej` with exit 1 and the protected line.
  - ADP100 (FR-006, worktree): `adoptset; autoset "$sid"; ln -s "$tmp" "$lw/lnk"`, task `Owns: lnk/a.py`: `adoptfail` with exit 1 and the symlink line.
  - In `tests/test_worker_rules.sh` add rows `W51|skills/st-worker/SKILL.md|in any letter case`, `W52|skills/st-worker/SKILL.md|another live worker`, `W53|skills/st-worker/SKILL.md|new folder is fine` (no trailing space; each 5 words or fewer and on one line of the C6 text).
  - Each row label starts with its case ID and a space. Grep that each new ID is unused first (B9 to B17, B9c, B9u, B11b, B11c, B11d, FU11, FU12, ADP99, ADP100 are free today).
  - Red at base: B8, B9, B9c (`.github/x`), B9u, B10, B11, B11d, B14, B15, B16, B17, FU11, FU12, ADP99, ADP100, W51, W52, W53. Guard: B7, B11b, B11c, B12, B13, FU8, ADP27 and every other row.
  - Test: `bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh`. Red before T004, with the sets `ADP100 ADP99 B10 B11 B11d B14 B15 B16 B17 B8 B9 B9c B9u FU11 FU12` (st-worker) and `W51 W52 W53` (worker rules).
- [X] T004 [US2] Build S-P4 in `scripts/st-worker.sh` and `skills/st-worker/SKILL.md`.
  - `chkowns`: keep the glob/absolute/`~`/`./`/`..` line, and add to it a `//` inside the path and a `/./` part (the C3 kept line). Remove the `git cat-file -e "$sha:$d"` line. Then per path, in this order: refuse when `/$p/`, matched without letter case (for example on `${p,,}`), holds `/.git/`, `/.stratum/`, `/.claude/`, `/.githooks/` or `/.husky/` (G13); for each parent prefix, refuse when `git --literal-pathspecs ls-tree --full-tree "$sha" -- <prefix>` prints a line that starts with `120000 ` (research R1); a call that fails refuses with the C3 base line. `chkowns` does not look at the worktree.
  - New small function `chklinks` (G9, research R2): over the `O` that `chkowns` already parsed, for each path with a parent, one `rx` that refuses when a parent prefix under `$WT` is a symlink, with the C3 symlink line. Quote with `printf %q` into locals. Never call `quote()`: `followup` needs the `Q` from `find_worker`.
  - `adopt`: keep the first `chkowns`, and add `[ -z "$auto" ] || chklinks` right after the line `rx "$L" || fail "$(head -1 "$e")"` (research R3).
  - `followup`: call `chklinks` right after its `chkowns`.
  - `start`: with `--autonomous`, after `path="$(dirname "$repo")/$B"` and before `[ -z "$auto" ] || [ -z "$m" ] || autoentry`, loop over `R` (4 fields per row) as research R4 says (G10). Skip `$N`. Find each row's worktree by its branch, with an exact string compare of the whole line against `branch refs/heads/<branch>` in bash (no pattern, no regex, no `awk -v`, which reads backslash escapes): take the `worktree` line of the `git worktree list --porcelain` entry whose `branch` line is `refs/heads/<branch>`. For rows on `${m:-local}`, list with `rx "git -C <repo> worktree list --porcelain"`; for `local` rows while `m` is set, list with `git -C "$MAIN" worktree list --porcelain`. List each machine at most once. No entry: not live, skip. Then read `<that path>/.stratum/approve/owns` with `rx "[ ! -f <f> ] || cat -- <f>"` (local file read for `local` rows while `m` is set). Other rows skip with the `ponytail:` marker from plan.md. Quote every path with `printf %q` into a local before it goes into an `rx` string (the branch field and the listed path are not trusted). A list that fails prints `Cannot list the worktrees on <machine>.`; a read that fails prints `Cannot read the Owns list of <worker>.` Each path in `O` is matched with `grep -qxF -- "$p"` (the `--` keeps a path that starts with `-` from being read as an option); a match prints the owned-by line.
  - `skills/st-worker/SKILL.md`: replace the paragraph that starts ``With `--autonomous`, `start` stops before it makes anything`` with the C6 text, on one line.
  - Before commit: rows that count or place ssh calls (R1, R13, R16, SU3, MD5, and the `sed -n 3p "$tmp/ssh"` row near the `mw` check) still pass; each `NC*` `sed` pattern still deletes exactly one line (no new line matches `must name branch`, `--allowedTools`, `H\+=\(--machine` or the `$WT/.stratum` write patterns).
  - Test: `bash tests/test_st_worker.sh && bash tests/test_worker_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_state.sh && bash tests/test_on_demand.sh && bash tests/test_pin_unique.sh test_worker_rules.sh`.

**Checkpoint**: US1 and US2 green.

---

## Phase 5: User Story 3 - Models hook warns on another agent's bad entry (Priority: P2)

**Goal**: FR-009, FR-010, and FR-012 (the two hook callers that read only a deny, G12).

**Independent Test**: `python3 tests/test_model_hook.py` and `bash tests/test_model_files.sh`.

- [X] T005 [US3] Write the S-P5 tests in `tests/test_model_hook.py`. Add a `warn(text, tool_input=None)` helper: write the file, run the hook, parse stdout, assert `systemMessage` holds `models.json` and ends with `The call goes on. Fix the file.`, assert no `permissionDecision` in `hookSpecificOutput` (when present); return the message and the object. Changes, by test name:
  - `test_deny_unknown_agent` becomes `test_warn_unknown_agent`: same file, `stratum:st-close` call; the message names `st-nope` and every agent; no `hookSpecificOutput` (st-close has no entry).
  - `test_st_worker_key_allowed`: its second half warns (not denies) for `st-nobody` with `stratum:st-git`.
  - `test_deny_checks_whole_file_for_other_agent` becomes `test_warn_other_agent_bad_entry`: with `stratum:st-close` it warns with `gpt` and `updatedInput.model` is `haiku`; with `stratum:st-git` it denies with `gpt` (FR-009).
  - `test_deny_st_worker_unknown_model` becomes `test_warn_st_worker_unknown_model`: warns, names `st-worker` and `Allowed: sonnet, opus, haiku, fable.`.
  - `test_deny_one_line_per_problem`, `test_deny_many_problems_capped`, `test_deny_long_agent_name_cut` become `test_warn_one_line_per_problem` (3 lines), `test_warn_many_problems_capped` (under 3000 characters, `and 490 more`), `test_warn_long_agent_name_cut` (under 600 characters, no 500 `a`).
  - New `test_deny_own_entry_with_other_bad` (G14): `{"st-close": {"model": "gpt"}, "st-nobody": {}}` with `stratum:st-close` denies. The deny reason holds `gpt` and not `st-nobody`, and a top-level `systemMessage` in the same JSON object names `st-nobody`, does not hold `gpt`, and ends with `\nFix the file.` (not `The call goes on.`).
  - New `test_empty_object_silent`: `{}` with `stratum:st-close` prints nothing.
  - `test_docs_cover_feature`: add `A bad entry for another agent only shows a warning` to the README strings.
  - Keep every other deny test as it is (own entry bad, bad JSON, `[1]`, folder).
  - Red at base: the 9 tests in the set below. Guard: every other test, `test_empty_object_silent` included.
  - Test: `python3 tests/test_model_hook.py && bash tests/test_model_files.sh`. Red before T006, with the nine tests `test_deny_own_entry_with_other_bad test_docs_cover_feature test_st_worker_key_allowed test_warn_long_agent_name_cut test_warn_many_problems_capped test_warn_one_line_per_problem test_warn_other_agent_bad_entry test_warn_st_worker_unknown_model test_warn_unknown_agent`.
- [X] T006 [US3] Build S-P5 in `hooks/st-models.py` `main()` and `README.md`. After the load: a non-object top level denies as today; else run `problems()` on the called agent's key alone and on the other keys (keep the one-argument signature that `test_entry_sets_only_model_and_effort` patches). Own problems or an exception: `deny()`; when other entries also have problems, the deny JSON also carries them as a top-level `systemMessage` (contract C4, G14). Other problems: `systemMessage` as contract C4, with the same 10-line cap as `deny()`, in the same JSON object as `hookSpecificOutput.updatedInput` when the entry applies, alone otherwise. In `README.md` Model overrides, replace the sentence `A bad file blocks every Stratum agent start with a message that names the problem.` (it wraps over two lines today) with the C6 README text. Keep the phrase `A bad entry for another agent only shows a warning` on one line, because README wraps and the T005 pin reads the whole text. No other test pins the old sentence. Test: `python3 tests/test_model_hook.py && bash tests/test_model_files.sh`.
- [X] T007 [US3] FR-012: write the pins for the two hook callers (G12) in `tests/test_model_files.sh`, after the "st-status step 7 names models.json" row. Each positive pin is 5 words or fewer, on exactly one line of its file, logged with `log` as `has` does, and read only in its step. Rows: "st-model step 6 shows a warning": `sed -n "/^6\. /,/^## /p" "$sm"` holds ``a `systemMessage` warning, show it``. "st-status step 7 own entry only": `sed -n "/^7\. /,\$p" "$ss"` holds `stops only its own agent's`. "st-status step 7 old line gone": that range does not hold `Stratum agents will not start until it is fixed.`; do not `log` this row (a logged phrase that is absent fails `tests/test_pin_unique.sh` with "on 0 lines"). Also add `&& ! grep -q systemMessage <<<"$out"` to the end of the "repo models.json passes the hook" row (a guard: the repo's own file has no bad entry). Red at base: the three new rows. Guard: every other row, "st-model applies on next start", "st-model runs the hook" and "repo models.json passes the hook" included. Test: `bash tests/test_model_files.sh`. Red before T008, with the three rows `st-model step 6 shows a warning`, `st-status step 7 own entry only` and `st-status step 7 old line gone`.
- [X] T008 [US3] FR-012: fix the two hook callers (G12) with the C7 text: in `skills/st-model/SKILL.md` step 6, add the warning line right after the line that starts `If it prints a deny`; in `skills/st-status/SKILL.md` step 7, replace `(read-only) and quote the reason it prints. Stratum agents will not start until it is fixed.` with the C7 lines. Both files are outside the brief's Owns: the orchestrator approves this commit. Test: `bash tests/test_model_files.sh && bash tests/test_advisor_config.sh && bash tests/test_inspect.sh && bash tests/test_design_lane.sh && bash tests/test_screen_rules.sh && bash tests/test_triage_rules.sh && bash tests/test_on_demand.sh && python3 tests/test_upstream_text_yaml.py && bash tests/test_pin_unique.sh test_model_files.sh`.

**Checkpoint**: US3 green on its own.

---

## Phase 6: User Story 4 - Routine Close shortcuts are a report line (Priority: P3)

**Goal**: FR-011.

**Independent Test**: the step 6 rows in `tests/test_shortcuts.sh`.

- [X] T009 [US4] Write the S-P6 tests in `tests/test_shortcuts.sh`, after the "skills/st-close has fix now or keep" row. Read only step 6: `sed -n '/^6\. \*\*Shortcuts\.\*\*/,/^7\. /p' "$root/skills/st-close/SKILL.md"` (lesson L3). Log each phrase with `log` as `has` does, and add three rows. Each phrase is 5 words or fewer and on exactly one line of the file (lesson L17, `tests/test_pin_unique.sh`): "skills/st-close step 6 routine rule" (`A row is routine`), "skills/st-close step 6 routine report line" (`as one report line`), "skills/st-close step 6 other rows vote" (`For each other row`). The existing whole-file pin `fix now or keep` stays on one line too. Red at base: the three new rows. Guard: every other row, "skills/st-close has fix now or keep" included. Test: `bash tests/test_shortcuts.sh && bash tests/test_inspect.sh && bash tests/test_state.sh && bash tests/test_pin_unique.sh test_shortcuts.sh`. Red before T010, with the three step 6 rows.
- [X] T010 [US4] Build S-P6: in `skills/st-close/SKILL.md` step 6, replace the first two lines (`6. **Shortcuts.** ...` and `For each, the user picks fix now or keep.`) with the four lines of contract C5. The Fix now and Keep bullets stay. Do not edit `agents/st-close.md`, `scripts/st-shortcuts.sh` or `skills/st-fast/SKILL.md`. Test: `bash tests/test_shortcuts.sh && bash tests/test_inspect.sh && bash tests/test_state.sh && bash tests/test_pin_unique.sh test_shortcuts.sh`.

**Checkpoint**: US4 green on its own.

---

## Phase 7: Polish

- [x] T011 Run the brief's full test command once, as one Bash call with a 600000 ms timeout, after T002, T004, T006, T008 and T010 are committed (SC-001). The orchestrator asked for this one full-suite task. Test: `f=0; for t in tests/*.sh; do bash "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; for t in tests/*.py; do python3 "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; for t in tests/*.mjs; do node "$t" </dev/null >/dev/null 2>&1 || { echo "FAILED $t"; f=1; }; done; [ $f = 0 ] && echo PASS`.

---

## Phase 8: Release gates (orchestrator only)

Gate: T012, T013 and T014 gate the first release (the version bump after merge), not the build. quickstart.md section 4 has the same gate. The worker does not run them and names them on the Open line of `result.md`.

These three are orchestrator gates, not `[P]` build tasks, so they have no `Owns:`. Each uses its own scratch files (`/tmp/probe-task.md` and `/tmp/probe-test.sh`, `/tmp/st035-hook/`, `/tmp/st035-close/`).

- [x] T012 Live headless `/goal` probes (S-P2), quickstart.md 4.1: probe A with a script that prints `PASS`, probe B with the `<cmd> && echo PASS` form. Test: `bash scripts/st-worker.sh headless P1 --task /tmp/probe-task.md --test 'bash /tmp/probe-test.sh'`, then `bash scripts/st-worker.sh headless P2 --task /tmp/probe-task.md --test 'bash tests/test_shortcuts.sh >/dev/null && echo PASS'`.
  Result (2026-12-15, a clean clone of main at 5b1c637, scratch files in the orchestrator scratchpad): probe A passed; the session file shows the exact Bash call of the test script with the tool result `PASS`, the edit was left uncommitted, HEAD did not move. Probe B passed: exit 0, `headless worker-p2 success 6 0.139481345`, and the session file shows the exact Bash call `bash tests/test_shortcuts.sh >/dev/null && echo PASS` allowed in `dontAsk` mode with the tool result `PASS`. So the C6 sentence that this form is not proven can be dropped in a later change.
- [x] T013 Live check that the S-P5 warning shows to the user, quickstart.md 4.2. Test: manual, quickstart.md 4.2 steps 1 to 4 (the warning names `st-nobody`, then the own-entry start is denied).
  Result (2026-12-15, user session on main at 5b1c637, scratch repo in the orchestrator scratchpad): the st-git agent started and the session showed `PreToolUse:Agent says: ... unknown agent "st-nobody" ... The call goes on. Fix the file.` With `{"st-git": {"model": "x"}}` the start was refused with `unknown model "x" for "st-git" ... Fix the file, then run the step again.`
- [x] T014 Live Close run with one routine and one other shortcut row, quickstart.md 4.3. Test: manual, quickstart.md 4.3 steps 1 to 3 (one report line, one fix now or keep question).
  Result (2026-12-15, user session on main at 5b1c637, scratch repo in the orchestrator scratchpad): `/stratum:st-close` asked one question, fix now or keep, for `b.py:1` only. The report listed `a.py:1 is routine: "global lock, use a row lock if writes contend"` as one line with no question.

---

## Dependencies & Execution Order

- Phase 3 (US1) then Phase 4 (US2): both change `scripts/st-worker.sh`, `tests/test_st_worker.sh`, `skills/st-worker/SKILL.md` and `tests/test_worker_rules.sh`.
- Phase 5 (US3) owns `hooks/st-models.py`, `tests/test_model_hook.py`, `README.md`, `tests/test_model_files.sh`, `skills/st-model/SKILL.md` and `skills/st-status/SKILL.md`. Phase 6 (US4) owns `skills/st-close/SKILL.md` and `tests/test_shortcuts.sh`. US3 and US4 share no file with each other or with US1/US2: US3, US4 and the US1-then-US2 chain run at the same time. Inside US3 the tasks run in ID order, T005 to T008.
- In each pair the test task comes first; its build task needs it.
- T011 runs after T002, T004, T006, T008 and T010. T012 to T014 run after the merge, before the first release.

## Implementation Strategy

- MVP: US1 and US2 (both P1).
- Then US3 and US4, in parallel with the MVP chain or after it.
- Commit each test task and its build task as their own units with exact paths. Never commit `brief.md`, `result.md` or `.stratum/`.

Total: 14 tasks (10 test and build tasks, 1 full suite, 3 orchestrator gates), 4 stories.
