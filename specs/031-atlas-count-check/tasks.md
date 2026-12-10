---

description: "Tasks for the atlas count check and the Q-N1 close"
---

# Tasks: Atlas count check

**Input**: Design documents from `specs/031-atlas-count-check/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: Every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command.

**Organization**: Tasks are grouped by user story.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- Run every command from the project root `/home/hyuse/Desktop/stratum-140_140`.
- Change files only with the Write or Edit tool. No `sed -i`, heredoc or redirect.
- Never run the atlas rebuild (`META.buildCmd`, `docs/harness/atlas/data.mjs:6`), not even into a temp folder.
- R1: change only `docs/harness/atlas/data.mjs`, `docs/harness/atlas/SYSTEM.md`, `docs/harness/atlas/atlas.html`, `tests/test_harness_model.sh` and files in `specs/031-atlas-count-check/`. No change to `.claude-plugin/plugin.json`. Never touch `specs/030-three-issue-run/`.

## Phase 1: User Story 1 - A wrong atlas count fails a test (Priority: P1) 🎯 MVP

**Goal**: `bash tests/test_harness_model.sh atlas` fails and names the file, the count and both numbers when a typed count is wrong or missing.

**Independent Test**: `python3 specs/031-atlas-count-check/mutate.py` prints `35 of 35 caught` and exits 0.

- [X] T001 [US1] Write specs/031-atlas-count-check/mutate.py with the Write tool, exactly as contracts/mutation.md says: temp copy of `docs/harness`, `skills`, `agents`, `hooks`, `statusline`, `scripts`, `procedures` and `specs/013-harness-diagram/decisions.md` (never the worktree, no `.git`), a green control run first, the 34 number cases (old + 1, found by `re.escape(before) + r"(\d+)" + re.escape(after)`), the removed-phrase case, `ST_ROOT=<copy> bash <project>/tests/test_harness_model.sh atlas` per case, and the summary line `<c> of 35 caught`. Run it before the check exists: the control passes and all 35 cases are `MISSED` (covers FR-002, FR-003, FR-004 as a test that fails first). Test: `python3 specs/031-atlas-count-check/mutate.py | tail -n 1 | grep -Fx '0 of 35 caught'`.
- [X] T002 [US1] In tests/test_harness_model.sh, build the count check per data-model.md and contracts/count-check.md (FR-001 to FR-004, D159 to D161, D163). (a) In the node script of `atlas()` (about :55), add `open` and `resolved` to the JSON: count `NODES.flatMap((n) => n.cond || [])`, an item with `r` or `to` is resolved. (b) In `c_atlas()` (about :492), replace the `files = ...` line (:513 to :514) with a per-folder dict of `listing(d, keep, r)` over `HARNESS` and `files` as their join, so `listing()` runs once per folder. (c) Build `real` with keys `skills`, `agents`, `hooks`, `statusline`, `scripts`, `procedures`, `files`, `hooks/` (hook paths with one `/`, minus `hooks/commands.json` and `hooks/hooks.json`, filtered by name, not by subtracting 2), `ponytail` (paths that start with `hooks/ponytail/`), `structures` (`len(nodes)`), `open`, `resolved`. (d) Add the 18-row `COUNTS` table of data-model.md and one loop: no match in a listed file fails with `<path>: no '<rx>' (<key> count)`; each match not equal to `real[key]` fails with `<path>: '<rx>' found <typed>, real <key> count is <real>`, where `<path>` is `docs/harness/atlas/<file>`. (e) Add `, {K} typed counts match the repo` to the existing `done(...)` line, K = numbers found. No new check name, no number words. Test: `bash tests/test_harness_model.sh atlas && python3 specs/031-atlas-count-check/mutate.py`.

**Checkpoint**: atlas check green on today's data (`34 typed counts match the repo`), and every one of the 35 mutations turns it red.

---

## Phase 2: User Story 2 - The atlas shows Q-N1 as closed (Priority: P2)

**Goal**: Q-N1 is resolved in all three atlas files in the builder form, and every question count says 9 open, 1 resolved.

**Independent Test**: `grep -cFxf specs/031-atlas-count-check/contracts/system-md-lines.txt docs/harness/atlas/SYSTEM.md` prints `3`, the quickstart.md Q1 check prints `same`, and the atlas check passes.

- [X] T003 [US2] In docs/harness/atlas/data.mjs:189 only, add `r` to the Q-N1 item as contracts/q-n1.md says (anchor `Add the file or drop the copy?' }`, text `2026-12-11: the <code>.ps1</code> copy is gone. ponytail-activate.js copies only <code>ponytail-statusline.sh</code> (<code>hooks/ponytail/ponytail-activate.js:104</code>, <code>:123</code>).`). Keep the `q` text. Do not touch Q-N2 (:190). This is the failing test for FR-005 and FR-006: the atlas check must now print exactly the four FAIL lines of research.md R7 (10 vs 9 open in data.mjs and SYSTEM.md, status 10 vs 9 open, status 0 vs 1 resolved). The atlas check stays red after this task by design, so do not commit T003 alone: T003 and T004 go in one commit after T004's test passes. Test: `test "$(grep -cFf specs/031-atlas-count-check/contracts/r-text.txt docs/harness/atlas/data.mjs)" -eq 1 && test "$(bash tests/test_harness_model.sh atlas | grep -c '^FAIL atlas')" -eq 4`.
- [X] T004 [US2] Hand-edit with the Edit tool (FR-005 to FR-007): docs/harness/atlas/data.mjs:9 `Its 10 open questions` to `Its 9 open questions`; docs/harness/atlas/SYSTEM.md:9 the same change; docs/harness/atlas/SYSTEM.md:5, :318 and :440 to the three lines of contracts/system-md-lines.txt (status `9 open · 1 resolved`, structure list line, index line, builder form); docs/harness/atlas/atlas.html:161 in the `const NODES = ` line, add `,"r":"<r text>"` after `Add the file or drop the copy?"` of Q-N1 (anchor `Add the file or drop the copy?"}`), same r text as T003, no escaping. Do not touch Q-N2. Review fix (commit 2f5d216): drop the typed `10 ` from `lists the 10 gaps by ID.` in the chapter story at docs/harness/atlas/data.mjs:313 and in the `const CH = ` line at docs/harness/atlas/atlas.html:163. Test: `bash tests/test_harness_model.sh atlas && test "$(grep -cFf specs/031-atlas-count-check/contracts/r-text.txt docs/harness/atlas/data.mjs)" -eq 1 && test "$(grep -cFxf specs/031-atlas-count-check/contracts/system-md-lines.txt docs/harness/atlas/SYSTEM.md)" -eq 3 && ! grep -l "10 open" docs/harness/atlas/data.mjs docs/harness/atlas/SYSTEM.md docs/harness/atlas/atlas.html && node --input-type=module -e 'import { readFileSync } from "node:fs"; const { NODES, META } = await import("./docs/harness/atlas/data.mjs"); const l = readFileSync("docs/harness/atlas/atlas.html", "utf8").split("\n"); const ok = l.includes("const NODES = " + JSON.stringify(NODES) + ";") && l.includes("const STATS = " + JSON.stringify(META.stats) + ";"); console.log(ok ? "same" : "DIFF"); process.exit(ok ? 0 : 1)'`.

