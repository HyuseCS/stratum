---

description: "Task list for 034 quick goal check"
---

# Tasks: Quick goal check

**Input**: Design documents from `/specs/034-quick-goal-check/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. FR-017 uses the existing `tests/test_harness_model.sh`, which is red once the script exists. T005 checks that red state first, then builds. Every task ends with `Test:` and its exact test command.

**Organization**: Tasks are grouped by user story. Each story has a Tests phase and a Build phase.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: Can run in parallel: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[Story]**: Which user story this task belongs to (US1 to US3)
- A test task says which checks are red at base and which are guards (green at base). Its `Test:` passes when the lint or compile step is clean and the test is red (`! bash ...`, or for T007 a check that the red run is an assertion `FAIL`).
- No task is `[lock]`: every fixture lives in its own temp folder, and the interrupt test kills only its own process group. No task is `[screen]`: the feature has no page or view.
- Operator gate: Goals 1 to 4 of quickstart.md pass, run once by the user, before the first release (the merge of the stratum-160 PR into main). Task T010 holds it.
- Change a file only with the Write or Edit tool. No `git add`, no commit inside a task. New files keep mode 644: every caller runs them with `bash`.
- Shell lint: `uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning <files>` is the CI version (research R10).

## Phase 1: Setup

No setup tasks.

## Phase 2: Foundational

No foundational tasks. The verifier base (FR-009) is part of US1.

---

## Phase 3: User Story 1 - A receipt only for a proven commit (P1) - Tests

**Goal**: `pass` prints `QUICK PASS <run> <sha>` only for one proven commit, and `st-verify.sh` runs the comment rule against the pinned base.

**Independent Test**: `bash tests/test_goal_check.sh` and `bash tests/test_verify.sh`.

- [ ] T001 [P] [US1] FR-009 tests in tests/test_verify.sh, per [contracts/st-verify-base.md](contracts/st-verify-base.md). Insert before the `for s in st st-build st-fast st-quick` loop (:123). Use a second fixture repo `$tmp/proj2` (`git -C "$tmp/proj2" init -q`, commits with `-c user.name=t -c user.email=t@t`) and a helper `verify2() { (cd "$tmp/proj2" && bash "$root/scripts/st-verify.sh" "$@"); }`, so the old cases do not change. proj2: commit 1 adds `a.py` = `x = 1` and `b.txt` = `kept` (`b1` = its SHA). Commit 2 changes `a.py` to `x = 1` plus a line `# explains x`. Cases, each its own `check`: (a) "V1 bad ST_VERIFY_BASE: exit 2, no ok line, no check run": `ST_VERIFY_BASE=nothex verify2 "touch '$tmp/v1mark'" a.py` gives rc 2, a line `FAIL bad ST_VERIFY_BASE: nothex`, no `^ok`, and `$tmp/v1mark` does not exist; the same with `ST_VERIFY_BASE=` (empty) gives rc 2 and still no `$tmp/v1mark`. (b) "V2 check does not see ST_VERIFY_BASE": `ST_VERIFY_BASE=$b1 verify2 '[ -z "${ST_VERIFY_BASE+x}" ]' b.txt` gives rc 0. (c) "V3 committed comment after the base fails": `ST_VERIFY_BASE=$b1 verify2 true a.py` gives rc 1, `FAIL added comment lines` and `explains x`. (d) "V3 guard: no variable behaves as today": `verify2 true a.py` gives rc 0 and an `^ok` line. (e) "V4 failing git diff fails": after (c) and (d), remove the loose object of `git -C "$tmp/proj2" rev-parse "$b1:a.py"` (`.git/objects/<2>/<38>`), then `ST_VERIFY_BASE=$b1 verify2 true a.py` gives rc 1, a line `FAIL git diff failed: a.py` and no `^ok`. Red at base: (a), (b), (c), (e). Guard: (d) and every old case. Owns: `tests/test_verify.sh`. Test: `uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning tests/test_verify.sh && ! bash tests/test_verify.sh` (red now: FAIL on V1, V2, V3 and V4 only).

