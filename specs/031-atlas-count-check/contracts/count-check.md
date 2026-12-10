# Contract: atlas count check output

Command: `bash tests/test_harness_model.sh atlas` (`ST_ROOT=<copy>` runs it on a copy).

## Pass

One line, exit 0. The existing `done(...)` line gets one more part:

```text
ok   atlas: 24 structures name only model elements and views, 111 harness files are each in one structure, 20 decisions each have a DECISIONS row, 10 questions render in atlas.html, <K> typed counts match the repo
```

`<K>` is the number of typed numbers found (34 today: 18 rows, 16 of them in two files, see [data-model.md](../data-model.md)).

## Fail

Exit 1. One line per wrong or missing count. `<path>` is `docs/harness/atlas/<file>`, `<rx>` is the row regex as written in the table, `<key>` is the real-count key.

- Wrong number: `FAIL atlas: <path>: '<rx>' found <typed>, real <key> count is <real>`
- Not found: `FAIL atlas: <path>: no '<rx>' (<key> count)`

Example: `FAIL atlas: docs/harness/atlas/data.mjs: '(\d+) skill folders' found 47, real skills count is 48`

Each line names the file, the count and both numbers (FR-004).

## Skip

With no node, the atlas check prints `SKIP atlas: node not found` and the count check does not run (unchanged).