**Checkpoint**: Q-N1 resolved in data.mjs, SYSTEM.md and atlas.html, the three agree, and the atlas check passes with 9 open and 1 resolved.

---

## Phase 3: Polish & Cross-Cutting Concerns

- [X] T005 Final verify (FR-008, SC-001, SC-002): re-run the mutation proof on the closed-Q-N1 data, then the full test command from the brief. Changes no file. Then run `git status --short` and confirm only the R1 files, the feature-dir files and the never-staged worker files (`.stratum/state.json`, `brief.md`, `result.md`) show. Test: `python3 specs/031-atlas-count-check/mutate.py && { f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f; }`.

---

## Phase 4: Review fix round 1 (Codex review of 5516a03..7aa7ac3)

- [X] T006 Add three cases to specs/031-atlas-count-check/mutate.py and contracts/mutation.md: `1,048 skill folders` (digits and a comma before the count) and `'111,000'` for Plugin files mapped (a comma and digits after it) in data.mjs, each caught by a `FAIL atlas` line for data.mjs that names the count key; and SYSTEM.md removed, caught by a `FAIL atlas` line that names `docs/harness/atlas/SYSTEM.md` with no traceback. Red first: the three new cases are `MISSED`. Test: `python3 specs/031-atlas-count-check/mutate.py | tail -n 1 | grep -Fx '35 of 38 caught'`.
- [X] T007 In tests/test_harness_model.sh, each `COUNTS` rule matches only a whole number (T011 replaced the round 2 lookarounds: the rule now captures the whole token next to the count and compares it as text), and a missing atlas file gives one `fail` line that names it, as `c_nomcp` does, not a traceback. Update the case counts in quickstart.md. Test: `bash tests/test_harness_model.sh atlas && python3 specs/031-atlas-count-check/mutate.py`.
- [X] T008 Add `CH` to the quickstart.md Q1 compare of atlas.html with data.mjs, and run it once. Test: the Q1 command prints `same`.
- [X] T009 Final verify of round 2. Test: the full test command from the brief exits 0.