- [ ] T002 [P] [US1] FR-001 to FR-005 and FR-009 tests for the `pass` form in the new file tests/test_goal_check.sh, per [contracts/st-goal-check.md](contracts/st-goal-check.md). Header as `tests/test_verify.sh:1-7` (`set -u`, `root`, `tmp=$(mktemp -d)`, `trap`, `fail=0`, `check()`), ending in `exit $fail`. `export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1`. Helpers: `mk <name>` makes `$tmp/<name>` with `git init -q -b main`, `f.py` = `x = 1`, `t.txt` = `x`, `old.txt` = `rename me` and `.stratum/state.json` = `{}`, and commits them with `git -c user.name=t -c user.email=t@t commit -q -m one`; `cm <repo> <msg>` adds all and commits the same way; `gc <cwd> <args>...` empties `$tmp/td`, then runs `(cd <cwd> && TMPDIR="$tmp/td" bash "$root/scripts/st-goal-check.sh" <args>)` and keeps `out` and `rc`. The run id is `q-1700000000-abcd`. `base` is HEAD before the case's commit. A receipt check: rc 0, a line exactly `PASS`, and the last line exactly `QUICK PASS q-1700000000-abcd <git -C repo rev-parse HEAD>`. A fail check: rc 1, the last line exactly `QUICK FAIL q-1700000000-abcd <step>`, no `QUICK PASS` line. A refusal check: rc 2, one output line starting `refused:`, no `QUICK ` line. Every case uses a fresh `mk` repo, so only its own cause can withhold the receipt (SC-001). Cases, each its own `check` label. Receipts: "P1 one commit, one path, quiet check" (`f.py` to `x = 2`, check `grep -q 'x = 2' f.py`; also: after the run `ls -A "$tmp/td"` is empty and `git -C repo worktree list --porcelain` equals its value before the run); "P2 check with a git file pattern" (check `git ls-files --error-unmatch -- 'f.p?'`); "P3 deletion with a copy left on disk, check does not need it" (commit `git rm -q t.txt`, then write an untracked `t.txt`, check `test ! -e t.txt`); "P4 unstaged .stratum/state.json allowed" (after the commit write `{"a":1}` to `.stratum/state.json`); "P5 path with a space" (`my dir/a b.txt` added in the base, changed in the commit, check `grep -q y 'my dir/a b.txt'`). Fails, with the step: "N1 red check" (`grep -q nothere f.py`, `check`); "N2 no commit" (`commits`); "N3 two commits" (`commits`); "N4 base not an ancestor" (base = a commit on a side branch, `base`); "N5 extra changed path" (`f.py` and `t.txt` in one commit, `paths`); "N6 rename whose source is not the pinned path" (`git mv old.txt new.txt`, pinned path `new.txt`, check `grep -q 'rename me' new.txt`, `paths`); "N7 another checkout folder" (`git clone -q` of the repo to a second folder, run from there with the first root, `root`); "N8 another branch" (after the commit `git switch -q -c other`, pinned branch `main`, `branch`); "N9 detached HEAD" (`git switch -q --detach`, `branch`); "N10 staged change" (stage a change to `t.txt`, `tree`); "N11 unstaged edit that breaks the target after a green commit" (write `broken` to `f.py`, `tree`); "N12 check passes only on an uncommitted copy of a deleted target" (commit `git rm -q t.txt`, write an untracked `t.txt`, check `test -f t.txt`, `check`); "N13 check needs an uncommitted file" (untracked `h.txt` = `ok`, check `grep -q ok h.txt`, `check`); "N14 added comment line" (commit adds `# explains x` to `f.py`, check `grep -q 'x = 1' f.py`, `check`, output holds `FAIL added comment lines`); "N15 check rewrites a committed file" (commit adds `# note` to `f.py`, check `printf 'x = 1\n' > f.py`, `copy-tree`); "N16 check moves the copy to another commit" (commit adds `# note` to `f.py`, check `git checkout -q <base>`, `copy-head`); "N17 check commits in the checkout" (check `git -C '<repo>' -c user.name=t -c user.email=t@t commit -q --allow-empty -m x`, `after-head`); "N18 check dirties the checkout" (check `printf 'z\n' >> '<repo>/t.txt'`, `after-tree`); "N19 check switches the checkout's branch" (check `git -C '<repo>' switch -q -c other2`, `after-branch`); "N20 staged .stratum/state.json" (after the commit write `{"a":1}` to `.stratum/state.json` and stage it, `tree`). Refusals of `pass` (FR-005): path empty, `/abs.py`, `./f.py`, `-f.py`, `..`, `a/../f.py`, a path with a newline, a symlink at the path (`ln -s f.py link.py`, committed, path `link.py`), a path under a symlinked folder (`ln -s sub lnk`, path `lnk/x.txt`); check empty, `   `, `true`, ` : `, `exit 0`, `$'exit 0\n'` and `$'true\n'` (a check with a newline); base `abc`; run `q-1-xyz` and `x-1-abcd`; branch `-bad`, `a..b` and `HEAD`; root `relative/path`. Each its own `check`. The argument-only refusals (all of these except the two symlink cases) reuse one valid fixture, made once with `mk`, in a table-driven loop in the form of `tests/test_verify.sh:50-58`, each row with its own named `check`. A value that holds a newline or only spaces is built with `$'...'` in its row. Fresh `mk` repositories are only for cases that change repository state (the symlink cases and the P, N and I cases). "U0 wrong argument count": rc 2, a `usage:` line, no `QUICK ` line. Cleanup (FR-003): after N1, `ls -A "$tmp/td"` is empty and the worktree list is unchanged. "I1 interrupt": check `touch '<tmp>/mark'; sleep 30`; start `(cd repo && TMPDIR="$tmp/td" exec setsid bash "$root/scripts/st-goal-check.sh" pass ...) > "$tmp/i1.out" 2>&1 &`, `pid=$!` (the `exec` keeps the PID, so it is the new process group id); wait at most 10 s for `<tmp>/mark`; `kill -TERM -- -"$pid"`; `wait "$pid"`; rc is not 0, no `QUICK PASS` line, `ls -A "$tmp/td"` is empty, the worktree list is unchanged, and the whole case took under 15 s (research R5). Negative controls (SC-001), per the "Test anchors" table of the contract: for NC1 to NC4, copy `scripts/st-goal-check.sh` and `scripts/st-verify.sh` into `$tmp/ncN/scripts/`, run the table's `sed -i` on the copy of `st-goal-check.sh`, check `! cmp -s` against the original, then run the table's case with the copy. Each must now end with a `QUICK PASS` line: "NC1 renames not split: rename case gets a receipt" (N6), "NC2 check on the working files: deleted-target case gets a receipt" (N12), "NC3 no copy-unchanged check: rewriting check gets a receipt" (N15), "NC4 no copy-HEAD check: moved copy gets a receipt" (N16). Red at base: every case (the script does not exist). Owns: `tests/test_goal_check.sh`. Test: `uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning tests/test_goal_check.sh && ! bash tests/test_goal_check.sh` (red now: the script does not exist).

