# 003 statusline-fixes

What: GitHub issue #138. A `.stratum/powerline.json` that is valid JSON but not an object (for
example `[]`) no longer crashes `statusline/st-statusline.sh`: the defaults are used. Both
statusline scripts read the Ponytail mode from the per-project file the hooks write
(`<config dir>/ponytail-modes/<sha256 of the normalized project dir>`), not from the shared
`.ponytail-active`.
FRs: none new. Bug fix of current behavior. Nearest: FR-006 and FR-012 (the `statusLine` runs
`st-statusline.sh`), FR-013 (`powerline.json` is user data, read only).
Impact area: screens

## Decisions (defaults planned below)
- D1. Project dir = `workspace.project_dir or workspace.current_dir` from the statusline input,
  taken before the `.stratum` walk-up changes `proj` (`statusline/st-statusline.sh:21-26`). Set:
  read `config_dir/ponytail-modes/<key>`, with the writer's key rule (Files below). Not set: read the shared
  flag. No fallback from the per-project file to the shared flag, same as `readMode()`
  (`hooks/ponytail/ponytail-runtime.js:75-81`). Empty or missing means `off`, as now.
- D2. `hooks/ponytail/ponytail-statusline.sh` cannot `require` `ponytail-runtime.js`.
  `ponytail-activate.js:106-107,125` copies the script alone into the config dir
  (`~/.claude/ponytail-statusline.sh`), and the `statusLine` runs that copy, so
  `$(dirname "$0")/ponytail-runtime.js` does not exist there. The script computes the key itself
  in one `node -e` call (`path.normalize` and `crypto` sha256, the same calls as
  `ponytail-runtime.js:54-56`) and prints the flag path. Lines 4-18 stay as they are, so the
  output is the same as now: nothing when the file is missing, `[PONYTAIL]` when it is empty.
  The project dir is `project_dir || current_dir`, the same as D1.
- D3. `powerline.json` shape check is top level only (`isinstance(over, dict)`). A nested key of
  the wrong shape (for example `{"colors": []}`) is out of scope.
- D4. The shared flag is still written by `setMode()`. Out of scope: `docs/harness/model/hooks.c4`
  edges, the `ponytail-activate.js:6` comment, and `docs/harness/atlas/SYSTEM.md` Q-N2.

## Files
- `statusline/st-statusline.sh:11` - add `hashlib` to the import line.
- `statusline/st-statusline.sh:21-22` - keep the project dir from line 21, trimmed, in its own name
  (`pdir = (proj or "").strip()`) before the walk-up.
