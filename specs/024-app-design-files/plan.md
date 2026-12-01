# Implementation Plan: app design files

**Branch**: `stratum-118` | **Date**: 2026-11-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/024-app-design-files/spec.md`, grill decisions D59 to D62 in [decisions.md](decisions.md), issue #118.

## Summary

The custom mode of the Design lane uses one saved design (a `.figcraft` file) per app in a
monorepo. A new **Saved design** line in `skills/st-design/design-tool.md` says how the lane
picks the screen's file: the app whose `apps/<app>/` folder holds its files, the one `*.figcraft` file in
`apps/<app>/design/`, or a new `apps/<app>/design/<app>.figcraft`; `design/app.figcraft` for a
screen with no app. The skill picks it before Start, asks the user when it cannot tell, and
passes it in each agent brief. Draw, Save, Read and Files use `<file>` and `<dir>` in place of
`design/app.figcraft` and `design/`. `scripts/st-figcraft.sh start` gives FigCraft one write
root for each design folder, and says to restart FigCraft when one is missing. A project with no
`apps/` folder gets the same launch, the same record and the same paths as today.

`/stratum:st-update` gets two more checks. A one-time migration copies the pages of old app
screens out of `design/app.figcraft` into each app's new saved design, after the user's yes,
and never changes the root file (US6). A FigCraft version row asks the user to update when the
installed `figcraft-cli` is older than the version on the Install line of `design-tool.md`, and
gives the install command; `/stratum:st-sync` moves that version when FigCraft has a new
release (US7).

## Technical Context

**Language/Version**: Bash 5 (`scripts/st-figcraft.sh`), Python 3 inside `scripts/st-update.sh`, Markdown skill and agent text.

**Primary Dependencies**: FigCraft desktop app and `figcraft-cli` (installed: 0.18.1; floor 0.16.0; supported on the Install line: 0.16.0; newest release: 0.19.0). `gh` for st-sync.

**Storage**: Files. The running-instance record `<run>/st-figcraft-<port>` gets one line per app write root (research.md R4).

**Testing**: `bash tests/test_figcraft.sh` (fake FigCraft, stub PATH), `bash tests/test_design_lane.sh` (phrase rows), `bash tests/test_design_check.sh`, and for US6 and US7 the existing `bash tests/test_st_update.sh` (audit rows) and `bash tests/test_update_rules.sh` (phrase rows). No new test file. Live runs in [quickstart.md](quickstart.md) sections 2 to 4.

**Target Platform**: Linux (FigCraft's supported install).

**Project Type**: Claude Code plugin (harness).

**Performance Goals**: none.

**Constraints**: SC-002: with no `apps/` folder, every existing case passes with its exact output, and F1's args line is not changed. New script code uses bash builtins only (research.md R5). The word `figcraft` stays out of `skills/st-design/SKILL.md` and `agents/st-design.md` (research.md R3). No setting (D61).

**Scale/Scope**: 5 skill and agent files, `README.md`, 2 scripts, 4 test files, 1 old contract.

## Constitution Check

This repo has no `.stratum/constitution.md` and no `apps/*/ORDINANCE.md`. Gates: none. The design
keeps the repo's own rules: file changes only with the Write or Edit tool, no narrating comments,
each phrase row on one line of the built file, and a contract text change in its own docs
commit, apart from the feat and fix commits (lesson L2).

Re-check after design: no rule is broken.

## Project Structure

### Documentation (this feature)

```text
specs/024-app-design-files/
├── spec.md
├── decisions.md
├── plan.md
├── research.md
├── contracts/
│   ├── design-text.md       # design-tool.md, SKILL.md and agent text, phrase rows
│   ├── figcraft-start.md    # start behavior, record, test cases
│   └── update-text.md       # st-update rows and text, st-sync step, rows and cases
├── quickstart.md
├── checklists/
└── tasks.md
```

No `data-model.md`: the spec's three entities are paths, and the one stored form (the record) is
in contracts/figcraft-start.md.

### Source Code (repository root)

```text
skills/st-design/design-tool.md    # Saved design line; Start, Draw, Save, Read, Files
skills/st-design/SKILL.md          # section 4 step 1 brief; section 6 setup stops and step 2
agents/st-design.md                # Inputs; Never
scripts/st-figcraft.sh             # start: write roots, record, restart line
tests/test_design_lane.sh          # 8 replaced rows, new AD- rows, one check
tests/test_figcraft.sh             # F1 record line, F13 to F18
scripts/st-update.sh               # audit: design-move and figcraft-app rows; read-only moves subcommand
skills/st-update/SKILL.md          # step 1 own questions, Never exception, new Design migration section
skills/st-sync/SKILL.md            # step 4: FigCraft release, next to graphify (no step moves)
README.md                          # one line after line 112: old app screens stay until the migration
tests/test_st_update.sh            # DM, FV and MV cases
tests/test_update_rules.sh         # DM, FV, SY rows and the README row
specs/011-custom-design-mode/contracts/custom-mode.md   # quoted text follows (research.md R7)
```

**Structure Decision**: no new file outside the feature folder. All edits to files that exist.

## Design

### P-1. Pick the saved design (FR-004 to FR-006, US1, US4)

The spec's "design file" is called "saved design" in the built text, because the lane already
uses "design file" for `DESIGN.md` (`skills/st-design/SKILL.md:23`, contracts/design-text.md).
The rule is the Saved design line of [contracts/design-text.md](contracts/design-text.md) 1a. The
skill runs it in section 6 step 2, before Start, because the agent may not ask the user and Start
must see the app's design folder (research.md R2). The skill passes the file in every brief
(section 4 step 1), and the agent reads it from its Inputs. Each question is asked at most once
and the answer is kept for the run (SC-004). The two questions count as setup stops, so the
"one design stop" rule of section 6 holds.

Right after the pick, the skill makes the app's design folder with `mkdir -p`, before Start
(D1 = A, below). Start then gives it a write root, or says to restart FigCraft when FigCraft
already runs. Before the `mkdir -p`, a link check on `apps/<app>` and an existing `<dir>`,
against the real project path `$(cd <project> && pwd -P)` (Inspect F19), stops the lane with `<dir> is a link. Make it a folder, then say go.` (Inspect F2, research.md R9). The
line also says what "the task names an app" means (Inspect F13, CHK002). It also says that a task naming two apps asks the same question, that the answer none is the root file, and that each path is in single quotes, an app folder name that holds `'` stopping the lane.

### P-2. Paths follow the saved design (FR-007 to FR-009, US1)

Draw, Save, Read and Files use `<file>` and `<dir>` (contracts/design-text.md 1c to 1f). Read
passes `--automation-write-root <project>/<dir>` to the CLI, so a read writes only into the
screen's own design folder. A check pins that `design/app.figcraft` stays only on the Saved design
line and that `design/.read` is gone (contracts/design-text.md 4c). For an app screen with no old file in its own folder, Draw imports the root `design/<screen>.figcraft` when it exists, and the screen's commit removes the file it imported (contracts/design-text.md 1c and 1f).

### P-3. Write roots and the restart line (FR-001 to FR-003, FR-011, FR-012, US2, US3)

[contracts/figcraft-start.md](contracts/figcraft-start.md). The record keeps line 1 and adds one
line per app root, so a no-app record is the same bytes as today (research.md R4). The restart
line ends like the line for another project, so the skill's "print the line and stop, go on
on go" flow needs no change (research.md R6). The record match quotes the root, so `*`, `?` and
`[` in a folder name are plain characters (Inspect F6).

### P-4. `[P]` per saved design (FR-010, US5)

The Files line says two screen tasks are never `[P]` together when they change the same saved
design, and screens of different saved designs can be, only when both design folders exist before Start, in the same checkout (contracts/design-text.md 1f).

### P-5. The 011 contract (research.md R7)

Every line of `specs/011-custom-design-mode/contracts/custom-mode.md` that quotes a text this
feature changes gets the new text: section 1 (the brief at line 34, setup stops at line 52, step
2), section 2 (the design-tool.md block), section 3 (lines 187 and 200), section 4 (start steps 2,
4 and 6), section 8 (lines 329 and 330), section 9 (the 8 replaced rows only: the new `AD-` rows live in this feature's
contracts/design-text.md) and
section 10 (F1 record line and F13 to F18). This is its own `docs(011)` commit, apart from the
`feat` commits (Inspect F7).

### P-6. st-update migration (FR-013, FR-014, US6)

[contracts/update-text.md](contracts/update-text.md) sections 1 and 2. The audit gives a
`design-move` candidate row only in the main checkout, and only for a root file that is not empty (research.md R12). The row
never goes to the step 3 gate: step 1 runs a new Design migration section once per run, which
asks one yes or no of its own and commits its own files (research.md R14, Inspect F16). The
grouping is one read-only script call, `st-update.sh moves <checkout>` (Codex plan review): it
reads `cli info` once, walks each app's paths once, maps each page to an app by prefix: the screen (its page name after the last ` / `) and each file or folder name under `apps/<app>/` are kept to `a-z` and `0-9`, and the app is the one whose name starts with the screen (dot folders, `design` and `node_modules` are not walked, research.md R12), and prints `move` and `stay` lines with page ids and
reasons. The skill shows that output for its one question and builds each `trim.json` from the
same lines, so the question and the trim cannot disagree, and the grouping has fixture tests
(MV-a to MV-r). Unclear pages stay and are listed with their reason, with no question per page (Inspect F20): no app (a linked app folder is never walked), more than one app, a quote or a control character in the app folder name, a link at its `design`, `design/.read` or `design/.read/migrate`, or an app that has its own saved design. Right before each write, the skill skips an app whose design folder now holds a `*.figcraft` file, and it removes `.read/migrate` after each app. A
failed `cli info` gives one line and no question (Inspect F21). On yes, it trims a copy of `design/app.figcraft` to one app's pages,
picked by page id (Inspect F15), and writes it as that app's new saved design, one
`figcraft-cli run` per app (research.md R10, probed on 0.18.1). The copy keeps every variable of the root file. The root file is only read, and
its `sha256sum` is checked. An app that already has a saved design, or whose folder name holds
`'`, gets nothing and is listed (D2 = A, Inspect F18). One-time: the audit gives the row only
while an app folder has no saved design, and the skill asks nothing when no page moves, so a run
after a yes asks nothing (contracts/update-text.md DM-d, MV-f, DM6). A no writes nothing, so the
next run asks again (DM8).

### P-7. FigCraft version (FR-015, FR-016, US7)

The supported version is the `v<N.N.N>` on the Install line of `design-tool.md`, one place
(research.md R11). The audit gives a `figcraft-app` machine row, `outdated` when the installed
`figcraft-cli` is lower. Step 1 asks one question of its own, outside the gate, "Update FigCraft
<installed> to the supported <supported>?"; on yes it gives the install command for this machine
and never runs it (research.md R14). The command is the Install line's form for the first of `pacman`, `apt-get` and `dnf` that `command -v` finds; when none is found, the release page. st-sync step 4 checks `gh release view -R storytold/figcraft`
next to the graphify check, so no step number moves (Inspect F14), and on the maintainer's OK
moves the version on the Install line. This feature leaves it at v0.16.0 (D3 = A).

### P-8. Upgrade note (Inspect F1, F5)

`README.md` gets one line of its own after line 112, the end of the Design lane paragraph
(Inspect F23): app screens still in
`design/app.figcraft` stay there until `/stratum:st-update` moves them. See PR text below.

## PR text

The PR body must name these changes in behavior:

- In a monorepo, custom design screens of an app that are still in `design/app.figcraft` stay
  there until `/stratum:st-update` moves them. Until then the lane draws such a screen again from
  code in the app's own file (Inspect F1).
- The st-update migration is one-time: after a yes, later runs ask nothing. After a no, st-update
  writes nothing and asks again on its next run (FR-013, Inspect F1).
- An app that already has its own saved design gets no pages from the migration; st-update lists
  it as `has its own saved design`, and its old pages stay in `design/app.figcraft` (D2).
- The FigCraft version question and the migration question are asked on their own, outside the
  "OK to update all" gate, and the migration makes its own commit (Inspect F16).
- A root `design/` that is a link now stops Start with `design is a link. Make it a folder, then
  say go.`, where it started before (FR-003, FR-012, Inspect F5).

## Security notes

- **Access rules (T002, T007, T006, T005).** The write roots are FigCraft's write access. T007 changes
  them, T002 tests them, T006 changes the agent's Never line to "design folders", and T005 adds
  the lane's link check. Start now gives one root for
  each `apps/*/design` folder that exists, and none outside a design folder (FR-011, F13 args
  check). The read root stays the whole project. Links (FR-012, research.md R9): T007 skips each
  app design folder whose real path is not its path, so a design folder that is a link, or one
  reached through a linked app folder, gets no write root and asks for no restart (F17). A linked
  root `design/` stops Start with exit 1 and no launch (F18). So FigCraft never gets a write root
  outside the project through a link. This is new: today a linked root `design/` gets a root.
- **Untrusted folder names (T007).** App folder names come from the repo. They go into the launch as
  quoted array items, into the record as whole lines, and into one printed line, and the record
  match quotes them. No `eval`, no word split, no pattern (F13 has `my app` and `a[1]`).
- **User data (T008, T009).** The migration writes design files, which st-update's Never line
  forbids today. One sentence makes it the only exception: new app files only, after its own
  yes, root file never changed and checked by `sha256sum` (research.md R13). The FigCraft CLI
  runs with the project as read root and only `apps/<app>/design` as write root. Page names are
  data: no page name goes into a command. `trim.json` holds page ids only and is written with the
  Write tool. `moves` matches page names against paths in Python, with no shell, and prints
  them through `clean()`. Every path
  is in single quotes, and an app whose folder name holds `'` is skipped and listed, so no name
  can end a quote (Inspect F18). The migration's own commit names its files and ends with
  `-- <files>`, as step 7 does.