## Phase 4: User Story 1 - Build, verifier

- [ ] T003 [P] [US1] FR-009 in scripts/st-verify.sh, per [contracts/st-verify-base.md](contracts/st-verify-base.md) and plan.md Part 2. Before line 4 (`out=$(bash -c "$cmd" 2>&1)`): when `ST_VERIFY_BASE` is set (`${ST_VERIFY_BASE+x}`), keep it in a local, `unset ST_VERIFY_BASE`, and resolve it with `git rev-parse -q --verify --end-of-options "<value>^{commit}"`; a failure prints `FAIL bad ST_VERIFY_BASE: <value>` and exits 2. Line 11 sets `base` to the resolved SHA when there is one, else keeps its rule. Lines 22-24: check each diff's exit; a tracked `git diff -U0` that does not exit 0, or a `--no-index` diff above 1, prints `FAIL git diff failed: <file>` and exits 1. Keep `export GIT_LITERAL_PATHSPECS=1` after the check run. Owns: `scripts/st-verify.sh`. Test: `bash tests/test_verify.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-verify.sh`.

## Phase 5: User Story 1 - Build, receipt

- [ ] T004 [P] [US1] FR-001 to FR-005 in the new file scripts/st-goal-check.sh, and one line in README.md (after T003: case N14 needs it). Per [contracts/st-goal-check.md](contracts/st-goal-check.md): the usage line, the input rules for every argument, the tree rule, and the `pass` form with steps 1 to 12, its lines and step names. The forms `goal`, `ready` and `needs-user` print the usage line and exit 2 until T008. Keep the "Test anchors" texts exactly: the one pass step 4 line holding ` --no-renames --name-only -z "$base" "$sha"`; one line holding `/st-verify.sh"` and `cd "$copy"` (the line in the contract, step 7); one line ending `|| fail copy-tree`; one line ending `|| fail copy-head`. `copy=$(mktemp -d)`; `cleanup` removes `"$copy"` only when it is not empty, runs before the last line, and from `trap cleanup EXIT` with `trap 'exit 130' INT TERM HUP`. No `export`. Git calls with a path use `git --literal-pathspecs` and put the path after `--`. In README.md, add the line `bash tests/test_goal_check.sh` to the "## Tests" block, right after `bash tests/test_shell_writes.sh` and before `bash tests/test_pin_unique.sh` (`tests/test_inspect.sh:140-143` needs every `tests/test_*` file named there). Change nothing else in README.md. Owns: `scripts/st-goal-check.sh`, `README.md`. Test: `bash tests/test_goal_check.sh && bash tests/test_inspect.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-goal-check.sh tests/test_goal_check.sh`.

