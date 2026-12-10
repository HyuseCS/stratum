# Research: Atlas count check

All facts below were checked in the worktree on 2026-12-11. No st-research files exist for this feature.

## Sources

- `tests/test_harness_model.sh` (`atlas()` :55, `HARNESS` :129, `listing()` :199, `c_atlas()` :490, `done()` :152)
- `docs/harness/atlas/data.mjs`, `SYSTEM.md`, `atlas.html`
- `hooks/ponytail/ponytail-activate.js` :104, :123
- `~/.claude/skills/system-atlas/assets/build.mjs` (read only): `md` :12, counts :28, status line :35, structure list line :65, index line :79, `NODES` :93, `STATS` :99

## Decisions

### R1. Where the check goes

- Decision: inside `c_atlas`, one table `COUNTS` and one loop, counts folded into the existing `done(...)` line (D159).
- Rationale: `c_atlas` already lists the harness files and reads the atlas JSON. `bash tests/test_harness_model.sh atlas` passes today (`ok   atlas: 24 structures ..., 111 harness files ..., 10 questions render in atlas.html`).
- Alternatives: a new check name or test file. Rejected in D159.

### R2. Regex table on today's files

- Decision: the 18 rows of [data-model.md](data-model.md).
- Rationale: each row was run with `re.findall` over the three files. Each matches once in each listed file and not in the others. `(\d+) hook files,` matches only weOwn (17). `hooks.json and (\d+) hook files` matches only the filesystem line (7). The four weOwn rows are anchored to the words before them (`The (\d+) skills,`, `skills, (\d+) agents,`, `statusline files, (\d+) scripts,`, `scripts, (\d+) procedures and`), so later prose such as "runs 2 scripts, then" does not match. They do not match `16 shell scripts` or `17 agent files`. `Plugin files mapped\W+v\W+(\d+)` matches both `'Plugin files mapped', v: '111'` (data.mjs) and `"Plugin files mapped","v":"111"` (atlas.html). `Its (\d+) open questions` and `into (\d+) structures` have no other hit. atlas.html has none of the onePara, weOwn or filesystem text. The 18 rows as written were also run on the post-Q-N1 text built in memory (the `r` added, 10 changed to 9, the three contract lines in SYSTEM.md): again 34 matches, one per listed file, none stray, open 9 and resolved 1. One atlas check run takes well under 1 s, so 36 runs in `mutate.py` need no longer timeout.
- Alternatives: bare `(\d+) hook files` matches both 17 and 7 and cannot tell them apart. Rejected. Unanchored `(\d+) skills,`, `(\d+) agents,`, `(\d+) scripts,` and `(\d+) procedures` would match later prose. Rejected.

### R3. Real counts

- Decision: from `listing()` per `HARNESS` folder, `len(nodes)`, and `open`/`resolved` added to the node JSON (D160).
- Rationale: matches today: 48, 17, 17 (7 top-level hook files after `commands.json` and `hooks.json`, 8 in `hooks/ponytail/`), 3, 16, 10, total 111, 24 structures, 10 open, 0 resolved. The 7 is computed by filtering out the two json names, not by subtracting 2, so a new json file does not shift it.

### R4. Mutation proof

- Decision: a Python script in the feature dir, `specs/031-atlas-count-check/mutate.py` ([contracts/mutation.md](contracts/mutation.md)), written with the Write tool.
- Rationale: the brief forbids file writes through shell text (`sed -i`, heredocs, redirects). A Python script changes only its temp copy. It copies only what the atlas check reads (no `.git`). It finds each number by its words and adds 1, so it runs before and after Q-N1. Feature-dir files are allowed by R1. It is not under `tests/`, so the suite does not run it.
- Alternatives: change the numbers by hand 34 times. Rejected: slow and not repeatable.

### R5. Base state of atlas.html

- Decision: the one-time check compares the whole `const NODES = ` and `const STATS = ` lines.
- Rationale: at base, `const NODES = ` equals `JSON.stringify(NODES)` of data.mjs and `const STATS = ` equals `JSON.stringify(META.stats)` (command printed `same`). The "compare only node N" fallback is not needed.

### R6. Q-N1 text and forms

- Decision: `r` text and the three SYSTEM.md lines in [contracts/q-n1.md](contracts/q-n1.md) and [contracts/system-md-lines.txt](contracts/system-md-lines.txt).
- Rationale: the SYSTEM.md lines were compared byte for byte with the builder `md()` output for the data.mjs Q-N1 `q` and the r-text.txt text: equal. `hooks/ponytail/ponytail-activate.js` has no `.ps1` text. `:104` sets `scriptName = 'ponytail-statusline.sh'` and `:123` copies it. The SYSTEM.md lines were made with the builder `md()` rules for `<code>` and `<b>` (the only tags in this text) and the builder line forms. The edit anchors `Add the file or drop the copy?' }` (data.mjs) and `Add the file or drop the copy?"}` (atlas.html) occur once each.

### R7. Expected red after `r` goes into data.mjs only

Four FAIL lines and exit 1:

1. `docs/harness/atlas/data.mjs: 'Its (\d+) open questions' found 10, real open count is 9`
2. `docs/harness/atlas/SYSTEM.md: 'Its (\d+) open questions' found 10, real open count is 9`
3. `docs/harness/atlas/SYSTEM.md: '(\d+) open · ' found 10, real open count is 9`
4. `docs/harness/atlas/SYSTEM.md: ' · (\d+) resolved' found 0, real resolved count is 1`

The one-time NODES check prints `DIFF` at that point too.

### R8. Other readers

- `tests/test_inspect.sh:267` reads five phrases from data.mjs (gates text). This feature does not change them.
- No other test reads the three atlas files. Other `10 open` text exists only in old spec folders (`specs/029-*`, `specs/030-*`), which are history and out of scope.