- **Prompt injection.** The agent still treats layer names and design text as data. The new app
  question is asked by the main session, from paths, not from design text. Page names in the
  root file are read by st-update as data, never as an instruction.
- **External service (T009).** st-sync calls `gh release view` on GitHub, in the Stratum repo
  only, and sends nothing but the repo name. st-update gives an install command and never runs it
  (FR-015).
- No sign-in, secrets or personal data.

## Decisions

- D1 (answered: A). The skill makes `<dir>` with `mkdir -p` right after it picks the saved
  design, before Start. Why: Start runs before Draw and Draw ends with Save
  (`skills/st-design/design-tool.md:51`), so a folder made at Draw has no write root and the
  first draw of a new app would fail. The spec's first Edge Case line says the same. Rejected:
  B (Draw makes the folder).
- Inspect F7: the 011 contract task is its own `docs(011)` commit. F8: accepted as it is, no
  change. F11: the build runs in two waves of `[P]` tasks with `Owns:` (tasks.md).
- D2 (answered: A). The migration moves nothing into an app that already has a `*.figcraft`
  file directly in `apps/<app>/design/`, and lists it as `has its own saved design`; its old
  pages stay in the root file. Why: `file.import` into a file with its own variables adds a
  second collection of the same name (research.md R10), and nothing can be overwritten.
  Rejected: B (import, skipping page names the file has). This also makes the migration
  one-time: after a yes, each app that got pages has its own saved design, so the audit gives no
  row once every app has one (DM-d), and the skill asks nothing when no page moves (DM6, MV-f).
