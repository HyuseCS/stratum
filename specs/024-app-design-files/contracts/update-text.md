# Contract: st-update migration and FigCraft version, st-sync FigCraft step

US6 (FR-013, FR-014) and US7 (FR-015, FR-016). Text and rows for `scripts/st-update.sh`,
`skills/st-update/SKILL.md`, `skills/st-sync/SKILL.md`, `tests/test_st_update.sh` and
`tests/test_update_rules.sh`. Each phrase row sits on one line of the built file. The app rule
follows decision D2 = A (plan.md).

One-time: the root file never changes, so "done" is read from the app files. Every app that got
pages has its own saved design after a yes, and D2 = A moves nothing into an app that has one. So
the script gives no row once every app has a saved design (DM-d), and the skill drops the row,
with no question, when no page moves (DM1, DM13). A "no" writes nothing, so the next run asks
again (DM14).

## 1. `scripts/st-update.sh audit`: two new rows

Both are added in the audit loop. `items`, `plugin` and `fix` do not change. `mark()` leaves them
as they are (no `FN` entry).

- `design-move` (US6). In the main checkout only (`c == main`): when `<c>/design/app.figcraft` is
  a file and at least one folder of `<c>/apps/` has no `*.figcraft` file directly in its
  `design/`, add `row(c, "design-move", "design/app.figcraft", "new", "apps without a saved design: <n>")`,
  `<n>` the count of those folders. Else no row. The script reads no design file: the skill
  finds the pages (step 1).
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

Step 1, a new line right after `Exit 1: show the line and stop.`:

```text
   A `design-move` row: list its moves now, as the Design migration paragraph of step 6 says, and change nothing. No move: leave the row out of every step.
```

Step 6, a new line right after `Never run \`fix\` on a \`skip\` row. Report each \`skip\` row with its detail.`:

```text
   `design-move` and `figcraft-app` rows have no fix.
```

Step 6, a new paragraph after the `<!-- ponytail: ... -->` line of the git instructions paragraph:

```text
   Design migration, for a `design-move` row. `<fc>` is `bash <plugin root>/scripts/st-figcraft.sh`.
   List the pages with `<fc> cli info '<checkout>/design/app.figcraft'`. The screen of a page is its name after the last ` / `.
   Give each screen to an app by the Saved design line of `<plugin root>/skills/st-design/design-tool.md`. A page with no app, or an unclear one, stays.
   An app with a `*.figcraft` file directly in `apps/<app>/design/`: move nothing for it, and list it as `has its own saved design`.
   No page moves: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
   Show the pages that move, per app, and the pages that stay. Then ask once: move them, or no. No: change nothing.
   A no writes nothing, so the next st-update run asks again.
   Yes, per app: run the link check of the Saved design line, then `mkdir -p '<checkout>/apps/<app>/design/.read/migrate'`.
   With the Write tool, write `trim.json` there: for each page that does not move, highest number first, a `page.select` with `{"index": <n - 1>}` and a `page.delete` with `{}`, where `<n>` is the page's number on its `info` line.
   Run `<fc> cli run '<checkout>/apps/<app>/design/.read/migrate/trim.json' --in '<checkout>/design/app.figcraft' --out '<checkout>/apps/<app>/design/<app>.figcraft' --automation-read-root '<checkout>' --automation-write-root '<checkout>/apps/<app>/design'`.
   Check that `<fc> cli info` of the new file lists exactly the moved pages, and that `sha256sum` of `design/app.figcraft` is the same as before the run.
   A failed step or check: report it, remove the app file this run wrote, and go on with the next app.
```

Step 7, the `<paths>` sentence gets, after `when step 6 wrote it,`:

```text
   and each saved design the design migration wrote,
```

Step 8, two new lines after `Name each worktree and item skipped at the gate.`:

```text
   An `outdated` `figcraft-app` row: say FigCraft <installed> is older than the supported <supported>, and give the command of the Install line of `<plugin root>/skills/st-design/design-tool.md` for this machine: the first of `pacman`, `apt-get` and `dnf` that `command -v` finds, with `<arch>` from `uname -m`. Never run it.
   The design migration: the pages moved per app, the apps left out and why, and the pages that stay.
```

A new line after the `Never:` line:

```text
The design migration is the one exception to "change a user data file": it only makes new saved designs, after its own yes, and never changes `design/app.figcraft`.
```

## 3. `skills/st-sync/SKILL.md`

A new step 5. Steps 5 to 7 become 6 to 8, text unchanged.

