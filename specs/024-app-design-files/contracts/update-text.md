# Contract: st-update migration and FigCraft version, st-sync FigCraft check

US6 (FR-013, FR-014) and US7 (FR-015, FR-016). Text and rows for `scripts/st-update.sh`,
`skills/st-update/SKILL.md`, `skills/st-sync/SKILL.md`, `README.md`, `tests/test_st_update.sh`
and `tests/test_update_rules.sh`. Each phrase row sits on one line of the built file, inside the
range its row names (lesson L3). The app rule follows decision D2 = A (plan.md). Synced with the
built files after commits `f9cf948` and `06a2c69`.

One-time: the root file never changes, so "done" is read from the app files. Every app that got
pages has its own saved design after a yes, and D2 = A moves nothing into an app that has one. So
the script gives no row once every app has a saved design (DM-d), `moves` gives no `move` line
for such an app (MV-f), and the skill asks nothing when no page moves (DM6). A "no" writes
nothing, so the next run asks again (DM8).

Own questions (Inspect F16): the `figcraft-app` and `design-move` rows never go to the
"OK to update all" gate of step 3. Each has one question of its own, asked in step 1, once per
run, also when the rest of the run stops at step 1 or gets a no at the gate. The migration
commits its own files, so it does not need step 7. A run whose only rows are these two asks no
"update all" question.

## 1. `scripts/st-update.sh`: two new audit rows and a `moves` subcommand

The two rows are added in the audit loop. `items`, `plugin` and `fix` do not change. `mark()`
leaves them as they are (no `FN` entry). `saved(<folder>)` is true when the folder holds a
`*.figcraft` file directly in it.

- `design-move` (US6). In the main checkout only (`c == main`): when `<c>/design/app.figcraft` is
  a file that is not empty (the cheap guard, Inspect F21) and `<c>/apps/` is a folder, `<n>` is
  the count of folders in `<c>/apps/` whose name does not start with `.` and whose `design/` is
  not `saved`. `<n>` above 0: add
  `row(c, "design-move", "design/app.figcraft", "new", "apps without a saved design: <n>")`.
  Else no row. The audit reads no design file and calls no FigCraft program.
- `figcraft-app` (US7). One machine row, folder `-`, after the `marketplace` rows, in `audit`
  only. `<supported>` is the first `releases/download/v(\d+\.\d+\.\d+)` match in
  `{loc}/skills/st-design/design-tool.md`. `<installed>` is the first `\d+\.\d+\.\d+` in the
  stdout of `bash {loc}/scripts/st-figcraft.sh cli --version` when it exits 0 (stdin from
  `/dev/null`, 10 s timeout, an `OSError` or `SubprocessError` counts as no output). Both found:
  `row("-", "figcraft-app", "figcraft-cli", state, "<installed>, supported <supported>")`, with
  state `outdated` when `<installed>` is lower (the three numbers compared as integers), else
  `current`. Either missing (no FigCraft CLI, no version, no Install line): no row. The supported
  version lives only on the Install line (research.md R11).

### `moves <checkout>` (US6, read only, Codex plan review)

The migration preview, computed once, so the skill's one question and each app's `trim.json`
come from the same groups. The usage line ends with ` | moves <checkout>`; `moves` takes exactly
one argument, else the usage line and exit 2. The bash part adds the script's own folder
(`${0%/*}`) as a second argument, and the Python part finds `st-figcraft.sh` there. It runs before
the marketplace read and has no `.stratum` check.

`norm(s)` is `s` in lower case with every character other than `a-z` and `0-9` removed.

1. `<c>` is the real path of the argument. Run
   `bash <script folder>/st-figcraft.sh cli info --automation-read-root <c> <c>/design/app.figcraft`
   (stdin from `/dev/null`, stderr into stdout, 30 s timeout). Exit not 0, or a timeout (text
   `cli info timed out after 30 s`): print `Design migration not checked: <its last output line>`
   (or `exit <rc>` when there is no output), through `clean()`, and exit 1.
2. Pages: each output line that matches `page (\d+) "(.*)": ` gives a page id and a page name,
   sorted by id.
3. App names, read once: each folder `<app>` in `<c>/apps/` whose name does not start with `.`
   and whose real path is its path (a linked app folder is never walked, so it is no candidate).
   For each, `os.walk` from `<c>/apps/<app>`, leaving out folders named `design` or
   `node_modules` and folders whose name starts with `.`, and keeping `norm()` of every folder and
   file name it meets.
