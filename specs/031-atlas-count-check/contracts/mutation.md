# Contract: mutation script

File: `specs/031-atlas-count-check/mutate.py`. Written with the Write tool in the build. Run: `python3 specs/031-atlas-count-check/mutate.py` from the project root. It proves SC-002 and FR-003. It is not a test file of the suite (the suite runs only `tests/*`).

## Copy

- `tempfile.mkdtemp()`, removed at the end. Never the worktree.
- Copy only what the atlas check reads, with `shutil.copytree` (`symlinks=True`, ignore `__pycache__`): `docs/harness`, `skills`, `agents`, `hooks`, `statusline`, `scripts`, `procedures`, and the file `specs/013-harness-diagram/decisions.md`. No `.git`.
- Run each case as `bash <project>/tests/test_harness_model.sh atlas` with `ST_ROOT=<copy>`, stdin from `/dev/null`.

## Cases

Each case: restore the three atlas files in the copy from the project, change one number, run, and check. A number is found by `re.escape(before) + r"(\d+)" + re.escape(after)`, first match only, and must exist (else the script fails with `NOMATCH <file> <before>N<after>`). The new number is the old number + 1.

Caught means: exit code 1, and the output has a line that starts with `FAIL atlas: docs/harness/atlas/<file>: ` and contains `found <old+1>,` and `count is <old>`.

| File | before | after |
|------|--------|-------|
| data.mjs | `Plugin files mapped', v: '` | `'` |
| atlas.html | `"Plugin files mapped","v":"` | `"` |
| data.mjs, SYSTEM.md | `the ` | ` skill, agent` |
| data.mjs, SYSTEM.md | `into ` | ` structures` |
| data.mjs, SYSTEM.md | `Its ` | ` open questions` |
| SYSTEM.md | `**` | ` open · ` |
| SYSTEM.md | ` · ` | ` resolved**` |
| data.mjs, SYSTEM.md | (empty) | ` skills,` |
| data.mjs, SYSTEM.md | (empty) | ` agents,` |
| data.mjs, SYSTEM.md | (empty) | ` hook files,` |
| data.mjs, SYSTEM.md | (empty) | ` statusline files` |
| data.mjs, SYSTEM.md | (empty) | ` scripts,` |
| data.mjs, SYSTEM.md | (empty) | ` procedures and` |
| data.mjs, SYSTEM.md | (empty) | ` skill folders` |
| data.mjs, SYSTEM.md | (empty) | ` agent files` |
| data.mjs, SYSTEM.md | `hooks.json and ` | ` hook files` |
| data.mjs, SYSTEM.md | (empty) | ` ponytail hook files` |
| data.mjs, SYSTEM.md | (empty) | ` shell scripts` |
| data.mjs, SYSTEM.md | (empty) | ` step files` |

That is 16 cases in data.mjs, 17 in SYSTEM.md and 1 in atlas.html: 34.

The table finds numbers by their words, so it works before and after Q-N1 closes.

## Extra cases

- Control: the copy with no change. Pass means exit 0 and a line that starts with `ok   atlas`. If the control fails, the script stops and exits 1 (a red control makes every case look caught).
- Removed phrase: in data.mjs, replace the match of `\d+ skill folders` with `skill folders`. Caught means exit 1 and a line that starts with `FAIL atlas: docs/harness/atlas/data.mjs: no `.

## Output

One line per case: `caught <file> <before>N<after>` or `MISSED <file> <before>N<after>`, then `<c> of 35 caught`. Exit 0 only when the control passes and all 35 are caught.