```text
5. FigCraft: run `gh release view -R storytold/figcraft --json tagName -q .tagName`. When its
   version is newer than the `v<N.N.N>` in `releases/download/` on the Install line of
   `skills/st-design/design-tool.md`, report both. On the maintainer's OK, change the old version
   to the new one in both places on that line (`<rel>` and `<pkg>`), run
   `bash tests/test_design_lane.sh` and `bash tests/test_st_update.sh`, and commit
   `sync(figcraft): supported version (v<old>..v<new>)`. The floor in `scripts/st-figcraft.sh`
   `check` does not change.
```

## 3b. `README.md` (Inspect F1)

A new line right after the **Design lane:** paragraph (line 111):

```text
In a monorepo, custom design screens of an app that are still in `design/app.figcraft` stay there until `/stratum:st-update` moves them into the app's own saved design.
```

## 4. Rows in `tests/test_update_rules.sh` (`id|file|phrase`)

```text
DM1|skills/st-update/SKILL.md|A `design-move` row: list its moves now, as the Design migration paragraph of step 6 says, and change nothing. No move: leave the row out of every step.
DM2|skills/st-update/SKILL.md|`design-move` and `figcraft-app` rows have no fix.
DM3|skills/st-update/SKILL.md|Design migration, for a `design-move` row.
DM4|skills/st-update/SKILL.md|Give each screen to an app by the Saved design line of `<plugin root>/skills/st-design/design-tool.md`. A page with no app, or an unclear one, stays.
DM5|skills/st-update/SKILL.md|Then ask once: move them, or no. No: change nothing.
DM6|skills/st-update/SKILL.md|highest number first, a `page.select` with `{"index": <n - 1>}` and a `page.delete` with `{}`
DM7|skills/st-update/SKILL.md|--in '<checkout>/design/app.figcraft' --out '<checkout>/apps/<app>/design/<app>.figcraft'
DM8|skills/st-update/SKILL.md|and that `sha256sum` of `design/app.figcraft` is the same as before the run.
DM9|skills/st-update/SKILL.md|and each saved design the design migration wrote,
DM10|skills/st-update/SKILL.md|The design migration is the one exception to "change a user data file": it only makes new saved designs, after its own yes, and never changes `design/app.figcraft`.
DM11|skills/st-update/SKILL.md|An app with a `*.figcraft` file directly in `apps/<app>/design/`: move nothing for it, and list it as `has its own saved design`.
DM13|skills/st-update/SKILL.md|No page moves: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
DM14|skills/st-update/SKILL.md|A no writes nothing, so the next st-update run asks again.
FV1|skills/st-update/SKILL.md|An `outdated` `figcraft-app` row: say FigCraft <installed> is older than the supported <supported>
FV2|skills/st-update/SKILL.md|the first of `pacman`, `apt-get` and `dnf` that `command -v` finds, with `<arch>` from `uname -m`. Never run it.
DM12|README.md|stay there until `/stratum:st-update` moves them into the app's own saved design.
SY1|skills/st-sync/SKILL.md|5. FigCraft: run `gh release view -R storytold/figcraft --json tagName -q .tagName`. When its
SY2|skills/st-sync/SKILL.md|`sync(figcraft): supported version (v<old>..v<new>)`. The floor in `scripts/st-figcraft.sh`
```

## 5. Cases in `tests/test_st_update.sh`

Added at the end, before `exit "$fail"`. Existing cases do not change: the fixture's fake
`design-tool.md` has no Install line and the fixture has no `design/app.figcraft`, so neither new
row shows in them.

- DM-a: `printf x > "$tmp/proj/design/app.figcraft"` (after `mkdir -p`). `audit "$tmp/proj"`:
  `state "$tmp/proj" design-move design/app.figcraft` is `new`, and the row's detail holds
  `apps without a saved design: 1` (the fixture has `apps/a`). The same two paths made in `$tmp/proj-wt`
  (`design/app.figcraft` and `apps/b/`) give no `design-move` row for `$tmp/proj-wt`.
- DM-b: `mv "$tmp/proj/apps" "$tmp/apps.off"` with `design/app.figcraft` still there: no
  `design-move` row. Move it back.
- DM-d, the second run after a migration (one-time): with `design/app.figcraft` still there,
  `mkdir -p "$tmp/proj/apps/a/design"` and `printf x > "$tmp/proj/apps/a/design/a.figcraft"`
  (what a yes writes). `audit "$tmp/proj"`: no `design-move` row. One check holds both halves:
  DM-a's `new` row before, and no row after. It is red before T008 (no `new` row yet). Then remove
  `apps/a/design/a.figcraft` and `apps/a/design/` again (the `apps/a` install-record row of the
  fixture stays as it was).
- DM-e, a `*.figcraft` file only in a subfolder: `mkdir -p "$tmp/proj/apps/a/design/.read"` and
  `printf x > "$tmp/proj/apps/a/design/.read/x.figcraft"`: the `design-move` row is `new` (only
  files directly in `design/` count). Remove them again.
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
(DM-e goes red).