4. Screen: `norm()` of the page name after the last ` / `. Candidate apps: the apps with a kept
   name that starts with the screen (an empty screen has none).
5. Reason, the first that holds: no candidate: `no app`; more than one: `more than one app: <a>, <b>`
   (sorted); the app's folder name holds `'`: `folder name has a quote`; it holds a character that
   `clean()` changes: `folder name has a control character`; the real path of `<c>/apps/<app>`,
   `<app>/design`, `<app>/design/.read` or `<app>/design/.read/migrate`, for each that is a folder, differs from its path:
   `folder is a link`; `saved(<c>/apps/<app>/design)`: `has its own saved design` (D2).
6. Print one line per page, in id order, tab-separated, each field through `clean()`:
   `move\t<app>\t<id>\t<page name>` with no reason, else `stay\t<reason>\t<id>\t<page name>`.
   Exit 0. No `move` line means no move.

It writes nothing and changes no file.

## 2. `skills/st-update/SKILL.md`

Step 1, four new lines right after `Exit 1: show the line and stop.`:

```text
   Own questions, once per run, before the rules below, also when those rules stop the run: the `figcraft-app` and `design-move` rows never go to the gate of step 3.
   An `outdated` `figcraft-app` row: ask one question, "Update FigCraft <installed> to the supported <supported>?". Yes: give the command of the Install line of `<plugin root>/skills/st-design/design-tool.md` for this machine: the first of `pacman`, `apt-get` and `dnf` that `command -v` finds, with `<arch>` from `uname -m`. Never run it. None of the three found: give the release page of the Install line.
   A `design-move` row: run the Design migration section at the end. It asks at most one question and commits its own files.
   Then leave both rows out of the rules below and of every later step, the second audit of step 4 included.
```

A new line right after the `Never:` line:

```text
The design migration is the one exception to "change a user data file" and to "write before the gate": it is the one write before the gate of step 3, behind its own yes. It only makes new saved designs and never changes `design/app.figcraft`.
```

A new section at the end of the file, after that line:

```text
## Design migration

For a `design-move` row. `<fc>` is `bash <plugin root>/scripts/st-figcraft.sh`. `<c>` is the row's checkout.
Run `bash <script> moves '<c>'` once. It reads `design/app.figcraft` and changes nothing. Exit 1: show its line and ask nothing.
Its `move` lines give each app's page ids. Its `stay` lines give each page that stays in `design/app.figcraft`, with the reason: no app, more than one app, folder name has a quote, folder name has a control character, folder is a link, has its own saved design. No question per page.
No `move` line: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
Show the `move` lines per app and the `stay` lines. Then ask once: move them, or no. No: change nothing.
A no writes nothing, so the next st-update run asks again.
Yes: first take `sha256sum '<c>/design/app.figcraft'` and keep it for the check below.
Then, per app of the `move` lines: `mkdir -p '<c>/apps/<app>/design/.read/migrate'`.
With the Write tool, write `trim.json` there: for each id on a line of the `moves` output that is not a `move` line of this app, a `page.select` with `{"id": <id>}` and then a `page.delete` with `{}`.
When `apps/<app>/design/` now holds a `*.figcraft` file, skip that app and list it as `has its own saved design`.
Run `<fc> cli run '<c>/apps/<app>/design/.read/migrate/trim.json' --in '<c>/design/app.figcraft' --out '<c>/apps/<app>/design/<app>.figcraft' --automation-read-root '<c>' --automation-write-root '<c>/apps/<app>/design'`.
Check that `<fc> cli info` of the new file lists exactly the moved pages, and that `sha256sum` of `design/app.figcraft` is the same as the sum taken before the first `cli run`.
After each app's check, also after a skip or a failed step or check, run `rm -rf '<c>/apps/<app>/design/.read/migrate'`, so no `trim.json` is left behind.
A failed step or check: report it, remove the app file this run wrote, and go on with the next app.
A detached HEAD in `<c>` (`git -C '<c>' symbolic-ref -q HEAD` fails): do not commit, and give the exact commit command.
Else commit the new app files in one Bash call: `git -C '<c>' add -- <files> && git -C '<c>' commit -m 'chore(stratum): move app screens out of design/app.figcraft' -m '<body>' -- <files>`.
`<body>` has one line per app, `<app>: <n> pages`, and never a page name.
A denied commit: quote the deny reason and give the exact command.
Report: the pages moved per app, the apps left out and why, and the pages that stay.
```

`page.select` takes the page id that `info` prints (`page <id> "<name>"`), not the page's place.
Ids stay the same after a delete, so the order of the pairs does not matter (Inspect F15).

## 3. `skills/st-sync/SKILL.md`

Step 4 gets two new lines after its graphify text. No step number moves (Inspect F14), so row S6
of `tests/test_test_scope.sh` and "`skills/st-sync/SKILL.md` step 5" in
`skills/st-design/engine.md:5` stay true. The Install bullet holds the version on two lines
(`<rel>` and `<pkg>`).

```text
   FigCraft: run `gh release view -R storytold/figcraft --json tagName -q .tagName`. When its version is newer than the `v<N.N.N>` in `releases/download/` on the Install line of `skills/st-design/design-tool.md`, report both.
   On the maintainer's OK, change the old version to the new one in both places on the Install bullet (`<rel>` and `<pkg>`, on two lines), run `bash tests/test_design_lane.sh` and `bash tests/test_st_update.sh`, and commit `sync(figcraft): supported version (v<old>..v<new>)`. The floor in `scripts/st-figcraft.sh` `check` does not change.