- D3 (answered: A). The Install line stays at v0.16.0. st-sync reports newer releases (v0.19.0
  on 2026-11-30), and the maintainer moves the version after a test (FR-016). Rejected: B (move
  to v0.19.0 in this feature).

No open decisions.

## Complexity Tracking

No constitution, no violations.

## Validate

Round 3 (2026-12-01, after the build). Verdict: CLOSED. F14 to F19 are closed in the build: F14 the FigCraft release check sits in st-sync step 4, so no step moves; F15 the migration selects pages by id; F16 st-update step 1 asks both the FigCraft and the migration question, outside the step 3 gate; F17 each row checks only its own step; F18 an app folder name with a quote is skipped; F19 the link check compares with the real project path.

Date: 2026-11-30 (round 2). Verdict: BLOCKED

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | CONCERN | F15 |
| 2. Test coverage per requirement | CONCERN | F16, F17 |
| 3. Breaking changes | FAIL | F14 |
| 4. Security and privacy | CONCERN | F18, F19 |

Round 2 numbers start at F14, because spec, plan and tasks cite round 1 as "Inspect F1" to "F13". Round 1 F1 to F7, F11 and F13 landed in the spec, plan, contracts, tasks and quickstart.

Baseline on this branch, with `PYTHONDONTWRITEBYTECODE=1`: `test_figcraft`, `test_design_lane`, `test_design_check`, `test_st_update`, `test_update_items`, `test_update_rules`, `test_test_scope` and `test_lane_steps` exit 0, with no file left behind. Bash 5.3.20, `figcraft-cli 0.18.1` (also through `st-figcraft.sh cli --version`), `gh` 2.106.0 (`gh release view -R storytold/figcraft` prints `v0.19.0`), python3 3.14, `sha256sum`, `timeout` and `pacman` are present. The R10 trim (`run --in` the root file `--out` an app file, with the read and write roots) works on 0.18.1, and the root file keeps its `sha256sum`. `state - figcraft-app figcraft-cli` works with the `rowsof` helper of `tests/test_st_update.sh`. The supported version is in one place: README.md:63 and the tests hold the floor 0.16.0 only.

