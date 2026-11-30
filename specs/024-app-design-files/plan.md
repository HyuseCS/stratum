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

**Constraints**: SC-002: with no `apps/` folder, every existing case passes with its exact output, and F1's args line is not changed. New script code uses bash builtins only (research.md R5). The word `figcraft` stays out of `SKILL.md` and the agent body (research.md R3). No setting (D61).

**Scale/Scope**: 5 skill and agent files, `README.md`, 2 scripts, 4 test files, 1 old contract.

## Constitution Check

This repo has no `.stratum/constitution.md` and no `apps/*/ORDINANCE.md`. Gates: none. The design
keeps the repo's own rules: file changes only with the Write or Edit tool, no narrating comments,
each phrase row on one line of the built file, and a contract text change and its rows in the
same commit (lessons L14).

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
scripts/st-update.sh               # audit: design-move and figcraft-app rows
skills/st-update/SKILL.md          # step 1, step 6 migration, step 7 paths, step 8 report, Never exception
skills/st-sync/SKILL.md            # new step 5: FigCraft release
README.md                          # one line: old app screens stay until the migration (Inspect F1)
tests/test_st_update.sh            # DM and FV cases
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
already runs. Before the `mkdir -p`, a link check on `apps/<app>` and an existing `<dir>` stops
the lane with `<dir> is a link. Make it a folder, then say go.` (Inspect F2, research.md R9). The
line also says what "the task names an app" means (Inspect F13, CHK002).

### P-2. Paths follow the saved design (FR-007 to FR-009, US1)

Draw, Save, Read and Files use `<file>` and `<dir>` (contracts/design-text.md 1c to 1f). Read
passes `--automation-write-root <project>/<dir>` to the CLI, so a read writes only into the
screen's own design folder. A check pins that `design/app.figcraft` stays only on the Saved design
line and that `design/.read` is gone (contracts/design-text.md 4c).

### P-3. Write roots and the restart line (FR-001 to FR-003, FR-011, FR-012, US2, US3)

[contracts/figcraft-start.md](contracts/figcraft-start.md). The record keeps line 1 and adds one
line per app root, so a no-app record is the same bytes as today (research.md R4). The restart
line ends like the line for another project, so the skill's "print the line and stop, go on
on go" flow needs no change (research.md R6). The record match quotes the root, so `*`, `?` and
`[` in a folder name are plain characters (Inspect F6).

### P-4. `[P]` per saved design (FR-010, US5)

The Files line says two screen tasks are never `[P]` together when they change the same saved
design, and screens of different saved designs can be (contracts/design-text.md 1f).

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
`design-move` candidate row; the skill lists the pages and their apps before the table and drops
the row when nothing moves (research.md R12). After the gate and its own question, it trims a
copy of `design/app.figcraft` to one app's pages and writes it as that app's new saved design,
with one `figcraft-cli run` per app (research.md R10, probed on 0.18.1). The root file is only
read, and its `sha256sum` is checked. An app that already has a saved design gets nothing and is
listed as `has its own saved design` (D2 = A). One-time: the audit gives the row only while an
app folder has no saved design, and the skill asks nothing when no page moves, so a run after a
yes asks nothing (contracts/update-text.md, DM-d, DM13). A no writes nothing, so the next run
asks again (DM14).

### P-7. FigCraft version (FR-015, FR-016, US7)

The supported version is the `v<N.N.N>` on the Install line of `design-tool.md`, one place
(research.md R11). The audit gives a `figcraft-app` machine row, `outdated` when the installed
`figcraft-cli` is lower. The report gives the install command for this machine and never runs it.
st-sync's new step 5 checks `gh release view -R storytold/figcraft`, and on the maintainer's OK
moves the version on the Install line. This feature leaves it at v0.16.0 (D3 = A).

### P-8. Upgrade note (Inspect F1, F5)

`README.md` gets one line after the Design lane paragraph: app screens still in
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
  data: the skill quotes every path it passes and writes `trim.json` with the Write tool, with
  page numbers only, no page name in a command.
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
  row once every app has one (DM-d), and the skill asks nothing when no page moves (DM13).
- D3 (answered: A). The Install line stays at v0.16.0. st-sync reports newer releases (v0.19.0
  on 2026-11-30), and the maintainer moves the version after a test (FR-016). Rejected: B (move
  to v0.19.0 in this feature).

No open decisions.

## Complexity Tracking

No constitution, no violations.

## Validate

Date: 2026-11-30. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | CONCERN | F4 |
| 2. Test coverage per requirement | CONCERN | F3 |
| 3. Breaking changes | CONCERN | F1, F5 |
| 4. Security and privacy | CONCERN | F2, F6 |

Baseline on this branch: `bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh` exits 0, with no file left behind. Bash 5.3.20, `figcraft-cli 0.18.1`, `figcraft --help` shows `[--automation-write-root DIR]...`, python3 3.14, `setsid` and `timeout` are present. No other file in `scripts/`, `skills/`, `agents/` or `tests/` reads the record or the changed design-tool lines.

F1. spec.md:64-67, contracts/design-text.md:22-29 A monorepo that has app screens in `design/app.figcraft` today gets a new empty `apps/<app>/design/<app>.figcraft` for those screens after the update. Draw imports only `<dir>/<screen>.figcraft`, so it redraws each screen from code, and the user's hand edits stay in the root file with no path to the app file. The root file does not change, so no data is lost. The issue's done line says "a project with only `design/app.figcraft` works as before", and US3 narrows that to "no app folders". -> User decision: (a) accept and add an upgrade note to the README, or (b) Draw imports the screen's page from `design/app.figcraft` when the app's file has no page for it.
F2. contracts/design-text.md:20-30 and 75, plan.md:133-137 FR-012 is in Start only. The pick and its `mkdir -p` follow a linked app design folder, Start then exits 0 with no root for it, and the failure shows at Save after a full draw, as a FigCraft error. Read passes `--automation-write-root <project>/<dir>` with no link check. -> st-plan: the Saved design line stops on a linked `<dir>` with the line `<dir> is a link. Make it a folder, then say go.`, plus a phrase row.
F3. quickstart.md:23-55 The phrase rows pin text, not behavior. The live run does not run US1 scenarios 2, 3 and 5 (one existing file, two files ask, old screen import), US3 scenario 2 (a root screen in a monorepo), US4 scenario 1 (files in two apps), or the FR-009 commit with `git rm`. -> st-plan: add these as steps in quickstart.md section 2, or name them as not run in T007.
F4. spec.md:163, research.md:16-17 The repeated `--automation-write-root` is proven on 0.18.1 only. The floor is 0.16.0 (`scripts/st-figcraft.sh:51`). The spec Assumption cites `figcraft --help` as proof for 0.16.0, which research R1 says it is not. On a version that keeps only the last root, the root `design/` loses its write root in a project with apps. -> User decision: raise the floor to 0.18 in `check`, or prove 0.16.0 with its `--help`, then fix the Assumption text.
F5. spec.md:134 and 143 FR-003 says a project with no app design folder gets the same launch and lines as today. FR-012 says a linked root `design/` exits 1 with no launch. A project with a linked root `design/` and no `apps/` now stops at Start, where today it starts. -> st-plan: FR-003 adds "and a root `design/` that is not a link", and the PR text names this as a change in behavior.
F6. contracts/figcraft-start.md:31-32 The record compare matches each root as a whole line. In `[[ == ]]` an unquoted root is a glob pattern, so an app folder name with `*`, `?` or `[` can give a false "running" (Save then fails) or a false restart. F13 tests a space only. -> st-plan: the contract says to quote the root in the match, and F13 adds an app folder such as `a[1]`.
