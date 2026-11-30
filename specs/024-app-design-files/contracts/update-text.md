# Contract: st-update migration and FigCraft version, st-sync FigCraft check

US6 (FR-013, FR-014) and US7 (FR-015, FR-016). Text and rows for `scripts/st-update.sh`,
`skills/st-update/SKILL.md`, `skills/st-sync/SKILL.md`, `README.md`, `tests/test_st_update.sh`
and `tests/test_update_rules.sh`. Each phrase row sits on one line of the built file, inside the
range its row names (lesson L3). The app rule follows decision D2 = A (plan.md).

One-time: the root file never changes, so "done" is read from the app files. Every app that got
pages has its own saved design after a yes, and D2 = A moves nothing into an app that has one. So
the script gives no row once every app has a saved design (DM-d), and the skill asks nothing
when no page moves (DM9). A "no" writes nothing, so the next run asks again (DM11).

Own questions (Inspect F16): the `figcraft-app` and `design-move` rows never go to the
"OK to update all" gate of step 3. Each has one question of its own, asked in step 1, once per
run, also when the rest of the run stops at step 1 or gets a no at the gate. The migration
commits its own files, so it does not need step 7. A run whose only rows are these two asks no
"update all" question.

## 1. `scripts/st-update.sh audit`: two new rows

Both are added in the audit loop. `items`, `plugin` and `fix` do not change. `mark()` leaves them
as they are (no `FN` entry).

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

## 2. `skills/st-update/SKILL.md`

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
Run `<fc> cli info '<c>/design/app.figcraft'`. It fails (also when the FigCraft CLI is missing): show `Design migration not checked: <its last line>` and ask nothing.
The screen of a page: its name after the last ` / `, in kebab case, keeping only `a-z`, `0-9` and `-`.
Its app: the one app with a path that holds the screen name, found with `find '<c>/apps' -path '*<screen>*' -not -path '*/design/*'` (the FR-004 rule of the Saved design line of `<plugin root>/skills/st-design/design-tool.md`).
No match, or matches in more than one app: the page stays in `design/app.figcraft` and is listed. No question per page.
An app with a `*.figcraft` file directly in `apps/<app>/design/`: move nothing for it, and list it as `has its own saved design`.
An app whose folder name holds `'`: move nothing for it, and list it as `folder name has a quote`.
No page moves: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
Show the pages that move, per app, and the pages and apps left out. Then ask once: move them, or no. No: change nothing.
A no writes nothing, so the next st-update run asks again.
Yes, per app: run the link check of the Saved design line, then `mkdir -p '<c>/apps/<app>/design/.read/migrate'`.
With the Write tool, write `trim.json` there: for each page that does not move, a `page.select` with `{"id": <id>}` and then a `page.delete` with `{}`, where `<id>` is the number on the page's `info` line.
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
DM4|skills/st-update/SKILL.md|^## Design migration||It fails (also when the FigCraft CLI is missing): show `Design migration not checked: <its last line>` and ask nothing.
DM5|skills/st-update/SKILL.md|^## Design migration||The screen of a page: its name after the last ` / `, in kebab case, keeping only `a-z`, `0-9` and `-`.
DM6|skills/st-update/SKILL.md|^## Design migration||found with `find '<c>/apps' -path '*<screen>*' -not -path '*/design/*'`
DM7|skills/st-update/SKILL.md|^## Design migration||No match, or matches in more than one app: the page stays in `design/app.figcraft` and is listed. No question per page.
DM8|skills/st-update/SKILL.md|^## Design migration||An app with a `*.figcraft` file directly in `apps/<app>/design/`: move nothing for it, and list it as `has its own saved design`.
DM9|skills/st-update/SKILL.md|^## Design migration||No page moves: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
DM10|skills/st-update/SKILL.md|^## Design migration||Then ask once: move them, or no. No: change nothing.
DM11|skills/st-update/SKILL.md|^## Design migration||A no writes nothing, so the next st-update run asks again.
DM12|skills/st-update/SKILL.md|^## Design migration||An app whose folder name holds `'`: move nothing for it, and list it as `folder name has a quote`.
DM13|skills/st-update/SKILL.md|^## Design migration||a `page.select` with `{"id": <id>}` and then a `page.delete` with `{}`, where `<id>` is the number on the page's `info` line.
DM14|skills/st-update/SKILL.md|^## Design migration||--in '<c>/design/app.figcraft' --out '<c>/apps/<app>/design/<app>.figcraft'
DM15|skills/st-update/SKILL.md|^## Design migration||and that `sha256sum` of `design/app.figcraft` is the same as before the run.
DM16|skills/st-update/SKILL.md|^## Design migration||git -C '<c>' commit -m 'chore(stratum): move app screens out of design/app.figcraft'
DM17|README.md|||stay there until `/stratum:st-update` moves them into the app's own saved design.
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

Negative controls: compare the versions as text (FV-d goes red: `"0.9.0" > "0.16.0"`); drop the
`c == main` test (DM-a's worktree check goes red); drop the `apps/` folder test (DM-b goes red);
drop the "no saved design" test (DM-d goes red); count `*.figcraft` files in subfolders too
(DM-e goes red); drop the empty-file guard (DM-f goes red).
