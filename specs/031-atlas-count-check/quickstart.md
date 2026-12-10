# Quickstart: Atlas count check

Run every command from the project root `/home/hyuse/Desktop/stratum-140_140`. Needs `node` and `python3`. No gate here needs an operator check.

Do not run the atlas rebuild (`META.buildCmd`, `docs/harness/atlas/data.mjs:6`). Edit the three atlas files with the Edit tool only.

## Q1. atlas.html matches data.mjs (one-time, not a test)

```bash
node --input-type=module -e 'import { readFileSync } from "node:fs"; const { NODES, META, CH } = await import("./docs/harness/atlas/data.mjs"); const l = readFileSync("docs/harness/atlas/atlas.html", "utf8").split("\n"); const ok = l.includes("const NODES = " + JSON.stringify(NODES) + ";") && l.includes("const STATS = " + JSON.stringify(META.stats) + ";") && l.includes("const CH = " + JSON.stringify(CH) + ";"); console.log(ok ? "same" : "DIFF"); process.exit(ok ? 0 : 1)'
```

Expect `same` at base (research.md R5) and after T004. Expect `DIFF` after T003 (data.mjs has `r`, atlas.html not yet).

## Q2. Atlas check

```bash
bash tests/test_harness_model.sh atlas
```

Expect one line that starts with `ok   atlas:` and ends with `34 typed counts match the repo`, exit 0. Line forms: [contracts/count-check.md](contracts/count-check.md).

## Q3. Mutation proof (SC-002, FR-003)

```bash
python3 specs/031-atlas-count-check/mutate.py
```

- Before the count check exists (T001): exit 1, every case `MISSED`, `0 of 35 caught`. The control is green.
- After T002 and after T004: exit 0, `35 of 35 caught`.
- After T007 (38 cases): exit 0, `38 of 38 caught`.
- After T011 (42 cases): exit 0, `42 of 42 caught`.

Cases: [contracts/mutation.md](contracts/mutation.md).

## Q4. Q-N1 red, then green (FR-005, FR-006)

After `r` is in data.mjs only (T003):

```bash
grep -cFf specs/031-atlas-count-check/contracts/r-text.txt docs/harness/atlas/data.mjs
bash tests/test_harness_model.sh atlas | grep '^FAIL atlas'
```

Expect `1`, then exactly the four lines of research.md R7. The r-text grep ties data.mjs to the contract, and Q1 ties atlas.html to data.mjs.

After T004:

```bash
grep -cFxf specs/031-atlas-count-check/contracts/system-md-lines.txt docs/harness/atlas/SYSTEM.md
grep -l "10 open" docs/harness/atlas/data.mjs docs/harness/atlas/SYSTEM.md docs/harness/atlas/atlas.html
grep -l "lists the [0-9]" docs/harness/atlas/data.mjs docs/harness/atlas/atlas.html
```

Expect `3`, then no file names from the two `grep -l` lines (each exits 1). Q1 prints `same`. Q2 passes.

## Q5. Full test command (SC-001, FR-008)

```bash
f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f
```

Expect no output and exit 0.

## Scope check (R1)

```bash
git status --short
```

Only these may show as changed: `docs/harness/atlas/data.mjs`, `docs/harness/atlas/SYSTEM.md`, `docs/harness/atlas/atlas.html`, `tests/test_harness_model.sh`, files under `specs/031-atlas-count-check/`, plus the worker files `.stratum/state.json`, `brief.md` and `result.md`, which are never staged.
