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

## Technical Context

**Language/Version**: Bash 5 (`scripts/st-figcraft.sh`), Markdown skill and agent text.

**Primary Dependencies**: FigCraft desktop app and `figcraft-cli` (installed: 0.18.1; floor 0.16.0).

**Storage**: Files. The running-instance record `<run>/st-figcraft-<port>` gets one line per app write root (research.md R4).

**Testing**: `bash tests/test_figcraft.sh` (fake FigCraft, stub PATH), `bash tests/test_design_lane.sh` (phrase rows), `bash tests/test_design_check.sh`. Live run in [quickstart.md](quickstart.md) section 2.

**Target Platform**: Linux (FigCraft's supported install).

**Project Type**: Claude Code plugin (harness).

**Performance Goals**: none.

**Constraints**: SC-002: with no `apps/` folder, every existing case passes with its exact output, and F1's args line is not changed. New script code uses bash builtins only (research.md R5). The word `figcraft` stays out of `SKILL.md` and the agent body (research.md R3). No setting (D61).

**Scale/Scope**: 3 text files, 1 script, 2 test files, 1 old contract.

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
│   └── figcraft-start.md    # start behavior, record, test cases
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
already runs.

### P-2. Paths follow the saved design (FR-007 to FR-009, US1)

Draw, Save, Read and Files use `<file>` and `<dir>` (contracts/design-text.md 1c to 1f). Read
passes `--automation-write-root <project>/<dir>` to the CLI, so a read writes only into the
screen's own design folder. A check pins that `design/app.figcraft` stays only on the Saved design
line and that `design/.read` is gone (contracts/design-text.md 4c).

### P-3. Write roots and the restart line (FR-001 to FR-003, FR-011, FR-012, US2, US3)

[contracts/figcraft-start.md](contracts/figcraft-start.md). The record keeps line 1 and adds one
line per app root, so a no-app record is the same bytes as today (research.md R4). The restart
line ends like the line for another project, so the skill's "print the line and stop, go on
on go" flow needs no change (research.md R6).

### P-4. `[P]` per saved design (FR-010, US5)

The Files line says two screen tasks are never `[P]` together when they change the same saved
design, and screens of different saved designs can be (contracts/design-text.md 1f).

### P-5. The 011 contract (research.md R7)

Every line of `specs/011-custom-design-mode/contracts/custom-mode.md` that quotes a text this
feature changes gets the new text: section 1 (the brief at line 34, setup stops at line 52, step
2), section 2 (the design-tool.md block), section 3 (lines 187 and 200), section 4 (start steps 2,
4 and 6), section 8 (lines 329 and 330), section 9 (the 8 replaced rows only: the new `AD-` rows live in this feature's
contracts/design-text.md) and
section 10 (F1 record line and F13 to F18).

## Security notes

- **Access rules (T004, T005, T003).** The write roots are FigCraft's write access. T005 changes
  them, T004 tests them, and T003 changes the agent's Never line to "design folders". Start now gives one root for
  each `apps/*/design` folder that exists, and none outside a design folder (FR-011, F13 args
  check). The read root stays the whole project. Links (FR-012, research.md R9): T005 skips each
  app design folder whose real path is not its path, so a design folder that is a link, or one
  reached through a linked app folder, gets no write root and asks for no restart (F17). A linked
  root `design/` stops Start with exit 1 and no launch (F18). So FigCraft never gets a write root
  outside the project through a link. This is new: today a linked root `design/` gets a root.
- **Untrusted folder names (T005).** App folder names come from the repo. They go into the launch as
  quoted array items, into the record as whole lines, and into one printed line. No `eval`, no
  word split (F13 has `my app`).
- **Prompt injection.** No change. The agent still treats layer names and design text as data.
  The new app question is asked by the main session, from paths, not from design text.
- No sign-in, secrets, personal data or new external service. FigCraft is a local app.

## Decisions

- D1 (answered: A). The skill makes `<dir>` with `mkdir -p` right after it picks the saved
  design, before Start. Why: Start runs before Draw and Draw ends with Save
  (`skills/st-design/design-tool.md:51`), so a folder made at Draw has no write root and the
  first draw of a new app would fail. The spec's first Edge Case line says the same. Rejected:
  B (Draw makes the folder).

No open decisions.

## Complexity Tracking

No constitution, no violations.
