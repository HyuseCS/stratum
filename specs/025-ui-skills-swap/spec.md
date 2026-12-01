# Feature Specification: UI skills swap

**Feature Branch**: `stratum-120`

**Created**: 2026-11-30

**Status**: Draft

**Input**: User description: "Issue #120: new UI build skills from emilkowalski/skills for screen tasks. `st-ui-ux` is dated and returns the picks that `st-hallmark` flags as model defaults. Vendor `emil-design-eng`, `mobile-native`, `break-ui`, `pick-ui-library` and `animate-expo` and load them in `st-build` step 5. Grill decisions D63 to D67 in `decisions.md`, research in `research/upstream-ui-skills.md`."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Web and React Native screen tasks get the new build rules (Priority: P1)

A Stratum user works in a web or React Native project. A Full-lane or Fast-lane task, or a
Quick-lane fix that goes to `st-build` in brief mode, changes an existing screen. (A Quick-lane
one-file edit runs in the Quick lane's own agent, not in `st-build`.) `agents/st-build.md` step 5 loads
`st-emil-design-eng` and `st-break-ui` before it builds, not `st-ui-ux`, and also `st-mobile-native` for
web screen files (D73). When the task picks a UI library, it reads `st-pick-ui-library` as a file,
because that skill cannot be loaded with the Skill tool. When the `package.json` nearest to the
task's files has `expo` in `dependencies` or `devDependencies`, it also loads `st-animate-expo`. It still follows the project's `DESIGN.md` when one exists.

**Why this priority**: This is the problem in the issue: `st-ui-ux` gives screen tasks dated,
generic picks (D63).

**Independent Test**: Read `agents/st-build.md` step 5 and check that a non-`.dart` screen task
loads `st-emil-design-eng` and `st-break-ui`, loads `st-mobile-native` only for web screen files, reads `st-pick-ui-library` as a file when it picks a library, and loads
`st-animate-expo` only when the nearest `package.json` has `expo` in `dependencies` or `devDependencies`. Check that the five skill folders exist in
`skills/` with the upstream text.

**Acceptance Scenarios**:

1. **Given** a screen task whose files are not `.dart` files, **When** `agents/st-build.md` step 5 runs, **Then** it loads `st-emil-design-eng` and `st-break-ui` with the Skill tool, also `st-mobile-native` when the files are web screen files (they render HTML in a browser), and does not load `st-ui-ux`.
2. **Given** such a task that picks a UI library, **When** it picks, **Then** it reads the `st-pick-ui-library` file with the Read tool.
3. **Given** a screen task whose nearest `package.json` has `expo` in `dependencies` or `devDependencies`, for example `apps/<app>/package.json` in a monorepo, **When** the task runs step 5, **Then** it also loads `st-animate-expo`.
4. **Given** a bare React Native project with no `expo` in its nearest `package.json`, **When** a screen task runs step 5, **Then** it does not load `st-animate-expo`.
5. **Given** a project with a `DESIGN.md`, **When** a screen task runs step 5, **Then** it follows that file, as today.

---

### User Story 2 - Flutter screen tasks keep st-ui-ux (Priority: P1)

Project_Pool is a Flutter app that uses Stratum. The new skills hold no Flutter rules. A screen
task whose files are `.dart` files loads `st-ui-ux`, as today. `st-ui-ux` stays in the repo,
deprecated, with its `vendor.lock` entry, its license and its notices row.

**Why this priority**: Removing `st-ui-ux` would leave a live Flutter project with no build rules
(D63).

**Independent Test**: Read `agents/st-build.md` step 5 and check that a `.dart` screen task loads
`st-ui-ux`. Check that `skills/st-ui-ux`, its `vendor.lock` entry, its license file and its
notices row are still there.

**Acceptance Scenarios**:

1. **Given** a screen task whose files are `.dart` files, **When** `agents/st-build.md` step 5 runs, **Then** it loads `st-ui-ux` and not the new skills.
2. **Given** the change is built, **When** the repo is read, **Then** `skills/st-ui-ux`, its `vendor.lock` entry, `licenses/ui-ux-pro-max.MIT.txt` and its `THIRD_PARTY_NOTICES.md` row still exist.

---

### User Story 3 - Web screen tasks keep a basic accessibility floor (Priority: P2)

The new skills have no rules on contrast, labels or keyboard focus. For a web screen task,
`agents/st-build.md` step 5 lists four checks: text contrast at least 4.5:1, a name or label on every
control, a visible keyboard focus, and the right HTML element for each control. `st-impeccable`
review still runs at the end of each story.

**Why this priority**: It closes the gap that the research found (research Q4), but the review
step already catches some of it, so it is second (D65).

**Independent Test**: Read `agents/st-build.md` step 5 and check that the four checks are there
for web screen tasks.

**Acceptance Scenarios**:

1. **Given** a web screen task, **When** `agents/st-build.md` step 5 runs, **Then** it builds to the four checks.
2. **Given** a story with screen tasks, **When** the story ends, **Then** the `st-impeccable` review still runs, as today.

---

### User Story 4 - The maintainer can track and port the new source (Priority: P2)

The maintainer runs `/stratum:st-sync` once a month. The new source,
`emilkowalski/skills` at commit `cdc447a`, has a `vendor.lock` entry, an MIT license file in
`licenses/` and a `THIRD_PARTY_NOTICES.md` row, so `st-sync` lists its upstream changes and
ports them into the five forks like any other source.

**Why this priority**: Without the entry the forks drift from upstream with no signal, and the MIT
license needs its notice (D64, D66).

**Independent Test**: Read `vendor.lock`, `licenses/` and `THIRD_PARTY_NOTICES.md` and check the
new entry, file and row. Read `skills/st-sync/SKILL.md` and check that it covers the new source.

**Acceptance Scenarios**:

1. **Given** the change is built, **When** `vendor.lock` is read, **Then** it has an entry for `emilkowalski/skills` pinned at `cdc447ac47ade70daa931b5134a56f9ba0b26e95` with license MIT.
2. **Given** the change is built, **When** `licenses/` is read, **Then** it holds the upstream MIT text with `Copyright (c) 2026 Emil Kowalski`.
3. **Given** the change is built, **When** `THIRD_PARTY_NOTICES.md` is read, **Then** it has a row for the source that names the five fork folders and the license file.
4. **Given** a later upstream commit that changes one of the five skills, **When** the maintainer runs `st-sync`, **Then** it lists that change and drafts the port into the matching fork.

---

### User Story 5 - Docs, tests and the harness model match the swap (Priority: P3)

Every place that names the old step 5 or the vendored skill list says the new rule:
`skills/st-build/SKILL.md`, `specs/010-workflow-overhaul/spec.md` FR-024, FR-025 and the scenarios 3 and 4 of its User Story 5, `README.md`,
`DESIGN.md` D11 and its vendored list, `skills/st-status/SKILL.md`, the `st-ui-ux` description,
`docs/harness/atlas/data.mjs`, `specs/013-harness-diagram/data-model.md` (the vendored count and row),
and `docs/harness/model` (`skills-vendored.c4`, `agents.c4`, `data.c4`). The tests that pin these
lines (`tests/test_screen_rules.sh`: step 5, DL13 and the vendoring and doc pins; `tests/test_harness_model.sh`: `VENDORED`, `vendored` and `screen-links`) pin
the new text and pass. `tests/test_test_scope.sh` does not change and stays in the test command
as a guard (D71).

**Why this priority**: Stale docs mislead the next reader, but they do not change what a build
does.

**Independent Test**: Run `bash tests/test_screen_rules.sh && bash tests/test_harness_model.sh && bash tests/test_test_scope.sh`. It exits 0.

**Acceptance Scenarios**:

1. **Given** the change is built, **When** the test command runs, **Then** it exits 0.
2. **Given** the new step 5 text, **When** DL17 runs against the old text, **Then** it fails (negative control).
3. **Given** the five new skills, **When** `test_harness_model.sh` runs, **Then** each has its harness model element with the `#vendored` tag.

### Edge Cases

- A screen task touches `.dart` files and other files together (for example `pubspec.yaml`): routing is per task, so it loads only `st-ui-ux` and none of the new skills (PR #127 review).
- A bare React Native screen task (no web screen files, no `expo`): it loads `st-emil-design-eng` and `st-break-ui` only. `st-mobile-native` holds only web CSS and meta-tag rules, so it loads only for web screen files (D73).
- No `package.json` above the task's files: `st-animate-expo` does not load.
- `package.json` has `expo` only in a nested app folder, as in a monorepo with `apps/<app>/package.json`: the rule reads the `package.json` nearest to the task's files, so that task gets `st-animate-expo`.
- A screen task picks no UI library: `st-pick-ui-library` is not read.
- A user also has the upstream skills installed globally: the forks have Stratum names, so they do not clash. `st-status` lists the upstream names and the `emil@emilkowalski` plugin as possible clashes.
- A `[screen]` task in the Design lane: no change. It goes to `/stratum:st-design`, which does not use `agents/st-build.md` step 5.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Stratum MUST vendor `emil-design-eng`, `mobile-native`, `break-ui`, `pick-ui-library` and `animate-expo` from `emilkowalski/skills` at commit `cdc447a`, with all their files, each in a `skills/` folder that follows the existing fork naming (D64, D66, D67).
- **FR-002**: `agents/st-build.md` step 5 MUST load `st-ui-ux` for a screen task with any `.dart` file, and MUST NOT load the new skills for it (D63, D67).
- **FR-003**: `agents/st-build.md` step 5 MUST load `st-emil-design-eng` and `st-break-ui` for every other screen task, MUST load `st-mobile-native` only for web screen files (they render HTML in a browser), and MUST NOT load `st-ui-ux` for it (D67, D73).
- **FR-004**: `agents/st-build.md` step 5 MUST read `st-pick-ui-library` as a file when the task picks a UI library, since its frontmatter has `disable-model-invocation: true` (D64).
- **FR-005**: `agents/st-build.md` step 5 MUST load `st-animate-expo` only when the `package.json` nearest to the task's files has `expo` in `dependencies` or `devDependencies` (D64).
- **FR-006**: `agents/st-build.md` step 5 MUST list four accessibility checks for web screen tasks: text contrast at least 4.5:1, a name or label on every control, a visible keyboard focus, and the right HTML element for each control (D65).
- **FR-007**: `agents/st-build.md` step 5 MUST still follow the project's `DESIGN.md` when one exists.
- **FR-008**: `skills/st-ui-ux`, its `vendor.lock` entry, `licenses/ui-ux-pro-max.MIT.txt` and its `THIRD_PARTY_NOTICES.md` row MUST stay. No migration note is added (D63).
- **FR-009**: `vendor.lock` MUST have an entry for the new source with the full commit `cdc447ac47ade70daa931b5134a56f9ba0b26e95` and license MIT. `licenses/` MUST hold its MIT text. `THIRD_PARTY_NOTICES.md` MUST have its row and list the Stratum changes to the forks.
- **FR-010**: `st-sync` MUST list and port upstream changes of the new source into the five forks.
- **FR-011**: `skills/st-build/SKILL.md` DL13, `specs/010-workflow-overhaul/spec.md` FR-024, FR-025 and the scenarios 3 and 4 of its User Story 5, `README.md`, `DESIGN.md` D11 and its vendored list, and `skills/st-status/SKILL.md` MUST name the new step 5 rule and the new skills.
- **FR-012**: `docs/harness/model` MUST have an element with the `#vendored` tag for each new skill, the `st-build` relations to the new skills and to `st-ui-ux` for Flutter, and a read link to `project.package-json`. `data.c4` MUST say which skill writes and reads the design system, and summarize `package-json`.
- **FR-013**: `tests/test_screen_rules.sh` (step 5, DL13, and the vendoring and doc pins) and `tests/test_harness_model.sh` (`VENDORED`, `vendored`, `screen-links`) MUST pin the new text. `tests/test_test_scope.sh` does not change and stays in the test command as a guard (D71). The test command MUST exit 0.
- **FR-014**: `agents/st-build.md` step 5 MUST use the new skills as build rules for the task's files only: it MUST NOT add a toggle, fixture or package the task does not name, and MUST NOT wait for the user; it fixes each break in the task's files and lists the rest as findings (D69).
- **FR-015**: `skills/st-status/SKILL.md` MUST name the upstream plugin `emil@emilkowalski` as a possible duplicate, next to the five upstream skill names, and give its `"<key>": false` line as it does for `ponytail@ponytail` (D70).
- **FR-016**: The `description:` of `st-emil-design-eng`, `st-mobile-native`, `st-break-ui` and `st-animate-expo` MUST start with "Load it only when a Stratum agent step says to or the user names it.", right after `description: `, so a shortened skill list still shows it, and `THIRD_PARTY_NOTICES.md` MUST list this change (D72).
- **FR-017**: The `description:` of `skills/st-ui-ux/SKILL.md` MUST say it is kept for Flutter (`.dart`) screen tasks, in place of "this skill is dated and a replacement is planned" (D63).

### Key Entities

- **Vendored skill**: a skill folder in `skills/` copied from an upstream repo, with a Stratum name, a `vendor.lock` entry, a license file and a notices row.
- **Screen task**: a task in `tasks.md` (or a Fast or Quick change) that changes a screen and runs through `agents/st-build.md` step 5. Its file types decide which skills load.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Non-Flutter screen tasks built by `st-build` load the new skills and not `st-ui-ux`. The step 5 text pins check the rule, and the live sample of three projects (tasks.md T011, quickstart.md section 6) checks a running build.
- **SC-002**: Flutter screen tasks still load `st-ui-ux`. The step 5 text pins and the same live sample check it. Project_Pool needs no change.
- **SC-003**: The test command exits 0, and each changed pin goes red when the old text is put back.
- **SC-004**: The next monthly `st-sync` run lists upstream changes of `emilkowalski/skills` with no manual setup.
- **SC-005**: Every web screen task has the four accessibility checks in its build rules.

## Assumptions

- The new skills are read as rules, not run. They have no scripts, so no new tool or dependency is added.
- The fork folder names are `st-emil-design-eng`, `st-mobile-native`, `st-break-ui`, `st-pick-ui-library` and `st-animate-expo`, following the `st-*` naming of the other forks (D67).
- The skill text is kept as upstream wrote it. Stratum changes to the forks are the name in the frontmatter and anything the plan names. Each change is listed in `THIRD_PARTY_NOTICES.md`.
- The Design lane (`st-design`, `st-hallmark`) does not change.
- The issue's "Done when" line that removes `st-ui-ux` is replaced by D63: `st-ui-ux` stays for Flutter.
- `st-status` already lists global installs that clash with vendored skills. It adds the five upstream names and the `emil@emilkowalski` plugin (D70).