- `statusline/st-statusline.sh:42-46` - key the same way as the writer
  (`ponytail-runtime.js:51-56`): if `pdir` is set, `p = os.path.normpath(pdir)`, drop
  one slash when `p` starts with `//`, add `/` back when `pdir` ends with `/` and `p`
  does not (node's `path.normalize` keeps a trailing slash and folds a leading `//`); open
  `os.path.join(config_dir, "ponytail-modes", hashlib.sha256(p.encode()).hexdigest())`. Dir not
  set: `os.path.join(config_dir, ".ponytail-active")`. Same `try`, `except OSError` and
  `or "off"`.
- `statusline/st-statusline.sh:67-71` - load the project file in the `try`, set the value to `{}`
  on `OSError` or `ValueError`, and call `merge(cfg, over)` only when `isinstance(over, dict)`.
- `hooks/ponytail/ponytail-statusline.sh:2-3` - `flag=$(node -e '...')`: read stdin, parse it in a
  `try`, take `workspace.project_dir || workspace.current_dir`, base dir
  `process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude')` (as `getClaudeDir()`),
  trim the dir as `ponytail-runtime.js:51` does, print
  `<base>/ponytail-modes/<sha256(path.normalize(dir))>` when the dir is set, else
  `<base>/.ponytail-active`. The line 2 comment stays (still true). Lines 4-18 unchanged.
- `hooks/ponytail/ponytail-runtime.js:49-50` - the `ponytail:` comment becomes one line: "sessions
  in the SAME repo still share one mode (last write wins); key by session_id if it matters". It
  drops "the statusline scripts read the shared flag". The line 59 comment stays: the statusline
  still reads the shared flag when it has no project dir. The tests write through the real
  `setMode()`, so a key change that the statusline scripts miss goes red.

## Tests (written first, must fail before the build)
All in `tests/test_statusline.sh`, temp `HOME` as the file does now. Command:
`bash tests/test_statusline.sh`
- Setup (line 19) - the per-project file is written by the real writer, in a clean env so
  `PLUGIN_DATA`, `COPILOT_PLUGIN_DATA` or `CLAUDE_CONFIG_DIR` of the caller cannot send the write
  outside the temp home: `env -i PATH="$PATH" HOME="$tmp/home"
  CLAUDE_PROJECT_DIR="$tmp/home/proj" node -e
  'require(process.argv[1]).setMode("full")' "$root/hooks/ponytail/ponytail-runtime.js"`, its
  path kept as `pf` (the one file under `$tmp/home/.claude/ponytail-modes/`), and the shared flag
  removed. The existing ponytail checks (lines 30, 36, 55, 120) then read only the per-project
  file. This also proves the Python key equals the node key. Red today: no shared flag gives
  `Ponytail off`.
- Line 30 "line 2: model, ponytail left; commit right" - also asserts no level word after
  `Ponytail`, so the per-project `full` is read (no shared flag gives `Ponytail off`).
- Line 33 "ponytail off: level shown" - sets the shared flag to `full` first, writes `off` to
  `$pf`, restores `full` to `$pf` and removes the shared flag after.
- T1 "powerline.json is a list: defaults used" - `.stratum/powerline.json` = `[]`: exit 0 and
  line 1 has `Stratum`, and the config the bunx stub saved (`$tmp/seen-config.json`) is the same
  as with no project file. Red today: `AttributeError`, exit 1, no output.
- T2 "per-project ponytail mode beats the shared flag" - `$pf` = `lite`, shared flag = `ultra`:
  line 2 has `Ponytail lite`. Red today: `Ponytail ultra`. Restore `$pf` to `full` and remove
  the shared flag after.
- T3 "ponytail-statusline.sh copy shows the per-project mode" - copy
  `hooks/ponytail/ponytail-statusline.sh` to `$tmp/home/.claude/` (as `ponytail-activate.js`
  does), `$pf` = `lite`, shared flag = `ultra`, stdin
  `{"workspace":{"project_dir":"$tmp/home/proj"}}`, `HOME="$tmp/home" CLAUDE_CONFIG_DIR=`: the
  output without colors is `[PONYTAIL:LITE]`. Red today: `[PONYTAIL:ULTRA]`. Running the copy
  catches a `require` of `ponytail-runtime.js` by a relative path.
- T3b "ponytail-statusline.sh: no per-project file, no badge" - same copy, shared flag `ultra`,
  stdin project dir `$tmp/home/other` (no file): empty output, exit 0. Red today:
  `[PONYTAIL:ULTRA]`.
- T4 "Stratum: no per-project file, shared flag ignored" - shared flag `ultra`, input
  `current_dir` = `$tmp/home/other` (no mode file): line 2 has `Ponytail off`. Red today:
  `Ponytail ultra`.
- T5 "no project dir: both scripts show the shared flag" - shared flag `ultra`, stdin `{}`:
  `st-statusline.sh` shows `Ponytail ultra` and the `ponytail-statusline.sh` copy prints
  `[PONYTAIL:ULTRA]`.
- T6 "session moved into a subdir: key is project_dir" - a mode file `lite` for
  `$tmp/home/proj` and `ultra` for `$tmp/home/proj/sub`, both written by `setMode` in the clean
  env, then the shared flag set to `off`; input `project_dir` = `$tmp/home/proj`, `current_dir` =
  `$tmp/home/proj/sub`: both scripts show `lite`. A session started in the subdir (both dirs
  `$tmp/home/proj/sub`, which has no `.stratum`): Stratum shows `ultra`, so the key is not the
  `.stratum` root after the walk-up.
- T7 "key matches the writer for a trailing slash" - `setMode("lite")` with
  `CLAUDE_PROJECT_DIR="$tmp/home/tr/"`, then the shared flag set to `ultra` (`setMode` writes it
  too); input `project_dir` = `$tmp/home/tr/`: both scripts show `lite`.
- Teardown after T7: `ponytail-modes` removed, `full` written for `$tmp/home/proj` with `setMode`, then the shared flag and the copied script removed.
- Unchanged, run after: `bash tests/test_st_update.sh` (it names `st-statusline.sh` paths only).

## Risks
- R1. Three copies of the key logic: `ponytail-runtime.js:54-56`, `st-statusline.sh` (Python),
  `ponytail-statusline.sh` (node). Setup above writes through the real writer, so a Python drift
  goes red. The node copy uses the same calls as the runtime.
- R2. `os.path.normpath` and `path.normalize` differ on a trailing slash and a leading `//`
  (checked: `/a/b/` gives `/a/b` and `/a/b/`, `//a/b` gives `//a/b` and `/a/b`). The Python key
  corrects both (Files above), and T7 checks the trailing slash against the real writer.
- R3. `ponytail-statusline.sh` now needs `node` on `PATH`. The ponytail hooks already need it.
  Without node the badge is empty.
- R4. Hosts whose state dir is not the Claude config dir (Codex, Copilot, Qoder, CodeBuddy,
  Cursor, `ponytail-runtime.js:35-42`) are not covered. Both statusline scripts already read only
  the Claude config dir.
