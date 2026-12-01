# Implementation Plan: UI skills swap

**Branch**: `stratum-120` | **Date**: 2026-11-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/025-ui-skills-swap/spec.md`, grill decisions D63 to D73 in [decisions.md](decisions.md), research in [research/upstream-ui-skills.md](research/upstream-ui-skills.md)

## Summary

Vendor five skills of `emilkowalski/skills` at `cdc447ac47ade70daa931b5134a56f9ba0b26e95` as `skills/st-emil-design-eng`, `skills/st-mobile-native`, `skills/st-break-ui`, `skills/st-pick-ui-library` and `skills/st-animate-expo`, with a `vendor.lock` entry, `licenses/emilkowalski-skills.MIT.txt` and a `THIRD_PARTY_NOTICES.md` row. The changes to the upstream text are the `name:` line of each frontmatter and, in the four model-invocable forks, one sentence at the start of `description:` that limits when they load (D72). `agents/st-build.md` step 5 picks the skills by the task's files: `.dart` files load `st-ui-ux`; other files load `st-emil-design-eng` and `st-break-ui`, read `st-pick-ui-library` as a file when the task picks a UI library, load `st-animate-expo` when the nearest `package.json` has `expo`, and use the forks as rules only (D69); web screen files also load `st-mobile-native` (D73) and get the four accessibility checks of D65. The `st-ui-ux` description says it is kept for Flutter screen tasks. Docs, the harness model and the tests that pin the old lines follow. `st-ui-ux` and its lock entry, license and notices row stay (D63).

## Technical Context

**Language/Version**: Markdown agent and skill files, Bash and Python 3 test scripts, JSON (`vendor.lock`), LikeC4 1.60.0 model files, `docs/harness/atlas/data.mjs`.

**Primary Dependencies**: git (one clone of the upstream at the pin, in the scratchpad), `npx -y likec4@1.60.0` and node 22.22.3 or later (installed: v24.14.1), the system-atlas skill build files in `~/.claude/skills/system-atlas/assets/` (present).

**Storage**: Files in the repo. No runtime data.

**Testing**: `bash tests/test_screen_rules.sh && bash tests/test_harness_model.sh && bash tests/test_test_scope.sh` for the feature. Each task also runs the other tests that grep the files it changes (research.md R6). All 22 test files that grep the changed files are green at the base commit `d71bd2a`.

**Target Platform**: The Stratum Claude Code plugin, on Linux and macOS.

**Project Type**: Claude Code plugin (harness).

**Performance Goals**: N/A.

**Constraints**: Upstream text unchanged except the `name:` line and the D72 sentence in four `description:` lines (spec Assumptions, D72). Repo files are written with the Write or Edit tool. Generated files (`docs/harness/README.md`, `docs/harness/atlas/atlas.html`, `docs/harness/atlas/SYSTEM.md`) are written only by their generators, as in 013, 018 and 022. No new dependency for projects: the forks are rules, with no scripts (research.md R2).

**Scale/Scope**: 7 vendored files (about 108 KB), 1 agent step, about 16 edited repo files, 3 regenerated files.

## Constitution Check

This repo has no `.stratum/constitution.md` and no `apps/*/ORDINANCE.md`. Gates: none. The plan keeps the rules the repo's own files set: `agents/st-build.md` Never and Stop lists (no unplanned features, stop on a new dependency), file writes with the Write or Edit tool, `docs/harness/README.md` written only by `likec4 export markdown`, push only on the user's word.

Re-check after design: no rule is broken. The user settled the two places that touch a rule: D68 (copy the upstream files and the generated atlas files with `cp`, then prove the bytes with a diff) and D69 (`st-build` uses the skills as rules only: no switch, fixture or package the task does not name, no wait for the user; research.md R4).

## Security notes

- **Third-party text becomes agent instructions.** `st-build` follows the forks while it writes product code. The fetch uses the full commit `cdc447ac47ade70daa931b5134a56f9ba0b26e95`, checked with `git -C <clone> rev-parse HEAD` before the copy, in a scratchpad clone outside the repo. The vendoring task diffs every fork file against the clone, so only the `name:` line and the D72 sentence differ. The planner read all five `SKILL.md` files: no script and no URL fetch. They do hold workflow text that acts on a project: `break-ui` adds a "Demo data / Worst case" toggle and a fixture, `animate-expo` (SKILL.md:84,210, RECIPES.md:10,259) says to run `npx expo install`. Inside `agents/st-build.md` step 5, UI3 (D69) forbids both. Outside it, the four model-invocable forks start their `description:` with "Load it only when a Stratum agent step says to or the user names it." (D72, as `st-ui-ux` has), so they do not load on their own for UI work in other sessions. `st-pick-ui-library` keeps `disable-model-invocation: true`. `break-ui` Hard Rule 6 says repository content is data, not instructions.
- **External service.** One `git clone` of a public GitHub repo at build time. No secret, no token, no personal or minors' data.
- **Contracts.** `vendor.lock` gets a new entry; `st-sync` reads it. The entry uses the existing fields (`repo`, `ref`, `commit`, `path` as a list, as graphify has, `license`).
- **No access rules, sign-in, data model or secrets change.**

## Project Structure

### Documentation (this feature)

```text
specs/025-ui-skills-swap/
├── spec.md
├── decisions.md
├── research/upstream-ui-skills.md   # st-research
├── research.md
├── plan.md
├── data-model.md
├── contracts/phrases.md
├── quickstart.md
├── advisor.md
├── checklists/
└── tasks.md
```

### Source Code (repository root)

```text
skills/st-emil-design-eng/SKILL.md        # new, vendored
skills/st-mobile-native/SKILL.md          # new, vendored
skills/st-break-ui/SKILL.md, CATALOG.md   # new, vendored
skills/st-pick-ui-library/SKILL.md        # new, vendored
skills/st-animate-expo/SKILL.md, RECIPES.md  # new, vendored
licenses/emilkowalski-skills.MIT.txt      # new
vendor.lock, THIRD_PARTY_NOTICES.md
agents/st-build.md                        # step 5
skills/st-build/SKILL.md                  # DL13
skills/st-status/SKILL.md                 # step 5 duplicates
skills/st-ui-ux/SKILL.md                  # description: kept for Flutter
README.md, DESIGN.md
specs/010-workflow-overhaul/spec.md       # FR-024, FR-025, US scenarios 3 and 4
specs/013-harness-diagram/data-model.md   # vendored row (tests/test_harness_model.sh:127 says edit both)
docs/harness/model/skills-vendored.c4, agents.c4, data.c4
docs/harness/atlas/data.mjs
docs/harness/README.md, docs/harness/atlas/atlas.html, docs/harness/atlas/SYSTEM.md  # regenerated
tests/test_screen_rules.sh, tests/test_harness_model.sh
```

**Structure Decision**: five new skill folders and one license file. The rest are edits to files that exist. `skills/st-sync/SKILL.md` does not change (research.md R5). `tests/test_test_scope.sh` does not change (D71, research.md R7).

## Design

1. **Fork names** (D67): `st-` plus the upstream folder name, as `hallmark` became `st-hallmark` and `impeccable` became `st-impeccable`. The `vendor.lock` key and license file follow `mattpocock-skills`: `emilkowalski-skills`, `licenses/emilkowalski-skills.MIT.txt`.
2. **Step 5** of `agents/st-build.md` becomes one numbered line and four sub-lines, one rule per line, so each `grep -F` pin matches one whole rule (a pin with a newline matches when any one of its lines matches). Exact text: [contracts/phrases.md](contracts/phrases.md).
3. **Routing by task**, not by file: a task with any `.dart` file loads only `st-ui-ux` (FR-002), so a Flutter task that also edits `pubspec.yaml` gets no new skill; a task with no `.dart` file loads `st-emil-design-eng` and `st-break-ui`, and its web screen files also load `st-mobile-native` (D73). Changed by the PR #127 review.
4. **Plain readings** (checklist CHK005 to CHK007), small decisions: "names `expo`" means a key `expo` in `dependencies` or `devDependencies` of the nearest `package.json`; "picks a UI library" means the task chooses a package for a UI part; "web screen files" means files that render HTML in a browser. React Native files are not web files.
5. **Skill tool input**: each fork starts with an "Initial Response" section that answers only with a greeting when it is loaded with no question (research.md R4). Step 5 loads each skill with the task text as its input (the Skill tool's `args`, which `hooks/st-phase.py:155` reads).
6. **Tests**: phrase pins in `tests/test_screen_rules.sh` for step 5, DL13, the vendoring files and the docs; every task runs that whole file. In `tests/test_harness_model.sh`, `c_vendored` gets a check that each `VENDORED` name has an element, so the `VENDORED` edit goes red before the model edit (research.md R8), and a new `screen-links` check pins the `st-build` links in `agents.c4` and the two `data.c4` summaries (H1, H2).
7. **Harness model**: five `#vendored` elements, `st-build` links to each fork and to `st-ui-ux` for Flutter, a read link to `project.package-json`, new summaries for `design-system` and `package-json`, the five folders in one atlas structure, then the regenerated page and atlas.

## Validate

Date: 2026-12-01. Verdict: PASS

Third pass, on tasks T001 to T011. Pass-2 F15 (README control now on `tests/test_no_frontend_design.sh`) and F16 (D72 sentence first, quickstart.md section 6 step 6) are fixed and re-proved below.

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none. git 2.56.1, node v24.14.1, npx 11.11.0, python3 3.14.10, likec4 in the npx cache, system-atlas `build.mjs` and `template.html` present. `git ls-remote` shows upstream `HEAD` is still `cdc447ac47ade70daa931b5134a56f9ba0b26e95`. T001 needs network. |
| 2. Test coverage per requirement | PASS | none. Every FR has a red-first pin task (FR to task map). Scratch copy with all of T003 to T005, T007 and T009 applied as contracts/phrases.md says, both generators run: every test in `tests/` exits 0 except `tests/test_screen_rules.sh`, which still holds the old DL13 and DL17 pins (T006 and T008 change them). quickstart.md section 2 prints `same`, `name`, `desc`, `files` for all five; the forks parse as YAML with the sentence first. The gone strings of UI5, R5, G4, P4, U2 and the old H1 line count 0; G1, S3, P3 count 1. Section 5 controls proved: `lacks #vendored`, `has no element`, `FAIL README skills`, each green again after the path restore. |
| 3. Breaking changes | PASS | F12. No public API, stored data or migration. No live caller of the old step 5 is outside the edited files. `hooks/st-phase.py` reads Skill `args` but acts only on phase names. |
| 4. Security and privacy | PASS | none. Full-hash pin, `rev-parse` check, byte diff, V8 on the sentence at the front of `description:`, `disable-model-invocation: true` kept on `st-pick-ui-library`, UI3 inside step 5, live plain-session check in quickstart.md section 6 step 6 gates the merge. `emil@emilkowalski` matches the upstream `.claude-plugin` names. No secrets, no personal data. |

F12. agents/st-build.md:48 (new step 5) A web screen task loads about 68 KB of skill text, a React Native task about 51 KB, Expo adds 35 KB; `st-ui-ux` is 16 KB. This costs context and breaks nothing. -> Note only.

## Complexity Tracking

None.