---

## Phase 5: Review fix round 2 (Codex review of 5516a03..225c392)

- [X] T010 In specs/031-atlas-count-check/mutate.py, each typed-token case must give the `found <token>, real <key> count is` line: `1,048` and `N,000` in data.mjs, `-N` and `Ne3` on `N skill folders` in SYSTEM.md, `-N` and `Ne3` on Plugin files mapped in atlas.html. Red first: the six token cases are `MISSED`. Test: `python3 specs/031-atlas-count-check/mutate.py | tail -n 1 | grep -Fx '36 of 42 caught'`.
- [X] T011 In tests/test_harness_model.sh, each `COUNTS` rule captures the whole token next to the count (`[\w.,+-]+`) and compares it as text with the real count, with no lookaround and no `int()`. The Plugin files mapped rule takes only quotes, a colon or a space before the value, so a sign stays in the token. The step files rule is anchored to `procedures/`, because the token rule also reads the word in "The step files and templates". Update the case counts in quickstart.md. Test: `bash tests/test_harness_model.sh atlas && python3 specs/031-atlas-count-check/mutate.py`.
- [X] T012 Final verify of round 3. Test: the full test command from the brief exits 0.

---

## Dependencies & Execution Order

- T001 then T002 then T003 then T004 then T005. Strict order, no `[P]` task.
- Commits: T003 leaves the atlas check red on purpose. T003 and T004 are committed together as one commit after T004's test passes. T003 is never committed alone.
- The base NODES/STATS compare is not a task: research.md R5 records that it printed `same`. T004 runs it after the hand edits.
- US2 depends on US1: T003's red proof is the US1 check failing on the question counts. US1 owns `tests/test_harness_model.sh` and `specs/031-atlas-count-check/mutate.py`. US2 owns the three atlas files. The files are disjoint, but the result is not, so the stories do not run at the same time.
- No `[lock]` test: the atlas check and `mutate.py` use their own temp folders.
- No `[screen]` task: no page or view is made.

## Parallel Example

None. Five small tasks in one chain.

## Implementation Strategy

1. MVP = US1 (T001, T002): the count check, proven red by 35 mutations, green on today's data.
2. US2 (T003, T004): close Q-N1, with the US1 check as its failing test.
3. T005: mutation proof again and the full test command. The build is done when it exits 0.
