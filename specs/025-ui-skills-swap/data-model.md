# Data Model: UI skills swap

## Vendored skill (fork)

One per upstream skill. Upstream repo `emilkowalski/skills`, commit `cdc447ac47ade70daa931b5134a56f9ba0b26e95`.

| Upstream folder | Fork folder | Files | `name:` line (line 2) | Other frontmatter |
|---|---|---|---|---|
| `skills/emil-design-eng` | `skills/st-emil-design-eng` | `SKILL.md` | `name: st-emil-design-eng` | `description` + D72 sentence |
| `skills/mobile-native` | `skills/st-mobile-native` | `SKILL.md` | `name: st-mobile-native` | `description` + D72 sentence |
| `skills/break-ui` | `skills/st-break-ui` | `SKILL.md`, `CATALOG.md` | `name: st-break-ui` | `description` + D72 sentence |
| `skills/pick-ui-library` | `skills/st-pick-ui-library` | `SKILL.md` | `name: st-pick-ui-library` | `description` and `disable-model-invocation: true` unchanged |
| `skills/animate-expo` | `skills/st-animate-expo` | `SKILL.md`, `RECIPES.md` | `name: st-animate-expo` | `description` + D72 sentence |

"D72 sentence": line 3 is `description: Load it only when a Stratum agent step says to or the user names it. ` followed by the upstream description text (upstream line 3 without its `description: ` prefix), so the sentence comes first (contracts/phrases.md V8).

Rules:
- Every byte of every fork file equals the upstream file at the pin, except line 2 of each `SKILL.md` and line 3 of the four `SKILL.md` files marked "D72 sentence".
- `CATALOG.md` and `RECIPES.md` are byte-equal to upstream.
- No other file goes in the fork folders.

## `vendor.lock` entry

Key `emilkowalski-skills`, added after `claude-powerline`, before `synced`. `synced` does not change.

| Field | Value |
|---|---|
| `repo` | `emilkowalski/skills` |
| `ref` | `main` |
| `commit` | `cdc447ac47ade70daa931b5134a56f9ba0b26e95` (40 hex characters) |
| `path` | `["skills/emil-design-eng", "skills/mobile-native", "skills/break-ui", "skills/pick-ui-library", "skills/animate-expo"]` |
| `license` | `MIT` |

The file stays valid JSON (`tests/test_no_frontend_design.sh:10`).

## License file

`licenses/emilkowalski-skills.MIT.txt`: the upstream `LICENSE` at the pin, byte-equal. Line 1 `MIT License`, line 3 `Copyright (c) 2026 Emil Kowalski`.

## Notices row and change line

In `THIRD_PARTY_NOTICES.md`, a table row after `hallmark`, and a line in "Changes made by Stratum". Exact text: [contracts/phrases.md](contracts/phrases.md) N1, N2.

## Screen skill routing (`agents/st-build.md` step 5)

Applied per screen task, not per file. A task with any `.dart` file loads only `st-ui-ux`, and no other row applies to it.

| Condition | Skills |
|---|---|
| the task has any file that ends in `.dart` | load only `st-ui-ux` |
| the task has no `.dart` file | load `st-emil-design-eng`, `st-break-ui` |
| the task picks a UI library (chooses a package for a UI part) | read `<plugin root>/skills/st-pick-ui-library/SKILL.md` with the Read tool |
| the `package.json` nearest to the task's files has the key `expo` in `dependencies` or `devDependencies` | also load `st-animate-expo` |
| the file renders HTML in a browser (web, not React Native) | also load `st-mobile-native` (D73), and build to the four checks of D65 |
| the project has `DESIGN.md` | follow it (all rows) |

Each skill is loaded with the Skill tool and the task text as its input. No `package.json` above the task's files: no `st-animate-expo`.

## Harness model elements

In `docs/harness/model/skills-vendored.c4`, five `skill` elements with `#vendored`, one summary (1 to 200 characters, at most 2 sentences), and `path 'skills/st-<name>'`. Ids and links: [contracts/phrases.md](contracts/phrases.md) M1 to M4.