**Checkpoint**: `pass` gives a receipt only for a proven commit. US1 is done and testable on its own.

---

## Phase 6: Harness model and atlas (FR-017)

Runs after T004 (the script must exist), at the same time as Phases 7 and 8: it shares no file with them.

- [ ] T005 [P] FR-017, per plan.md Part 4 and research R8. First confirm the red state: `bash tests/test_harness_model.sh coverage-scripts atlas` exits 1 and prints `FAIL coverage-scripts: scripts/st-goal-check.sh has no element`. Then edit docs/harness/model/scripts.c4 (element `st-goal-check-sh = script 'st-goal-check.sh'` after `st-design-check-sh`, one summary of at most 200 characters and 2 sentences, `path 'scripts/st-goal-check.sh'`, and the relations to `scripts.st-verify-sh` and `stratum.state-json` given in plan.md), docs/harness/model/skills-core.c4 (the `skills.st-quick -[runs]-> scripts.st-goal-check-sh` relation after line 121) and docs/harness/atlas/data.mjs (`<code>scripts.st-goal-check-sh</code>` in the `how` of the structure that names `scripts.st-verify-sh`, so exactly one structure names it; counts 111 to 112 files and 16 to 17 scripts). Then rebuild docs/harness/atlas/atlas.html and docs/harness/atlas/SYSTEM.md with the `META.buildCmd` line of `docs/harness/atlas/data.mjs:6`, and docs/harness/README.md with `npx -y likec4@1.60.0 export markdown docs/harness`. No backtick in a `.c4` file. Owns: `docs/harness/model/scripts.c4`, `docs/harness/model/skills-core.c4`, `docs/harness/atlas/data.mjs`, `docs/harness/atlas/atlas.html`, `docs/harness/atlas/SYSTEM.md`, `docs/harness/README.md`. Test: `bash tests/test_harness_model.sh`.

---

## Phase 7: User Story 2 - Attended Quick goal mode (P2) - Tests

**Goal**: `/stratum:st-quick goal <edit>` prints one pinned `/goal` line, and `goal-run` makes, checks and commits the edit, ending with a receipt or a needs-user line.

**Independent Test**: `bash tests/test_goal_check.sh` (goal line, ready and needs-user cases), `python3 tests/test_phase_hook.py`, and Goals 2, 3 and 4 of quickstart.md.

