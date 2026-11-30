# Contract: st-update migration and FigCraft version, st-sync FigCraft check

US6 (FR-013, FR-014) and US7 (FR-015, FR-016). Text and rows for `scripts/st-update.sh`,
`skills/st-update/SKILL.md`, `skills/st-sync/SKILL.md`, `README.md`, `tests/test_st_update.sh`
and `tests/test_update_rules.sh`. Each phrase row sits on one line of the built file, inside the
range its row names (lesson L3). The app rule follows decision D2 = A (plan.md).

One-time: the root file never changes, so "done" is read from the app files. Every app that got
pages has its own saved design after a yes, and D2 = A moves nothing into an app that has one. So
the script gives no row once every app has a saved design (DM-d), and the skill asks nothing
when no page moves (DM6, MV-d). A "no" writes nothing, so the next run asks again (DM8).

Own questions (Inspect F16): the `figcraft-app` and `design-move` rows never go to the
"OK to update all" gate of step 3. Each has one question of its own, asked in step 1, once per
run, also when the rest of the run stops at step 1 or gets a no at the gate. The migration
commits its own files, so it does not need step 7. A run whose only rows are these two asks no
"update all" question.

## 1. `scripts/st-update.sh`: two new audit rows and a `moves` subcommand

The two rows are added in the audit loop. `items`, `plugin` and `fix` do not change. `mark()`
leaves them as they are (no `FN` entry).

- `design-move` (US6). In the main checkout only (`c == main`): when `<c>/design/app.figcraft` is
  a file that is not empty (the cheap guard: the skill runs `cli info` only for this row, Inspect
  F21) and at least one folder of `<c>/apps/` has no `*.figcraft` file directly in its `design/`,
  add `row(c, "design-move", "design/app.figcraft", "new", "apps without a saved design: <n>")`,
  `<n>` the count of those folders. Else no row. The script reads no design file and calls no
  FigCraft program.
- `figcraft-app` (US7). One machine row, folder `-`, after the `marketplace` row. `<supported>` is
  the first `releases/download/v(\d+\.\d+\.\d+)` match in `{loc}/skills/st-design/design-tool.md`.
  `<installed>` is the first `\d+\.\d+\.\d+` in the stdout of
  `bash {loc}/scripts/st-figcraft.sh cli --version` (stdin from `/dev/null`, 10 s timeout, any
  error counts as no output). Both found: `row("-", "figcraft-app", "figcraft-cli", state,
  "<installed>, supported <supported>")`, with state `outdated` when `<installed>` is lower
  (compare the three numbers as integers), else `current`. Either missing (no FigCraft CLI, no
  version, no Install line): no row. The supported version lives only on the Install line
  (research.md R11).

### `moves <checkout>` (US6, read only, Codex plan review)

The migration preview, computed once, so the skill's one question and each app's `trim.json`
come from the same groups. Usage: `st-update.sh ... | moves <checkout>` (exactly one argument,
else the usage line and exit 2; the usage line gets ` | moves <checkout>` at its end). The bash
part passes the script's own folder (`${0%/*}`) to the Python part, which finds
`st-figcraft.sh` there. No `.stratum` check and no marketplace read: it runs before both.

1. Run `bash <script folder>/st-figcraft.sh cli info --automation-read-root <c> <c>/design/app.figcraft`
   (stdin from `/dev/null`, 30 s timeout). Exit not 0, or a timeout: print
   `Design migration not checked: <its last output line>` and exit 1.
2. Pages: each output line that matches `^page (\d+) "(.*)": ` gives a page id and a page name.
3. Screen: the name after the last ` / `, lower case, each run of other characters made one `-`,
   then only `a-z`, `0-9` and `-` kept, `-` trimmed at both ends.
4. App paths, read once: for each folder `<app>` in `<c>/apps/`, every path under it, relative to
   `<c>/apps/<app>/`, from `os.walk`, leaving out each folder named `design`, `node_modules` or
   starting with `.`. A page's candidate apps are the apps with a path that holds the screen.