```

## 3b. `README.md` (Inspect F1, F23)

A new line of its own right after line 112 (`In the Full lane, a task that makes a new screen goes
to the Design lane ...`), the end of the Design lane paragraph:

```text
In a monorepo, custom design screens of an app that are still in `design/app.figcraft` stay there until `/stratum:st-update` moves them into the app's own saved design.
```

## 4. Rows in `tests/test_update_rules.sh`

A block with the form `id|file|start|end|phrase` (the `SCOPED` heredoc), and a helper that greps
only the lines from the first line that matches the `start` regex up to, not including, the next
line that matches the `end` regex (`end` empty: to the end of the file):
`scoped() { awk -v s="$3" -v e="$4" 'on && e != "" && $0 ~ e { exit } $0 ~ s { on = 1 } on' "$root/$2" | grep -qF -- "$5"; }`.
The regexes use `[.]` and `[*]`, not backslashes, because `awk -v` turns `\.` into `.` with a
warning. A row with an empty `start` greps the whole file. The rows, in the built order:

```text
OQ1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|Own questions, once per run, before the rules below, also when those rules stop the run: the `figcraft-app` and `design-move` rows never go to the gate of step 3.
FV1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|An `outdated` `figcraft-app` row: ask one question, "Update FigCraft <installed> to the supported <supported>?".
FV2|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|the first of `pacman`, `apt-get` and `dnf` that `command -v` finds, with `<arch>` from `uname -m`. Never run it.
DM1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|A `design-move` row: run the Design migration section at the end. It asks at most one question and commits its own files.
DM2|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|Then leave both rows out of the rules below and of every later step, the second audit of step 4 included.
FV3|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|None of the three found: give the release page of the Install line.
DM3|skills/st-update/SKILL.md|^Never:|^## Design migration|The design migration is the one exception to "change a user data file" and to "write before the gate": it is the one write before the gate of step 3, behind its own yes. It only makes new saved designs and never changes `design/app.figcraft`.
DM4|skills/st-update/SKILL.md|^## Design migration||Run `bash <script> moves '<c>'` once. It reads `design/app.figcraft` and changes nothing. Exit 1: show its line and ask nothing.
DM5|skills/st-update/SKILL.md|^## Design migration||with the reason: no app, more than one app, folder name has a quote, folder name has a control character, folder is a link, has its own saved design. No question per page.
DM6|skills/st-update/SKILL.md|^## Design migration||No `move` line: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
DM7|skills/st-update/SKILL.md|^## Design migration||Then ask once: move them, or no. No: change nothing.
DM8|skills/st-update/SKILL.md|^## Design migration||A no writes nothing, so the next st-update run asks again.
DM9|skills/st-update/SKILL.md|^## Design migration||for each id on a line of the `moves` output that is not a `move` line of this app, a `page.select` with `{"id": <id>}` and then a `page.delete` with `{}`.
DM10|skills/st-update/SKILL.md|^## Design migration||--in '<c>/design/app.figcraft' --out '<c>/apps/<app>/design/<app>.figcraft'
DM11|skills/st-update/SKILL.md|^## Design migration||and that `sha256sum` of `design/app.figcraft` is the same as the sum taken before the first `cli run`.
DM12|skills/st-update/SKILL.md|^## Design migration||git -C '<c>' commit -m 'chore(stratum): move app screens out of design/app.figcraft'
DM14|skills/st-update/SKILL.md|^## Design migration||`<body>` has one line per app, `<app>: <n> pages`, and never a page name.
DM15|skills/st-update/SKILL.md|^## Design migration||Yes: first take `sha256sum '<c>/design/app.figcraft'` and keep it for the check below.
DM16|skills/st-update/SKILL.md|^## Design migration||A detached HEAD in `<c>` (`git -C '<c>' symbolic-ref -q HEAD` fails): do not commit, and give the exact commit command.
DM17|skills/st-update/SKILL.md|^## Design migration|^Run `<fc> cli run|When `apps/<app>/design/` now holds a `*.figcraft` file, skip that app and list it as `has its own saved design`.
DM18|skills/st-update/SKILL.md|^## Design migration||After each app's check, also after a skip or a failed step or check, run `rm -rf '<c>/apps/<app>/design/.read/migrate'`, so no `trim.json` is left behind.
DM13|README.md|||stay there until `/stratum:st-update` moves them into the app's own saved design.
SY1|skills/st-sync/SKILL.md|^4[.] |^5[.] |FigCraft: run `gh release view -R storytold/figcraft --json tagName -q .tagName`.
SY2|skills/st-sync/SKILL.md|^4[.] |^5[.] |commit `sync(figcraft): supported version (v<old>..v<new>)`. The floor in `scripts/st-figcraft.sh` `check` does not change.
SY3|skills/st-sync/SKILL.md|^4[.] |^5[.] |change the old version to the new one in both places on the Install bullet (`<rel>` and `<pkg>`, on two lines)
```

Negative control: move the `FV1` sentence into step 8, and `FV1` goes red while a whole-file grep
stays green.

## 5. Cases in `tests/test_st_update.sh`

Added at the end, before `exit "$fail"`, in this order. Existing cases do not change: the
fixture's fake `design-tool.md` has no Install line and the fixture has no `design/app.figcraft`,
so neither new row shows in them. The read-only check is `snap` (for the audit cases) and
`mvsum`, both of the form `find <folder> ... -type f -exec sha256sum {} + | sort`, taken before
and after the run.

- DM-a: `design/app.figcraft` (one byte) in `$tmp/proj` and in `$tmp/proj-wt`, with `apps/b/` in
  `$tmp/proj-wt`. `audit "$tmp/proj"`: the `design-move` row of `$tmp/proj` is `new`, its detail
  is `apps without a saved design: 1` (the fixture has `apps/a`), the audit lists `$tmp/proj-wt`,
  and `$tmp/proj-wt` has no `design-move` row.
- DM-b: `mv "$tmp/proj/apps" "$tmp/apps.off"`: no `design-move` row. Move it back.
- DM-d, the run after a migration (one-time): the `new` row before, then
  `apps/a/design/a.figcraft` made (what a yes writes): no `design-move` row. One check holds both
  halves. Then `apps/a/design/` is removed again.
- DM-e: a `*.figcraft` file only in `apps/a/design/.read/`: the row is `new`. Removed again.
- DM-f: an empty root file: no `design-move` row.
- DM-c: no root file: no `design-move` row.
- FV-a to FV-e: `scripts/st-figcraft.sh` copied to `$tmp/mkt/scripts/`, the Install line
  `` `<rel>` is `https://github.com/storytold/figcraft/releases/download/v0.16.0`. `` added to the
  fake `design-tool.md`, and one fake `$tmp/bin/figcraft-cli`: `--version` prints
  `$tmp/fc-version`; `info` checks that its last argument is `$tmp/mv/design/app.figcraft`
  (else `error: no design file`, exit 1), then prints `error: bad file` on stderr and exits 1
  when `$tmp/fc-fail` exists, else prints `$tmp/fc-info`; anything else exits 1. Cases, each with
  `snap` the same before and after:
  - FV-a `figcraft-cli 0.15.9`: `outdated`, `0.15.9, supported 0.16.0`.
  - FV-b `0.16.0` and `0.18.1`: `current`.
  - FV-c no version output: no `figcraft-app` row.
  - FV-d `0.9.0`: `outdated` (9 is lower than 16).
  - FV-e the Install line removed: no `figcraft-app` row.
