# Contract: `st-figcraft.sh start` with app design folders

Changes to `start` in `scripts/st-figcraft.sh` (D59, FR-001 to FR-003, FR-011). `check`, `cli`,
`mcp`, the probe, the `other` branch and every other line stay as they are.

## Behavior

`<run>` is `${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}`. `<proj>` is the project, resolved with
`cd <project> && pwd -P` as today.

1. `mkdir -p <proj>/design` as today. Start makes no other folder.
2. The write roots, in this order: `<proj>/design`, then each match of the glob
   `<proj>/apps/*/design` that is a folder (`[ -d ]`), in glob order. The app roots are the
   roots after the first. An `apps/` folder with no folders in it, a match that is a file, and an
   app with no `design/` give no root.
3. Probe `figcraft` (FigCraft answers on the port):
   1. Record line 1 does not hold a live pid and this project: the line of today,
      `FigCraft on port <port> was not started for this project. Close it, then say go.`, exit 1.
   2. Else, for each app root in order: when no line of the record after line 1 is exactly that
      path, print `FigCraft on port <port> has no write root for <dir>. Close it, then say go.`
      and exit 1. `<dir>` is the root with `<proj>/` cut from its front, for example
      `apps/admin/design`. Only the first missing root is named.
   3. Else `FigCraft: running on port <port>`, exit 0, as today.
4. Probe `free`: launch as today, with one `--automation-write-root <root>` for each root, in
   order, after `--automation-read-root <proj>`. Each root is one argument, also with spaces in it.
   The record: line 1 `<pid> <proj>` as today, then one line for each app root. With no app root
   the record is the same bytes as today. The wait loop and its lines do not change.

New code uses bash builtins only (globs, `[ ]`, `[[ ]]`, `$(<file)`, `printf`), so the stub PATH
of the tests still runs it (research.md R5). No new comment, except a `# ponytail:` line for a
deliberate shortcut.

## Test cases in `tests/test_figcraft.sh`

Existing lines F1 to F12 stay byte for byte (SC-002). New lines are added only.

- F1 record: one line. After F1, `$c/run/st-figcraft-$port` has exactly one line. Goes red when
  the record also gets `<proj>/design` or an empty app line.
- F16 record with no app root. Right after F3, on F1's FigCraft and project:
  `mkdir -p "$proj/apps/x/design"`, `start "$proj"`: exit 1,
  `FigCraft on port $port has no write root for apps/x/design. Close it, then say go.`, and
  `$c/args` still has one line.
- F13 apps. New case `mk F13` with a fake `figcraft` that writes each argument on its own line
  (`printf '%s\n' "$@" >> "$c/args"`) and then runs the same responder as `app_ok`. Folders:
  `apps/admin/design`, `apps/my app/design`, `apps/web/design`, `apps/lib/` (no `design/`), and
  `apps/file/design` as a plain file. `start "$proj"`: exit 0, `FigCraft: started on port $port`.
  `$c/args` is exactly these lines:
  `--control`, `$port`, `--automation-read-root`, `$proj`, `--automation-write-root`,
  `$proj/design`, `--automation-write-root`, `$proj/apps/admin/design`,
  `--automation-write-root`, `$proj/apps/my app/design`, `--automation-write-root`,
  `$proj/apps/web/design`. `$proj/apps/lib/design` does not exist. The record is exactly
  `<live pid> $proj`, `$proj/apps/admin/design`, `$proj/apps/my app/design`,
  `$proj/apps/web/design`, one per line.
- F14 apps again. `start "$proj"` on F13: exit 0, `FigCraft: running on port $port`, and `$c/args`
  holds one `--control` line.
- F15 new app design folder. `mkdir -p "$proj/apps/new/design"`, `start "$proj"` on F13: exit 1,
  `FigCraft on port $port has no write root for apps/new/design. Close it, then say go.`, one
  `--control` line in `$c/args`.

Negative controls (each one turns the named case red, then is undone):

- Launch with only `<proj>/design`: F13 args.
- Expand the roots unquoted: F13 args (`my app` splits).
- Skip the record compare: F15 and F16.
- Write every root into the record: F1 record: one line.

`started()` in the test reads the first word of each record line as a pid. The root lines give
words that are not pids, and `kill` on them fails with its error sent to `/dev/null`, so the trap
still stops every FigCraft fake. No change to `started()`.
