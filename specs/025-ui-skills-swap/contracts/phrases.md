# Contract: phrases and pins

Exact text the build writes, and the pin that checks it. Each string is the full content of the fenced block under its id, one line, with no leading or trailing space unless the block shows it. A pin is `grep -qF -- "<string>" <file>` unless the item says otherwise. Ids that start with `DL` keep the ids of `specs/010-workflow-overhaul/contracts/phrases.md`; the others are new.

Each check in `tests/test_screen_rules.sh` is named `<id> <file or word>`, for example `UI4 agents/st-build.md`. Every task runs the whole file. H1 and H2 are not in that file: they are the `screen-links` check of `tests/test_harness_model.sh`.

## Step 5 of `agents/st-build.md` (FR-002 to FR-007, FR-014)

Replaces line 48 with five lines in this order: DL17, then UI1, UI2, UI4 and UI3, each sub-line indented three spaces as a list item under step 5. The pins below leave out the indent.

DL17:

```text
5. Screen tasks: before you build, load the screen skills for the task's files with the Skill tool, with the task text as the input, and follow the project's `DESIGN.md` if one exists.
```

UI1:

```text
- A task with any `.dart` file: load only `st-ui-ux`.
```

UI2:

```text
- A task with no `.dart` file: load `st-emil-design-eng` and `st-break-ui`. When the task picks a UI library, read `<plugin root>/skills/st-pick-ui-library/SKILL.md` with the Read tool: its frontmatter blocks the Skill tool. When the `package.json` nearest to the task's files has `expo` in `dependencies` or `devDependencies`, also load `st-animate-expo`.
```

UI4 (D65, D73), before UI3:

```text
- Web screen files (they render HTML in a browser): also load `st-mobile-native`, and build to four checks: text contrast at least 4.5:1, a name or label on every control, a visible keyboard focus, and the right HTML element for each control.
```

UI3 (D69), last, so "these skills" covers every skill above it:

```text
- Use these skills as build rules for the task's files. Add no toggle, fixture or package the task does not name, and do not wait for the user: fix each break in the task's files, and list the rest as findings.
```

UI5 (gone): this string is not in `agents/st-build.md`:

```text
load `st-ui-ux` (Skill tool) before you build
```

## `skills/st-build/SKILL.md` (FR-011)

DL13, replaces line 38:

```text
Never move a `[screen]` task to `st-build` and its screen skills without telling the user.
```

## Vendored files (FR-001, FR-008, FR-009, FR-010, FR-016)

Checks. `<s>` is each of `emil-design-eng`, `mobile-native`, `break-ui`, `pick-ui-library`, `animate-expo`.

- V1: `skills/st-<s>/SKILL.md` exists and `sed -n 2p` of it is exactly `name: st-<s>`, for all five.
- V2: `skills/st-break-ui/CATALOG.md` and `skills/st-animate-expo/RECIPES.md` exist.
- V3: `grep -qx 'disable-model-invocation: true' skills/st-pick-ui-library/SKILL.md`.
- V4: in `vendor.lock`, key `emilkowalski-skills` has `repo` `emilkowalski/skills`, `ref` `main`, `commit` `cdc447ac47ade70daa931b5134a56f9ba0b26e95`, `license` `MIT`, and `path` equal to the list in data-model.md (Python with `json`, as `lock()` in `tests/test_design_lane.sh:18-24`).
- V5: `sed -n 1p licenses/emilkowalski-skills.MIT.txt` is `MIT License`, and `grep -qxF 'Copyright (c) 2026 Emil Kowalski'` holds.
- V6: `THIRD_PARTY_NOTICES.md` holds N1 and N2.
- V7: `st-ui-ux` stays: `skills/st-ui-ux/SKILL.md` exists, `vendor.lock` has key `ui-ux-pro-max`, `licenses/ui-ux-pro-max.MIT.txt` exists, and `THIRD_PARTY_NOTICES.md` holds V7a.
- V8 (D72): for `emil-design-eng`, `mobile-native`, `break-ui` and `animate-expo`, line 3 of `skills/st-<s>/SKILL.md` starts with V8a (the D72 sentence goes right after `description: `, before the upstream text, so a shortened skill list still shows it). Line 3 of `skills/st-pick-ui-library/SKILL.md` does not hold the sentence.

V8a (one trailing space, then the upstream description text follows):

```text
description: Load it only when a Stratum agent step says to or the user names it. 
```

V7a:

```text
| `skills/st-ui-ux` | `licenses/ui-ux-pro-max.MIT.txt` |
```

N1, a table row after the `hallmark` row:

```text
| emilkowalski/skills (emil-design-eng, mobile-native, break-ui, pick-ui-library, animate-expo) | Copyright (c) 2026 Emil Kowalski | MIT | `skills/st-emil-design-eng`, `skills/st-mobile-native`, `skills/st-break-ui`, `skills/st-pick-ui-library`, `skills/st-animate-expo` | `licenses/emilkowalski-skills.MIT.txt` |
```

N2, in "Changes made by Stratum", after the end of the two-line `hallmark` item (after its `install-hook.mjs` line):

```text
- **emilkowalski/skills:** upstream `skills/<name>` is `skills/st-<name>` here. The `name:` line of each `SKILL.md` changes to `st-<name>`, and the `description:` of every fork except `st-pick-ui-library` starts with "Load it only when a Stratum agent step says to or the user names it." The rest of the text is unchanged.
```

## Docs (FR-011)

R1, `README.md`, a new row after the `st-ui-ux` row:

```text
| `st-emil-design-eng`, `st-mobile-native`, `st-break-ui`, `st-pick-ui-library`, `st-animate-expo` | Screen build rules for web and React Native: UI polish, phone fixes for web apps, worst-case data, a library list (read as a file), Expo motion. |
```

R2, `README.md` line 150 becomes:

```text
| `st-ui-ux`, `st-impeccable`, `st-hallmark` | Design build rules for Flutter, design review, new-look engine. `st-ui-ux` is deprecated: `st-build` loads it only for Flutter screen tasks. |
```

Line numbers in this section are those of `d71bd2a`, before any edit.

R3, `README.md` line 409 becomes this line (the paragraph keeps its next lines):

```text
If ponytail, impeccable, ui-ux-pro-max, graphify's skill, grilling, hallmark, or emilkowalski/skills are also installed globally,
```

R4, `README.md` line 473 becomes:

```text
Weather, hallmark, emilkowalski/skills, the theme colors of claude-powerline, and a page built from the system-atlas
```

R5 (gone): this string is not in `README.md`. G4 (gone): it is not in `DESIGN.md`.

```text
a replacement is planned
```

G1, `DESIGN.md` D11 (lines 179 to 183) becomes the block below. Pin: `Flutter (`.dart`) screen tasks still load `st-ui-ux``, which is on one line of the block.

```text
- **D11. Design.** Screen tasks outside the Design lane get build rules from five forks of
  emilkowalski/skills (#120): `st-emil-design-eng` and `st-break-ui` for every task with no
  Flutter file, `st-pick-ui-library` (read as a file) when the task picks a UI library, and
  `st-animate-expo` when the nearest `package.json` names `expo`. Web screen files also load
  `st-mobile-native` and build to four accessibility checks. Flutter (`.dart`) screen tasks still load `st-ui-ux` (ui-ux-pro-max,
  deprecated since 2026-11-26), because the forks hold no Flutter rules. impeccable reviews
  screens at each story's end. The visual-direction skill was removed in 010 (D6).
```

G1 pin:

```text
Flutter (`.dart`) screen tasks still load `st-ui-ux`
```

G2, `DESIGN.md` line 110 becomes (two leading spaces):

```text
  `st-impeccable`, `st-ui-ux`, `st-graphify`, `st-hallmark`, the five `emilkowalski/skills` forks, ponytail's skills).
```

G3, `DESIGN.md` Licenses table, a row after `hallmark`:

```text
| emil-design-eng, mobile-native, break-ui, pick-ui-library, animate-expo | emilkowalski/skills | MIT |
```

S1, `skills/st-status/SKILL.md` line 28: the brace list becomes the string below.

```text
~/.claude/skills/{grill-me,grilling,impeccable,graphify,ui-ux-pro-max,hallmark,emil-design-eng,mobile-native,break-ui,pick-ui-library,animate-expo}
```

S2 (D70, FR-015), `skills/st-status/SKILL.md` line 29 starts with three spaces and this text, then keeps `, a token-weather plugin. Name them and say` (the lines after it rewrap if needed):

```text
plugin and the `emil@emilkowalski` plugin in `~/.claude/settings.json` `enabledPlugins`
```

S3 (D70, FR-015), `skills/st-status/SKILL.md` line 30: the list of plugins that get the `"<key>": false` line also names `emil@emilkowalski`. `For each global `ponytail@ponytail` or token-weather plugin` becomes the text below, kept on one line (the lines after it rewrap if needed):

```text
`ponytail@ponytail`, `emil@emilkowalski` or token-weather plugin
```

P1, `specs/010-workflow-overhaul/spec.md` FR-024: this line replaces `  MUST stay with `st-build` + `st-ui-ux`, and `agents/st-build.md` MUST read the project's` and the lines after it rewrap:

```text
  MUST stay with `st-build` and the screen skills of `agents/st-build.md` step 5 (#120), and
```

P2, FR-025: the sentence ends `Build MUST NOT change to` and then this line:

```text
  `st-build` and its screen skills without telling the user (D5).
```

P3, US scenario 3 (line 186, after line 185 that ends ``**Then** `st-build` with``) and scenario 4 (line 189) become:

```text
   the st-build agent's step 5 screen skills builds it, reading the project's `DESIGN.md` if one exists.
```

```text
   and on "go" the screen runs again; Build never changes to `st-build` and its screen skills without telling the user.
```

P4 (gone): this string, with its backticks, is not in `specs/010-workflow-overhaul/spec.md`:

```text
`st-ui-ux`
```

U1 (FR-017), `skills/st-ui-ux/SKILL.md` line 3: the text `Deprecated: this skill is dated and a replacement is planned.` becomes the string below. The rest of the line stays.

```text
Deprecated: kept only for Flutter (.dart) screen tasks in the st-build agent's step 5.
```

U2 (gone): this string is not in `skills/st-ui-ux/SKILL.md`:

```text
this skill is dated and a replacement is planned
```

## Harness model (FR-012)

M1, `docs/harness/model/skills-vendored.c4`: five elements after `st-hallmark`, in the file's layout (`st-<s> = skill '/st-<s>' {`, `#vendored`, `summary '<text>'`, `metadata { path 'skills/st-<s>' }`). Summaries:

```text
st-emil-design-eng: UI polish rules: when and how to animate, easing, springs, component details and a review checklist.
st-mobile-native: Fixes that make a web app feel native on a phone: hover, tap flash, viewport height, input zoom and safe areas.
st-break-ui: Worst-case data checks for a screen: long names, empty and huge lists, plurals and non-Latin text, with a fix per break.
st-pick-ui-library: A curated library list for frontend tasks. It is read as a file, never loaded with the Skill tool.
st-animate-expo: Animation rules for React Native and Expo: Reanimated, Gesture Handler, Expo Router and haptics.
```

M2, `docs/harness/model/agents.c4` line 117 becomes these seven lines (two leading spaces each):

```text
  agents.st-build -[starts]-> skills.st-ui-ux 'Flutter screen task to build'
  agents.st-build -[starts]-> skills.st-emil-design-eng 'screen task to build'
  agents.st-build -[starts]-> skills.st-mobile-native 'web screen task to build'
  agents.st-build -[starts]-> skills.st-break-ui 'screen task to build'
  agents.st-build -[reads]-> skills.st-pick-ui-library 'library list when the task picks a library'
  agents.st-build -[starts]-> skills.st-animate-expo 'screen task in an Expo project'
  agents.st-build -[reads]-> project.package-json 'expo in the nearest package file'
```

H1 (`screen-links` in `tests/test_harness_model.sh`): each of the seven M2 lines (without the leading spaces) is a line of `docs/harness/model/agents.c4`, and `agents.st-build -[starts]-> skills.st-ui-ux 'screen task to build'` is not.

M3, `docs/harness/model/data.c4` summaries of `design-system` and `package-json` (H2, also in `screen-links`, pins both):

```text
The persisted design system: MASTER.md and page overrides. /st-ui-ux writes and reads it for Flutter screen tasks.
```

```text
The project package file. /st-design reads the framework and dev script port, and st-build reads it for expo.
```

M4, `docs/harness/atlas/data.mjs`: on line 83, `Eleven come from outside projects` becomes `Sixteen come from outside projects`. On line 84: after `<code>st-hallmark</code>` insert the first string; after `<code>skills.st-hallmark</code>, ` insert the second.

```text
, <code>st-emil-design-eng</code>, <code>st-mobile-native</code>, <code>st-break-ui</code>, <code>st-pick-ui-library</code>, <code>st-animate-expo</code>
```

```text
<code>skills.st-emil-design-eng</code>, <code>skills.st-mobile-native</code>, <code>skills.st-break-ui</code>, <code>skills.st-pick-ui-library</code>, <code>skills.st-animate-expo</code>, 
```

M5, `tests/test_harness_model.sh`: `VENDORED` gets `"st-emil-design-eng", "st-mobile-native", "st-break-ui", "st-pick-ui-library", "st-animate-expo"` after `"st-hallmark"`; `c_vendored` fails with `<path> has no element` for each `VENDORED` path that no element has. `specs/013-harness-diagram/data-model.md:19` changes `on the 11 vendored skills` to `on the 16 vendored skills`, and `:170` becomes `skills-vendored.c4` (16, all `#vendored`) with the five ids after `skills.st-hallmark`.