- MV-a to MV-h, project `$tmp/mv`: `design/app.figcraft`, `apps/admin/src/settings.ts`,
  `apps/admin/src/billing.ts`, `apps/admin/src/reports.ts`, `apps/web/src/booking.ts`,
  `apps/web/src/reports.ts`, `apps/o'q/src/profile.ts` and `apps/web/node_modules/landing.js`.
  `$tmp/fc-info`: `Design file: 6 pages`, then `page 2 "Admin / settings": 0 nodes`,
  `page 3 "Rider / booking": …`, `page 4 "landing": …`, `page 5 "Shared / reports": …`,
  `page 6 "Admin / billing": …`, `page 7 "Q / profile": …`. Each run with `mvsum` the same before
  and after:
  - MV-a, one app, two pages: `move	admin	2	Admin / settings`, `move	admin	6	Admin / billing`.
  - MV-b, two apps: `move	web	3	Rider / booking`.
  - MV-c, unclear page: `stay	no app	4	landing` (the `node_modules` file does not count).
  - MV-d, a page in two apps: `stay	more than one app: admin, web	5	Shared / reports`.
  - MV-e, quoted name: `stay	folder name has a quote	7	Q / profile`.
  - MV-a to MV-e: exactly these 6 lines in id order, exit 0.
  - MV-f, `apps/web/design/web.figcraft` made: the `web` line becomes
    `stay	has its own saved design	3	Rider / booking`, the other 5 lines hold.
  - MV-g, `$tmp/fc-fail` made: exit 1 and the one line
    `Design migration not checked: error: bad file`.
  - MV-h, `moves` with no path: exit 2, and the output holds `[--force] | moves <checkout>`.