5. Reasons, first match wins: no screen or no candidate: `no app`; more than one candidate:
   `more than one app: <a>, <b>` (sorted); the app's folder name holds `'`:
   `folder name has a quote`; `cd`-real path of `<c>/apps/<app>`, or of its `design/` when it
   exists, differs from that path (as Start's link rule): `folder is a link`; a `*.figcraft` file
   directly in `<c>/apps/<app>/design/`: `has its own saved design` (D2).
6. Print one line per page, in page id order, tab-separated, each field through `clean()`:
   `move\t<app>\t<id>\t<page name>` for a page with one candidate and no reason, else
   `stay\t<reason>\t<id>\t<page name>`. Exit 0. No `move` line means no move.

It writes nothing and changes no file.

Step 1, four new lines right after `Exit 1: show the line and stop.`:

```text
   Own questions, once per run, before the rules below, also when those rules stop the run: the `figcraft-app` and `design-move` rows never go to the gate of step 3.
   An `outdated` `figcraft-app` row: ask one question, "Update FigCraft <installed> to the supported <supported>?". Yes: give the command of the Install line of `<plugin root>/skills/st-design/design-tool.md` for this machine: the first of `pacman`, `apt-get` and `dnf` that `command -v` finds, with `<arch>` from `uname -m`. Never run it.
   A `design-move` row: run the Design migration section at the end. It asks at most one question and commits its own files.
   Then leave both rows out of the rules below and of every later step, the second audit of step 4 included.
```

A new line right after the `Never:` line:

```text
The design migration is the one exception to "change a user data file": it only makes new saved designs, after its own yes, and never changes `design/app.figcraft`.
```

A new section at the end of the file, after that line:

```text
## Design migration

For a `design-move` row. `<fc>` is `bash <plugin root>/scripts/st-figcraft.sh`. `<c>` is the row's checkout.
Run `bash <script> moves '<c>'` once. It reads `design/app.figcraft` and changes nothing. Exit 1: show its line and ask nothing.
Its `move` lines give each app's page ids. Its `stay` lines give each page that stays in `design/app.figcraft`, with the reason: no app, more than one app, folder name has a quote, folder is a link, has its own saved design. No question per page.
No `move` line: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
Show the `move` lines per app and the `stay` lines. Then ask once: move them, or no. No: change nothing.
A no writes nothing, so the next st-update run asks again.
Yes, per app of the `move` lines: `mkdir -p '<c>/apps/<app>/design/.read/migrate'`.
With the Write tool, write `trim.json` there: for each id on a line of the `moves` output that is not a `move` line of this app, a `page.select` with `{"id": <id>}` and then a `page.delete` with `{}`.
Run `<fc> cli run '<c>/apps/<app>/design/.read/migrate/trim.json' --in '<c>/design/app.figcraft' --out '<c>/apps/<app>/design/<app>.figcraft' --automation-read-root '<c>' --automation-write-root '<c>/apps/<app>/design'`.
Check that `<fc> cli info` of the new file lists exactly the moved pages, and that `sha256sum` of `design/app.figcraft` is the same as before the run.
A failed step or check: report it, remove the app file this run wrote, and go on with the next app.
Commit the new app files in one Bash call: `git -C '<c>' add -- <files> && git -C '<c>' commit -m 'chore(stratum): move app screens out of design/app.figcraft' -m '<one line per app>' -- <files>`.
A denied commit: quote the deny reason and give the exact command.
Report: the pages moved per app, the apps left out and why, and the pages that stay.
```

`page.select` takes the page id that `info` prints (`page <id> "<name>"`), not the page's place.
Ids stay the same after a delete, so the order of the pairs does not matter (Inspect F15).

## 3. `skills/st-sync/SKILL.md`

Step 4 gets two new lines after its graphify text. No step number moves (Inspect F14), so row S6
of `tests/test_test_scope.sh` and "`skills/st-sync/SKILL.md` step 5" in
`skills/st-design/engine.md:5` stay true.

```text
   FigCraft: run `gh release view -R storytold/figcraft --json tagName -q .tagName`. When its version is newer than the `v<N.N.N>` in `releases/download/` on the Install line of `skills/st-design/design-tool.md`, report both.
   On the maintainer's OK, change the old version to the new one in both places on that line (`<rel>` and `<pkg>`), run `bash tests/test_design_lane.sh` and `bash tests/test_st_update.sh`, and commit `sync(figcraft): supported version (v<old>..v<new>)`. The floor in `scripts/st-figcraft.sh` `check` does not change.