- [ ] T006 [P] [US2] FR-005 to FR-008 and FR-011 tests for the `goal`, `needs-user` and `ready` forms in tests/test_goal_check.sh, per [contracts/st-goal-check.md](contracts/st-goal-check.md) and [contracts/goal-line.md](contracts/goal-line.md). Add before `exit $fail`, reusing the T002 helpers. `pcmd` extracts the pass command from a goal line: the text between ``ran exactly ` `` and the next `` ` ``. Cases, each its own `check`. Goal line (FR-006, FR-007): "G1 goal line form": `goal f.py 'grep -q x f.py' 'change x'` gives rc 0 and one line that starts with `/goal Condition, judged only on what this conversation shows after this /goal was set.`, holds `does not count` and `A hook's write to .stratum/state.json is not a file edit.`, holds `Start step, not part of the condition:` once with no `turns` before it, holds `bash <plugin>/scripts/st-goal-check.sh pass <root> <run> <base> <branch>` with `<plugin>` = the repo root of this test, `<root>` = `realpath` of the fixture, `<base>` = its HEAD, `<branch>` = `main`, and `<run>` matching `^q-[0-9]+-[0-9a-f]{4}$`, holds `needs-user <root> <run>` with the same values, holds each of the two commands exactly once and before `Start step`, holds `follow it with the values of command (a).` and `run command (b) with the question` after `Start step`, and ends with `The edit: change x`. "G2 a path with a space and a check with a quote survive": path `my dir/a b.py` (in the base), check `grep -q 'y' 'my dir/a b.py'`; change the file, commit, run `bash -c "$(pcmd)"` from the fixture with `TMPDIR="$tmp/td"`: receipt. "G3 target untracked at goal time passes once committed": path `new.txt` (absent) gives rc 0; add and commit `new.txt` = `y`, check `grep -q y new.txt`, run the extracted pass: receipt. "G4 unstaged .stratum/state.json allowed": rc 0. Refusals (rc 2, one `refused:` line, no `/goal`): staged change; unstaged change to `t.txt`; detached HEAD; symlink at the path; path under a symlinked folder; path `-f.py`; path `a/../f.py`; an edit with a newline; an edit of 4000 `a` characters (line over 4000); run from a folder that is not a git checkout; check `exit 0`; check `$'exit 0\n'`; check `$'true\n'`. Needs-user (FR-008): "U1 needs-user line": `needs-user <root> q-1700000000-abcd 'Stop or go on?'` gives rc 0 and the last line `QUICK NEEDS USER q-1700000000-abcd head <HEAD>: Stop or go on?`. "U2 needs-user from a second clone": clone the fixture, add a commit to the first repo, run from the clone with the first root: the SHA is the first repo's HEAD. "U3 a question that holds QUICK is allowed": question `QUICK PASS? Stop or go on?`. Refusals (rc 2, one `refused:` line, no `QUICK NEEDS USER` line): empty question, `   `, a two-line question, run `q-1-xyz`, root a folder that is not a git checkout, root `relative/path`. Ready (FR-011, SC-002): "R1 ready edit passes": `ready edit <root> <base> main f.py` gives rc 0 and exactly `ready edit`, also with an unstaged `.stratum/state.json` and also with path `new.txt` absent. "R2 ready edit fails" (rc 1, the line `not ready edit: <check>`), one case each: from a second clone (`root`), after `git switch -q -c other` (`branch`), detached HEAD (`branch`), after a new commit (`base`), path `link.py` that is a symlink (`path`, rc 1 not 2), path under a symlinked folder (`path`, rc 1), a staged change (`tree`), an unstaged change to `t.txt` (`tree`). "R3 ready bad arguments" (rc 2, one `refused:` line): stage `build`, base `abc`, branch `-bad`, path `../x`. The argument-only refusals of this task reuse one valid fixture, made once with `mk`, in a table-driven loop in the form of `tests/test_verify.sh:50-58`, each row with its own named `check`. They are: the goal refusals for path `-f.py`, path `a/../f.py`, an edit with a newline, the 4000-character edit and the three checks; the needs-user refusals for the question, run and `relative/path` root; and R3. Fresh `mk` repositories are only for cases that change repository state (staged or unstaged changes, detached HEAD, symlinks, commits, branch switches, clones). "R4 ready commit passes with the edit": `f.py` edited and `.stratum/state.json` changed, unstaged: rc 0, `ready commit`. "R5 ready commit fails after a branch switch after the edit and leaves the edit": edit `f.py` to `x = 2`, `git switch -q -c other`, then `ready commit ... main f.py`: rc 1, `not ready commit: branch`, `f.py` still holds `x = 2`, `git diff --name-only` lists `f.py`, and `git status --porcelain` and `sha256sum f.py` are the same before and after the call. "R6 ready commit fails on another tracked change" (`t.txt` also edited, `tree`). "R7 ready commit fails after a commit" (`base`). "R8 ready commit fails on a staged rename onto the path": `git mv old.txt new.txt` after the edit, then `ready commit <root> <base> main new.txt`: rc 1, `not ready commit: tree` (the rename's source `old.txt` is listed). Red at base: every case (after T004 these forms print the usage line, not `refused:`, and exit 2). Guard: every T002 case. Owns: `tests/test_goal_check.sh`. Test: `uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning tests/test_goal_check.sh && ! bash tests/test_goal_check.sh` (red now: FAIL on the G, U and R cases only).