- MV-i and MV-j: `apps/web/design/` removed, `apps/web/src/AdminSettingsPage.tsx` added, and
  `apps/lnk` a link to `$tmp/lnk-target` (which holds `src/linked.ts`). `$tmp/fc-info`:
  `page 8 "Admin / admin-settings"`, `page 9 "Linked / linked"`. Exactly two lines:
  - MV-i, case, `-` and `_` do not count: `move	web	8	Admin / admin-settings`.
  - MV-j, an app folder that is a link is not walked: `stay	no app	9	Linked / linked`.
- MV-k to MV-o: added `apps/admin/src/platform.ts`, `apps/admin/src/user profile.tsx`,
  `apps/.turbo/src/turbo.ts`, `apps/rd/src/readlink.ts` with `apps/rd/design/.read` a link to
  `$tmp/rd-read`, and `apps/c<tab>l/src/ctlpage.ts`. `$tmp/fc-info` holds pages 8 to 14:
  `Admin / admin-settings`, `Linked / linked`, `Admin / form`, `Admin / user profile`,
  `Turbo / turbo`, `Rd / readlink`, `Ctl / ctlpage`. Exactly seven lines, in id order:
  - MV-i and MV-j: as above.
  - MV-k, a name only holds the screen when it starts with it: `stay	no app	10	Admin / form`
    (`platform.ts` does not count).
  - MV-l, spaces do not count: `move	admin	11	Admin / user profile`.
  - MV-m, a dot folder in `apps/` is no app: `stay	no app	12	Turbo / turbo`.
  - MV-n, `design/.read` that is a link: `stay	folder is a link	13	Rd / readlink`.
  - MV-o, a control character in the folder name:
    `stay	folder name has a control character	14	Ctl / ctlpage`.
- DM-g: `design/app.figcraft` again and `apps/.turbo/` in `$tmp/proj`: the `design-move` detail is
  `apps without a saved design: 1` (the dot folder does not count). Both removed again.
- MV-p: a page name with no a-z or 0-9 (`设置`): `stay	no app	15	设置`.
- MV-q and MV-r: `$tmp/lnk-target/src/onlylink.ts` (only in the target of the `apps/lnk` link),
  and `apps/mg/src/migpage.ts` with `apps/mg/design/.read/migrate` a link out of the fixture:
  - MV-q, a file only in a linked app's target is not seen: `stay	no app	16	Lnk / onlylink`.
  - MV-r, `design/.read/migrate` that is a link: `stay	folder is a link	17	Mg / migpage`.

Negative controls: compare the versions as text (FV-d goes red: `"0.9.0" > "0.16.0"`); drop the
`c == main` test (DM-a's worktree check goes red); drop the `apps/` folder test (DM-b goes red);
drop the "no saved design" test (DM-d goes red); count `*.figcraft` files in subfolders too
(DM-e goes red); drop the empty-file guard (DM-f goes red); in `moves`, take the first candidate
app (MV-d goes red); skip the D2 test (MV-f goes red); skip the quote test (MV-e goes red); read
the page place, not the id (MV-a goes red); match the screen anywhere in a name, not at its start
(MV-k goes red); keep dot folders in `apps/` (MV-m and DM-g go red).