```

## 3b. `README.md` (Inspect F1, F23)

A new line of its own right after line 112 (`In the Full lane, a task that makes a new screen goes
to the Design lane ...`), the end of the Design lane paragraph:

```text
In a monorepo, custom design screens of an app that are still in `design/app.figcraft` stay there until `/stratum:st-update` moves them into the app's own saved design.
```

## 4. Rows in `tests/test_update_rules.sh`

A new block with the form `id|file|start|end|phrase`, and a helper that greps only the lines
from the first line that matches the `start` regex up to, not including, the next line that
matches the `end` regex (`end` empty: to the end of the file). For example:
`scoped() { awk -v s="$3" -v e="$4" 'on && e != "" && $0 ~ e { exit } $0 ~ s { on = 1 } on' "$root/$2" | grep -qF -- "$5"; }`.
The regexes use `[.]` and `[*]`, not backslashes, because `awk -v` turns `\.` into `.` with a
warning. The README row is whole-file, as the README rows of the file are today.

```text
OQ1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|Own questions, once per run, before the rules below, also when those rules stop the run: the `figcraft-app` and `design-move` rows never go to the gate of step 3.
FV1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|An `outdated` `figcraft-app` row: ask one question, "Update FigCraft <installed> to the supported <supported>?".
FV2|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|the first of `pacman`, `apt-get` and `dnf` that `command -v` finds, with `<arch>` from `uname -m`. Never run it.
DM1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|A `design-move` row: run the Design migration section at the end. It asks at most one question and commits its own files.
DM2|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|Then leave both rows out of the rules below and of every later step, the second audit of step 4 included.
DM3|skills/st-update/SKILL.md|^Never:|^## Design migration|The design migration is the one exception to "change a user data file": it only makes new saved designs, after its own yes, and never changes `design/app.figcraft`.
DM4|skills/st-update/SKILL.md|^## Design migration||Run `bash <script> moves '<c>'` once. It reads `design/app.figcraft` and changes nothing. Exit 1: show its line and ask nothing.
DM5|skills/st-update/SKILL.md|^## Design migration||with the reason: no app, more than one app, folder name has a quote, folder is a link, has its own saved design. No question per page.
DM6|skills/st-update/SKILL.md|^## Design migration||No `move` line: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
DM7|skills/st-update/SKILL.md|^## Design migration||Then ask once: move them, or no. No: change nothing.
DM8|skills/st-update/SKILL.md|^## Design migration||A no writes nothing, so the next st-update run asks again.
DM9|skills/st-update/SKILL.md|^## Design migration||for each id on a line of the `moves` output that is not a `move` line of this app, a `page.select` with `{"id": <id>}` and then a `page.delete` with `{}`.
DM10|skills/st-update/SKILL.md|^## Design migration||--in '<c>/design/app.figcraft' --out '<c>/apps/<app>/design/<app>.figcraft'
DM11|skills/st-update/SKILL.md|^## Design migration||and that `sha256sum` of `design/app.figcraft` is the same as before the run.
DM12|skills/st-update/SKILL.md|^## Design migration||git -C '<c>' commit -m 'chore(stratum): move app screens out of design/app.figcraft'
DM13|README.md|||stay there until `/stratum:st-update` moves them into the app's own saved design.
SY1|skills/st-sync/SKILL.md|^4[.] |^5[.] |FigCraft: run `gh release view -R storytold/figcraft --json tagName -q .tagName`.
SY2|skills/st-sync/SKILL.md|^4[.] |^5[.] |commit `sync(figcraft): supported version (v<old>..v<new>)`. The floor in `scripts/st-figcraft.sh` `check` does not change.
```

A row with an empty `start` greps the whole file. Negative control: move the `FV1` sentence into
step 8, and `FV1` goes red while a whole-file grep stays green.

## 5. Cases in `tests/test_st_update.sh`

Added at the end, before `exit "$fail"`, in this order. Existing cases do not change: the
fixture's fake `design-tool.md` has no Install line and the fixture has no `design/app.figcraft`,
so neither new row shows in them.

- DM-a: `printf x > "$tmp/proj/design/app.figcraft"` (after `mkdir -p`). `audit "$tmp/proj"`:
  `state "$tmp/proj" design-move design/app.figcraft` is `new`, and the row's detail holds
  `apps without a saved design: 1` (the fixture has `apps/a`). The same two paths made in
  `$tmp/proj-wt` (`design/app.figcraft` and `apps/b/`) give no `design-move` row for
  `$tmp/proj-wt`.
- DM-b: `mv "$tmp/proj/apps" "$tmp/apps.off"` with `design/app.figcraft` still there: no
  `design-move` row. Move it back.
- DM-d, the run after a migration (one-time): `mkdir -p "$tmp/proj/apps/a/design"` and
  `printf x > "$tmp/proj/apps/a/design/a.figcraft"` (what a yes writes). `audit "$tmp/proj"`: no
  `design-move` row. One check holds both halves: DM-a's `new` row before, and no row after. It is
  red before T008 (no `new` row yet). Then remove `apps/a/design/a.figcraft` and `apps/a/design/`
  again.
- DM-e, a `*.figcraft` file only in a subfolder: `mkdir -p "$tmp/proj/apps/a/design/.read"` and
  `printf x > "$tmp/proj/apps/a/design/.read/x.figcraft"`: the `design-move` row is `new` (only
  files directly in `design/` count). Remove them again.
- DM-f, an empty root file: `: > "$tmp/proj/design/app.figcraft"`: no `design-move` row (Inspect
  F21 guard).
- DM-c: remove `$tmp/proj/design/app.figcraft`: no `design-move` row.
- FV-a: append `` `<rel>` is `https://github.com/storytold/figcraft/releases/download/v0.16.0`. `` to
  `$tmp/mkt/skills/st-design/design-tool.md`, copy `scripts/st-figcraft.sh` to
  `$tmp/mkt/scripts/`, and put a fake `$tmp/bin/figcraft-cli` that prints `figcraft-cli 0.15.9`.
  `audit "$tmp/proj"`: `state - figcraft-app figcraft-cli` is `outdated`, detail
  `0.15.9, supported 0.16.0`.
