# Contract: mutation script

File: `specs/031-atlas-count-check/mutate.py`. Written with the Write tool in the build. Run: `python3 specs/031-atlas-count-check/mutate.py` from the project root. It proves SC-002 and FR-003. It is not a test file of the suite (the suite runs only `tests/*`).

## Copy

- `tempfile.mkdtemp()`, removed at the end. Never the worktree.
- Copy only what the atlas check reads, with `shutil.copytree` (`symlinks=True`, ignore `__pycache__`): `docs/harness`, `skills`, `agents`, `hooks`, `statusline`, `scripts`, `procedures`, and the file `specs/013-harness-diagram/decisions.md`. No `.git`.
- Run each case as `bash <project>/tests/test_harness_model.sh atlas` with `ST_ROOT=<copy>`, stdin from `/dev/null`.

## Cases

Each case: restore the three atlas files in the copy from the project, change one number, run, and check. A number is found by `re.escape(before) + r"(\d+)" + re.escape(after)`, first match only, and must exist (else the script fails with `NOMATCH <file> <before>N<after>`). The new number is the old number + 1.

Caught means: exit code 1, and the output has a line that starts with `FAIL atlas: docs/harness/atlas/<file>: ` and contains `found <old+1>,` and `real <key> count is <old>` with no digit after `<old>`, with `<key>` from the table.

| File | before | after | key |
|------|--------|-------|-----|
| data.mjs | `Plugin files mapped', v: '` | `'` | files |
| atlas.html | `"Plugin files mapped","v":"` | `"` | files |
| data.mjs, SYSTEM.md | `the ` | ` skill, agent` | files |
| data.mjs, SYSTEM.md | `into ` | ` structures` | structures |
| data.mjs, SYSTEM.md | `Its ` | ` open questions` | open |
| SYSTEM.md | `**` | ` open · ` | open |
| SYSTEM.md | ` · ` | ` resolved**` | resolved |
| data.mjs, SYSTEM.md | `The ` | ` skills,` | skills |
| data.mjs, SYSTEM.md | `skills, ` | ` agents,` | agents |
| data.mjs, SYSTEM.md | (empty) | ` hook files,` | hooks |
| data.mjs, SYSTEM.md | (empty) | ` statusline files` | statusline |
| data.mjs, SYSTEM.md | `statusline files, ` | ` scripts,` | scripts |
| data.mjs, SYSTEM.md | `scripts, ` | ` procedures and` | procedures |
| data.mjs, SYSTEM.md | (empty) | ` skill folders` | skills |
| data.mjs, SYSTEM.md | (empty) | ` agent files` | agents |
| data.mjs, SYSTEM.md | `hooks.json and ` | ` hook files` | hooks/ |
| data.mjs, SYSTEM.md | (empty) | ` ponytail hook files` | ponytail |
| data.mjs, SYSTEM.md | (empty) | ` shell scripts` | scripts |
| data.mjs, SYSTEM.md | (empty) | ` step files` | procedures |

That is 16 cases in data.mjs, 17 in SYSTEM.md and 1 in atlas.html: 34.

The table finds numbers by their words, so it works before and after Q-N1 closes.

## Extra cases

- Control: the copy with no change. Pass means exit 0 and a line that starts with `ok   atlas`. If the control fails, the script stops and exits 1 (a red control makes every case look caught).
- Removed phrase: in data.mjs, replace the match of `\d+ skill folders` with `skill folders`. Caught means exit 1 and a line that starts with `FAIL atlas: docs/harness/atlas/data.mjs: ` and contains `no '` and `(skills count)`.
- Typed tokens: six cases, in the table below. In the file, the first match of `re.escape(before) + r"(\d+)" + re.escape(after)` gets the token in place of the number N. Caught means exit 1 and a line that starts with `FAIL atlas: docs/harness/atlas/<file>: ` and contains `found <token>, real <key> count is `. A `no '<rule>'` line does not count.
- Missing SYSTEM.md: delete `docs/harness/atlas/SYSTEM.md` in the copy. Caught means exit 1, a line that starts with `FAIL atlas: ` and contains `docs/harness/atlas/SYSTEM.md`, and no line that contains `Traceback`. Each case starts with a restore, so SYSTEM.md is back before the next case.

Typed-token cases:

| File | before | after | key | token | label |
|------|--------|-------|-----|-------|-------|
| data.mjs | (empty) | ` skill folders` | skills | `1,` and N as three digits (`1,048`) | `thousands 1,N skill folders` |
| data.mjs | `Plugin files mapped', v: '` | `'` | files | N and `,000` | `thousands Plugin files mapped N,000` |
| SYSTEM.md | (empty) | ` skill folders` | skills | `-N` | `sign -N skill folders` |
| SYSTEM.md | (empty) | ` skill folders` | skills | `Ne3` | `exponent Ne3 skill folders` |
| atlas.html | `"Plugin files mapped","v":"` | `"` | files | `-N` | `sign Plugin files mapped -N` |
| atlas.html | `"Plugin files mapped","v":"` | `"` | files | `Ne3` | `exponent Plugin files mapped Ne3` |

## Output

One line per case: `caught <file> <before>N<after>` or `MISSED <file> <before>N<after>`. The removed-phrase case prints `caught data.mjs removed N skill folders` or `MISSED data.mjs removed N skill folders`. Each typed-token case prints `caught` or `MISSED`, its file and its label from the table (for example `caught SYSTEM.md sign -N skill folders`). The missing-file case prints `caught SYSTEM.md removed` or `MISSED SYSTEM.md removed`. Then `<c> of 42 caught`: the 34 table cases, the removed-phrase case, the six typed-token cases and the missing-file case. Exit 0 only when the control passes and all 42 are caught.

A `NOMATCH` line (`NOMATCH <file> <before>N<after>` for a table case or a typed-token case, or `NOMATCH data.mjs N skill folders` for the removed phrase) stops the run with exit 1. A red control prints the atlas output of the unchanged copy, then `FAIL control: the unchanged copy does not pass the atlas check`, and the run stops with exit 1 before any case.