F14. contracts/update-text.md:86-96, tests/test_test_scope.sh:11, skills/st-design/engine.md:5 The new st-sync step 5 renumbers steps 5 to 7. Row S6 pins the text `7. Run the tests that check the ported files ...`, so `test_test_scope.sh` goes red after T009. A copy of the repo with the contract's step 5 inserted gives `FAIL S6 skills/st-sync/SKILL.md`, and no other row fails. T009 runs this test but owns only the two skill files, so no task can make it green. `engine.md:5` names "`skills/st-sync/SKILL.md` step 5" for the detector map, which becomes step 6. -> st-plan: (a) put the FigCraft check into step 4 (both are tool version checks), so no step moves, and change SY1 and contract section 3 to match; or (b) T003 also owns `tests/test_test_scope.sh` and changes S6 to `8. Run the tests`, and a Phase 2 task owns `engine.md:5` and changes it to step 6.
F15. contracts/update-text.md:59, research.md:123 (DM6 at update-text.md:114) `figcraft-cli info` prints the page id, not the page position. Probe on 0.18.1: a file made from the root file with page 1 deleted lists `page 2 "Rider / booking"` and `page 3 "landing"`. With `{"index": <n - 1>}`, `landing` gives index 2, and `page.select` fails with `no such page` (exit 1, rolled back, no file written). `Rider / booking` gives index 1, which is `landing`, so the wrong page is deleted. `page.select {"id": 3}` deletes `landing` as it should. The migration fails safe: the root file is only read, and the post-check catches a wrong page set. But it fails for every root file that had a page deleted or imported. The quickstart section 3 file is new, so ids equal positions there, and DM6 pins the wrong text. Neither can show the defect. -> st-plan: trim.json uses `page.select` with `{"id": <n>}`, and the "highest number first" order is not needed. Change contract section 2, DM6 and research R10 step 2. Quickstart 3.2 deletes a page before the run, so ids differ from positions.
F16. contracts/update-text.md:38-39 and 73-75, skills/st-update/SKILL.md:13-25, quickstart.md:272-276 The `design-move` (`new`) and `figcraft-app` (`outdated`) rows are not in step 1's "No gate" list, so the step 3 gate asks first. (a) A "no" at the gate stops before step 8, so the FigCraft install command is never shown (FR-015, US7 scenario 1). (b) When one of these is the only row, the gate asks "OK to update all" for rows that have no fix. (c) A `design-move` row gets two questions, the gate and the migration question, but FR-013 says "ask the user once". Quickstart 3.3 and 3.4 expect "One question". US7 scenario 1 says "asks the user to update", but the step 8 text only tells. -> st-plan: step 1 handles these two rows outside the gate (the install command shows with the table, and the migration question is its own gate when no other row needs one), or the spec and quickstart name both questions.
F17. contracts/update-text.md:108-126 Rows DM1 to DM14 and FV1 to FV2 grep the whole `SKILL.md`. DM1 must be in step 1 (list only, before the gate), DM3 to DM8 in step 6 (after the gate), FV1 and FV2 in step 8. A sentence moved to another step still passes. Lesson L3 (`.stratum/lessons.md`) says a row that pins a sentence to one step searches only that step. -> st-plan: check these rows in their step's range, as L3 says.
F18. contracts/update-text.md:58-61, skills/st-update/SKILL.md:9-10 The migration puts the app folder name into single-quoted Bash arguments (`mkdir -p`, `cli run`). The name comes from the repo, and the spec Edge Cases allow odd characters. A name with `'` breaks out of the quotes. The Security notes say "the skill quotes every path it passes", which does not hold for this name. -> st-plan: the migration skips an app whose folder name holds `'` and reports it, or the text says to write each `'` as `'\''`.
F19. contracts/design-text.md:32-33 The Saved design link check compares `cd <folder> && pwd -P` with `<project>/<folder>`. When the session's project path itself goes through a link, every app fails the check and the lane stops. Start compares against `cd <project> && pwd -P`. -> st-plan: compare with the real project path, `$(cd <project> && pwd -P)/<folder>`.