- FV-b: the fake prints `figcraft-cli 0.16.0`: `current`. Then `figcraft-cli 0.18.1`: `current`.
- FV-c: the fake prints nothing: no `figcraft-app` row.
- FV-d: the fake prints `figcraft-cli 0.9.0`: `outdated` (9 is lower than 16).
- FV-e: remove the Install line again: no `figcraft-app` row.
- Each case: `snap` before and after the audit is the same (the audit writes nothing).

The fake `$tmp/bin/figcraft-cli` of the FV and MV cases is one script: `--version` prints the
contents of `$tmp/fc-version`; `info` prints `$tmp/fc-info` and exits 0, or, when `$tmp/fc-fail`
exists, prints `error: bad file` on stderr and exits 1; anything else exits 1.

`moves` cases (Codex plan review). Project `$tmp/mv` (no git, no `.stratum`):
`design/app.figcraft` (any bytes), `apps/admin/src/settings.ts`, `apps/admin/src/billing.ts`,
`apps/admin/src/reports.ts`, `apps/web/src/booking.ts`, `apps/web/src/reports.ts`,
`apps/o'q/src/profile.ts`, and `apps/web/node_modules/landing.js` (left out by the walk).
`$tmp/fc-info` holds a header line and, with ids that are not places:
`page 2 "Admin / settings": 0 nodes, 0 top-level`, `page 3 "Rider / booking": …`,
`page 4 "landing": …`, `page 5 "Shared / reports": …`, `page 6 "Admin / billing": …`,
`page 7 "Q / profile": …`. Run `bash "$script" moves "$tmp/mv"`:

- MV-a, one app, two pages: lines `move	admin	2	Admin / settings` and
  `move	admin	6	Admin / billing`.
- MV-b, two apps: line `move	web	3	Rider / booking` beside MV-a's lines.
- MV-c, unclear page: `stay	no app	4	landing` (the `node_modules` file does not count).
- MV-d, a page in two apps: `stay	more than one app: admin, web	5	Shared / reports`.
- MV-e, quoted name: `stay	folder name has a quote	7	Q / profile`.
- MV-a to MV-e: the output is exactly these 6 lines, in id order, and exit 0.
- MV-f, an app with a saved design: `printf x > "$tmp/mv/apps/web/design/web.figcraft"` (after
  `mkdir -p`): the `web` line becomes `stay	has its own saved design	3	Rider / booking`, the
  other lines stay. This is the run after a migration: no `move` line for `web`.
- MV-g, `cli info` fails: `touch "$tmp/fc-fail"`: exit 1 and the one line
  `Design migration not checked: error: bad file`. Remove `$tmp/fc-fail`.
- MV-h, usage: `moves` with no argument: exit 2.
- Each MV case: `find "$tmp/mv" -type f | sort | xargs sha256sum` is the same before and after
  (read only).

Negative controls: compare the versions as text (FV-d goes red: `"0.9.0" > "0.16.0"`); drop the
`c == main` test (DM-a's worktree check goes red); drop the `apps/` folder test (DM-b goes red);
drop the "no saved design" test (DM-d goes red); count `*.figcraft` files in subfolders too
(DM-e goes red); drop the empty-file guard (DM-f goes red); in `moves`, take the first candidate
app (MV-d goes red); skip the D2 test (MV-f goes red); skip the quote test (MV-e goes red); read
the page place, not the id (MV-a goes red).