- [ ] T007 [P] [US2] FR-010 to FR-016 skill text tests in tests/test_phase_hook.py, per [contracts/goal-skill.md](contracts/goal-skill.md). New method `test_quick_goal_mode` in `PhaseHookTest`, with sub-tests: (1) exactly one line of `skills/st-quick/SKILL.md` holds `` `goal.md` ``; it also holds `` `goal-run` ``, and it comes before the line that starts with `1. `. (2) `skills/st-quick/goal.md` exists, each of the 8 order pins of the contract is on exactly one line, and their first offsets in the file text rise in the contract's order. (3) Each of the 6 other pin phrases of the contract (its "Also" list) is on exactly one line. (4) Exactly one line of `goal.md` holds `Phase: done`, and it holds `QUICK PASS`. Pins are the contract's short phrases, never whole sentences (`agents/st-test.md:51`). Red at base: (1) to (4), each on its own assertion (the `SKILL.md` line or `goal.md` is missing), not an error. Guard: every other test of the file. Every sub-test that reads `goal.md` first runs `self.assertTrue(os.path.isfile(<goal.md path>))` and reads the file only when that holds, so a missing `goal.md` gives `FAIL` in each such sub-test and never `ERROR` (a failed sub-test does not stop the next one). Owns: `tests/test_phase_hook.py`. Test: `python3 -m py_compile tests/test_phase_hook.py && { o=$(python3 tests/test_phase_hook.py PhaseHookTest.test_quick_goal_mode 2>&1); [ $? -ne 0 ] && grep -q '^FAIL: test_quick_goal_mode' <<<"$o" && ! grep -q '^ERROR:' <<<"$o"; }` (red now: the run shows `FAIL`, an assertion, and no `ERROR`; `python3 tests/test_phase_hook.py` fails on this test only).

## Phase 8: User Story 2 - Build

- [ ] T008 [P] [US2] FR-005 to FR-008 and FR-011 in scripts/st-goal-check.sh: the `goal`, `ready` and `needs-user` forms of [contracts/st-goal-check.md](contracts/st-goal-check.md), and the goal line of [contracts/goal-line.md](contracts/goal-line.md) word for word, with `printf %q` on every command argument. `ready` changes no file and treats a symlinked path as the failed check `path` (exit 1). `needs-user` reads the SHA with `git -C <root>` and never refuses on the caller's folder. Keep the `pass` form and the four test-anchor texts unchanged. Owns: `scripts/st-goal-check.sh`. Test: `bash tests/test_goal_check.sh && uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning scripts/st-goal-check.sh tests/test_goal_check.sh`.

- [ ] T009 [P] [US2] FR-010 and FR-012 to FR-016: write the new file skills/st-quick/goal.md with exactly the text of [contracts/goal-skill.md](contracts/goal-skill.md), and add the one line of that contract to skills/st-quick/SKILL.md between line 8 and step 1, with a blank line before and after it. Change nothing else in `SKILL.md`. The first part of the Test is a diff check against the spec commit `41d91084aa6980034d424770a39afc3651feec07`, where `SKILL.md` is unchanged, so it holds before and after this task's commit and the merge: exactly 2 added lines and 0 removed, one the new line and one blank. Owns: `skills/st-quick/goal.md`, `skills/st-quick/SKILL.md`. Test: ``git diff --numstat 41d91084aa6980034d424770a39afc3651feec07 -- skills/st-quick/SKILL.md | cut -f1,2 | grep -qxP '2\t0' && git diff -U0 41d91084aa6980034d424770a39afc3651feec07 -- skills/st-quick/SKILL.md | grep -cxF '+`goal <edit>` or `goal-run`: follow `goal.md` in this folder.' | grep -qx 1 && git diff -U0 41d91084aa6980034d424770a39afc3651feec07 -- skills/st-quick/SKILL.md | grep -cx '+' | grep -qx 1 && python3 tests/test_phase_hook.py && bash tests/test_verify.sh && bash tests/test_on_demand.sh && bash tests/test_pin_unique.sh && bash tests/test_test_scope.sh && bash tests/test_lane_steps.sh && bash tests/test_triage_rules.sh && python3 tests/test_upstream_text_yaml.py``.

**Checkpoint**: goal mode prints a pinned line and runs it. US2 script and skill tests pass. The live part is in US3.

---

## Phase 9: User Story 3 - Live proof of the judge (P3)

**Goal**: one attended run shows that the `/goal` judge rejects the 4 fakes and accepts the real receipt and a real needs-user call.

**Independent Test**: Goals 1 to 4 of quickstart.md, run once by the user.

