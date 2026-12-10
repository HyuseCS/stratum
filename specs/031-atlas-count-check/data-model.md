# Data Model: Atlas count check

No stored data. Two in-memory shapes inside `c_atlas` of `tests/test_harness_model.sh`.

## Real counts (`real`, a dict)

Computed each run, never typed (D160).

| Key | Source | Today |
|-----|--------|-------|
| `skills`, `agents`, `hooks`, `statusline`, `scripts`, `procedures` | `len(listing(d, keep, r))` for each `HARNESS` row | 48, 17, 17, 3, 16, 10 |
| `files` | `len(files)`, all six listings together (the value `c_atlas` already prints) | 111 |
| `hooks/` | hook listing paths with one `/` (top of `hooks/`), minus `hooks/commands.json` and `hooks/hooks.json` | 7 |
| `ponytail` | hook listing paths that start with `hooks/ponytail/` | 8 |
| `structures` | `len(nodes)` | 24 |
| `open` | from the node JSON: `cond` items with no `r` and no `to` | 10 now, 9 after Q-N1 |
| `resolved` | from the node JSON: `cond` items with `r` or `to` | 0 now, 1 after Q-N1 |

`files` must be built from the same per-folder listings, so `listing()` runs once per folder: today's line `files = [p for d, keep, r in HARNESS for p in listing(d, keep, r)]` becomes a dict of listings per folder and `files` is their join.

The node script in `atlas()` adds two fields to its JSON: `open` and `resolved`, counted over `NODES.flatMap((n) => n.cond || [])` with the builder rule (`c.r || c.to` is resolved).

## Typed count row (`COUNTS`, a list)

`(regex, key, files)`. The regex has one number group. `files` names the atlas files (under `docs/harness/atlas/`) where the phrase must be found. B = `["data.mjs", "SYSTEM.md"]`.

| Regex | Key | Files |
|-------|-----|-------|
| `Plugin files mapped\W+v\W+(\d+)` | files | data.mjs, atlas.html |
| `the (\d+) skill, agent` | files | B |
| `into (\d+) structures` | structures | B |
| `Its (\d+) open questions` | open | B |
| `(\d+) open · ` | open | SYSTEM.md |
| ` · (\d+) resolved` | resolved | SYSTEM.md |
| `The (\d+) skills,` | skills | B |
| `(\d+) skill folders` | skills | B |
| `skills, (\d+) agents,` | agents | B |
| `(\d+) agent files` | agents | B |
| `(\d+) hook files,` | hooks | B |
| `hooks.json and (\d+) hook files` | hooks/ | B |
| `(\d+) ponytail hook files` | ponytail | B |
| `(\d+) statusline files` | statusline | B |
| `statusline files, (\d+) scripts,` | scripts | B |
| `(\d+) shell scripts` | scripts | B |
| `scripts, (\d+) procedures and` | procedures | B |
| `(\d+) step files` | procedures | B |

18 rows, 34 typed numbers today. Each regex was run over the three files at plan time: each matches exactly once in each file it lists and nowhere else among the three (see research.md R2).

Rules:

- No match in a listed file: fail, not found (FR-003).
- Each match not equal to `real[key]`: fail with both numbers (FR-002, FR-004).
- The comma in `(\d+) hook files,` tells the 17 (weOwn) from the 7 (`hooks.json and 7 hook files` ends the line, no comma).
- Number words ("eight files" in node N) are not checked (D163).

Failure line forms are in [contracts/count-check.md](contracts/count-check.md).

## Q-N1 state

`{ q }` (open) becomes `{ q, r }` (resolved). Exact text in [contracts/q-n1.md](contracts/q-n1.md).