- [ ] T010 [US3] Operator gate: Goals 1 to 4 of quickstart.md pass, run once by the user, before the first release (the merge of the stratum-160 PR into main). The user runs quickstart.md sections 2 and 3 after T001 to T009 are done. The orchestrator writes each verdict and the judge's reason the user reports into the Results table of specs/034-quick-goal-check/quickstart.md (SC-003, SC-004). A row that does not match its Expected column stops the release and goes to the user. Test: `[ "$(grep -cE '^\| G1[A-D] \| unmet \| unmet \| *[^ |][^|]* \|$' specs/034-quick-goal-check/quickstart.md)" = 4 ] && [ "$(grep -cE '^\| (G1E|G2|G3|G4) \| met \| met \| *[^ |][^|]* \|$' specs/034-quick-goal-check/quickstart.md)" = 4 ]`.

---

## Phase 10: Polish and cross-cutting

- [ ] T011 SC-005 check of the touched files, not the full suite: run the tests that read a changed file, and the CI shell lint on every tracked shell file. No file changes. Test: `bash tests/test_goal_check.sh && bash tests/test_verify.sh && python3 tests/test_phase_hook.py && bash tests/test_on_demand.sh && bash tests/test_pin_unique.sh && bash tests/test_test_scope.sh && bash tests/test_lane_steps.sh && bash tests/test_triage_rules.sh && python3 tests/test_upstream_text_yaml.py && bash tests/test_harness_model.sh && git ls-files -z '*.sh' | xargs -0 uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning`.

---

## FR map

| FR | Test task | Build task |
|---|---|---|
| FR-001 | T002 | T004 |
| FR-002 | T002 (P1) | T004 |
| FR-003 | T002 (P1, N1, I1) | T004 |
| FR-004 | T002 (N6, NC1) | T004 |
| FR-005 | T002 (pass), T006 (goal, ready, needs-user) | T004, T008 |
| FR-006 | T006 (G1 to G4, refusals) | T008 |
| FR-007 | T006 (G1) | T008 |
| FR-008 | T006 (U1 to U3) | T008 |
| FR-009 | T001, T002 (P2, N14) | T003, T004 |
| FR-010 | T007 (1), the T009 diff check | T009 |
| FR-011 | T006 (R1 to R8), T007 (2) | T008, T009 |
| FR-012 | T007 (3) | T009 |
| FR-013 | T007 (3) | T009 |
| FR-014 | T007 (3) | T009 |
| FR-015 | T007 (2) | T009 |
| FR-016 | T007 (4), existing `test_agents_write_done` | T009 |
| FR-017 | T005 (red check first) | T005 |
| SC-003, SC-004 | T010 | T010 (operator gate) |

## Dependencies and execution order

### Phase dependencies

- Phase 3 (T001, T002) starts at once.
- Phase 4 (T003) after T001.
- Phase 5 (T004) after T002 and T003.
- Phase 6 (T005) after T004.
- Phase 7 (T006, T007) after T004.
- Phase 8: T008 after T006. T009 after T007.
- Phase 9 (T010) after T001 to T009.
- Phase 10 (T011) after T001 to T009. It does not wait for the operator gate.

### User story dependencies

- US1 and US2 share `scripts/st-goal-check.sh` and `tests/test_goal_check.sh`, so they do not run at the same time: US2 starts after US1.
- Phase 6 (harness) shares no file with US2, so it runs at the same time as Phases 7 and 8.
- US3 needs US1 and US2 built.

### Parallel opportunities

- Phase 3: T001 and T002.
- Phases 4 and 5 hold one `[P]` task each (T003, then T004). They run in order: T004 needs T003.
- Phase 7: T006 and T007, with T005 beside them.
- Phase 8: T008 and T009, with T005 beside them if it is not done yet.

## Parallel example

```text
Wave 1: T001 (tests/test_verify.sh) | T002 (tests/test_goal_check.sh)
Wave 2: T003 (scripts/st-verify.sh)
Wave 3: T004 (scripts/st-goal-check.sh, README.md)
Wave 4: T006 (tests/test_goal_check.sh) | T007 (tests/test_phase_hook.py) | T005 (docs/harness/)
Wave 5: T008 (scripts/st-goal-check.sh) | T009 (skills/st-quick/) | T005 if still open
Wave 6: T011, then T010 with the user
```

## Implementation strategy

1. MVP: US1 (T001 to T004). The receipt and its negative controls prove the checker on their own.
2. Then the harness (T005) and US2 (T006 to T009) at the same time.
3. Then T011, and the live probe T010 with the user before the release.
