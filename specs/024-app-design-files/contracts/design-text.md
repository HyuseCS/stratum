# Contract: saved design text

The text the build writes into `skills/st-design/design-tool.md`, `skills/st-design/SKILL.md` and
`agents/st-design.md`, and the rows and the check in `tests/test_design_lane.sh` that pin it.
`phrases` greps one line at a time, so keep the line breaks shown here: each row sits on one
line. `<…>` is a placeholder the text keeps as written. A review fix to any text here changes
this file in its own docs commit, apart from the feat and fix commits (lesson L2).

The lane already uses "design file" for `DESIGN.md` with `.impeccable/design.json`
(`skills/st-design/SKILL.md:23`). The new text calls the screen's `.figcraft` file its "saved
design", the term `SKILL.md` already uses for it, so the two never mix.

The text below is the final text. The `mkdir -p` sentence follows decision D1 = A (plan.md).

## 1. `skills/st-design/design-tool.md`

### 1a. New line, after **Install.** and before **Start.** (FR-004 to FR-007)

```text
- **Saved design.** The skill picks it before Start and passes it in each brief. `<file>` is the
  screen's saved design and `<dir>` its folder, both from the project root.
  A screen belongs to the app whose `apps/<app>/` folder holds, or will hold, its files.
  `<app>` is the folder name as it is. A new screen whose task names an app: that app.
  The task names an app when its text holds `apps/<app>/` or the app's folder name as a word.
  A screen whose files are all outside `apps/`, or any screen while `apps/` has no folder:
  `<file>` is `design/app.figcraft`.
  Files under more than one app, or a new screen whose task names no app while `apps/` has a folder:
  ask the user one time which app, or none.
  A task that names more than one app: ask the same question. The answer none gives the same `<file>` as a screen outside `apps/`.
  For an app, count the `*.figcraft` files directly in `apps/<app>/design/`, not in its subfolders.
  One: that file. None: `apps/<app>/design/<app>.figcraft`. More: ask the user one time which file.
  Keep each answer for the rest of the run.
  Link check for an app: when `cd <folder> && pwd -P` does not print `$(cd <project> && pwd -P)/<folder>`
  for `apps/<app>` or for `<dir>` when it exists, say `<dir> is a link. Make it a folder, then say go.` and stop.
  Put each path in single quotes. An app whose folder name holds `'`: say so and stop.
  Make `<dir>` with `mkdir -p` before Start.
```

### 1b. **Start.**, its first three lines become four (FR-001, FR-002)

```text
- **Start.** `<fc> start <project root>`. It makes `design/`. When port 7979 does not answer, it
  starts FigCraft with that control port, the project as its read root, and `design/` and each
  `apps/<app>/design/` that exists as its write roots, so sharing is off. It prints one line.
  When FigCraft runs with no write root for a design folder that now exists, the line says to
  close it. Exit 1: print the line and stop. Never close
```

The rest of the line, from `  FigCraft. Run it before the session's first FigCraft call.`, does
not change.

### 1c. **Draw.** (FR-007, FR-008)

Lines 32 to 34 become:

```text
- **Draw.** Open `<project>/<file>` with `open_file` when it exists, else make a
  new file with `run_command` `file.new` and save it to that path later. One saved design holds
  every screen that uses it, one page per screen. Keep the document's `id` and pass it as `document` on every call.
```

Lines 38 to 40 become (built lines 57 to 61):

```text
  No page yet and an old `<dir>/<screen>.figcraft` exists that is not `<file>`: `run_command` `file.import` with its
  path. It adds that file's page and variables and returns the page id. `page.rename` that page to
  the screen's page name.
  An app screen with no page yet and no old `<dir>/<screen>.figcraft` imports an old `design/<screen>.figcraft` the same way when it exists.
  No page and no old file: `run_command` `page.add` with `{name}`. In a new
```

The other Draw lines do not change.

### 1d. **Save.** first line (FR-007)

```text
- **Save.** `save_file` with `document` and the path `<project>/<file>`.
```

### 1e. **Read.** first seven lines (FR-007, FR-008)

```text
- **Read.** In the project root, write `<dir>/.read/<screen>/export.json` as
  `[{"command": "variable.export", "params": {"format": "css"}}]`. Then run, each with
  `--automation-read-root <project> --automation-write-root <project>/<dir>` after the
  subcommand:
  `<fc> cli convert <file> <dir>/.read/<screen>/design.json`,
  `<fc> cli render <file> --page '<page name>' -o <dir>/.read/<screen>/design.png`,
  `<fc> cli run <dir>/.read/<screen>/export.json --in <file>`.
```

### 1f. **Files.** (FR-008, FR-009, FR-010)

```text
- **Files.** `<file>` is committed with each screen. An old `<dir>/<screen>.figcraft`
  or `design/<screen>.figcraft` that Draw imported is removed (`git rm`) in that screen's commit.
  Two screen tasks that change the same saved design own the same file, so they are never `[P]` together.
  Screens of different saved designs can be `[P]` together only when both design folders exist before Start, in the same checkout.
  `<dir>/.read/` is never committed. `<screen>` is the screen's name in kebab case.
```

After the edit, `design-tool.md` holds `design/app.figcraft` once (the Saved design line) and
`design/.read` nowhere.

## 2. `skills/st-design/SKILL.md` (FR-005 to FR-007)

Section 6, line 108 becomes:

```text
Setup stops (a missing tool, the one-time /mcp reconnect, the app or saved design question) do not count.
```

Section 6, step 2 (line 115) becomes:

```text
2. Pick the screen's saved design as the design tool's Saved design line says.
   Run the design tool's Start from the project root. Exit 1: print its line and stop.
```

Section 4, step 1, lines 72 to 74 become (line 72 keeps its text; lines 73 and 74 change):

```text
   tone, material and theme), every answer you assumed, the dev server URL if any, in the custom
   mode the step (draw, change, save or build), the screen's name and its saved design, and in a
   fix round the findings to fix.
```

## 3. `agents/st-design.md` (FR-007, FR-011)

Inputs, line 20 becomes:

```text
name, its saved design and, for change and save, the document id: read `<plugin root>/skills/st-design/design-tool.md` too.
```

Never, the last line becomes:

```text
- Close the design tool's app, or write through it outside the project's design folders.
```

Neither file may hold the word `figcraft` outside the agent's `tools:` line
(`C-FR-014 one place`, research.md R3).

## 4. Rows in `tests/test_design_lane.sh`

Tab-separated: name, file, phrase. `dt` is `skills/st-design/design-tool.md`.

### 4a. Replaced rows (same names, new phrases)

| Line | Old phrase | New row |
|------|------------|---------|
| 159 | ``the project as its read root and `design/` as its write`` | ``C-FR-007 design-tool.md	dt	the project as its read root, and `design/` and each`` |
| 161 | ``…the path `<project>/design/app.figcraft`.`` | ``C-FR-009 design-tool.md	dt	`save_file` with `document` and the path `<project>/<file>`.`` |
| 163 | ``No page yet and an old `design/<screen>.figcraft` exists (never `app.figcraft`): …`` | ``C-FR-009 design-tool.md	dt	No page yet and an old `<dir>/<screen>.figcraft` exists that is not `<file>`:`` |
| 167 | ``<fc> cli convert design/app.figcraft …`` | ``C-FR-010 design-tool.md	dt	`<fc> cli convert <file> <dir>/.read/<screen>/design.json`,`` |
| 168 | ``<fc> cli render design/app.figcraft …`` | ``C-FR-010 design-tool.md	dt	`<fc> cli render <file> --page '<page name>' -o <dir>/.read/<screen>/design.png`,`` |
| 170 | ``design/.read/` is never`` | ``C-FR-012 design-tool.md	dt	`<dir>/.read/` is never`` |
| 186 | `or write through it outside the project's design folder.` | `C-FR-007 agent	agents/st-design.md	or write through it outside the project's design folders.` |
| 194 | `Setup stops (a missing tool, the one-time /mcp reconnect) do not count.` | `C-FR-011 SKILL.md	skills/st-design/SKILL.md	Setup stops (a missing tool, the one-time /mcp reconnect, the app or saved design question) do not count.` |

Write each row with the full path `skills/st-design/design-tool.md` in place of `dt`.

### 4b. New rows, US1 (one `phrases` block after the 011 rows)

```text
AD-FR-001 design-tool.md	skills/st-design/design-tool.md	`apps/<app>/design/` that exists as its write roots
AD-FR-001 design-tool.md	skills/st-design/design-tool.md	Make `<dir>` with `mkdir -p` before Start.
AD-FR-002 design-tool.md	skills/st-design/design-tool.md	When FigCraft runs with no write root for a design folder that now exists
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	A screen belongs to the app whose `apps/<app>/` folder holds, or will hold, its files.
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	A new screen whose task names an app: that app.
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	The task names an app when its text holds `apps/<app>/` or the app's folder name as a word.
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	A screen whose files are all outside `apps/`, or any screen while `apps/` has no folder:
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	`<file>` is `design/app.figcraft`.
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	count the `*.figcraft` files directly in `apps/<app>/design/`, not in its subfolders.
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	One: that file. None: `apps/<app>/design/<app>.figcraft`. More: ask the user one time which file.
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	Keep each answer for the rest of the run.
AD-FR-006 SKILL.md	skills/st-design/SKILL.md	2. Pick the screen's saved design as the design tool's Saved design line says.
AD-FR-007 design-tool.md	skills/st-design/design-tool.md	The skill picks it before Start and passes it in each brief.
AD-FR-007 design-tool.md	skills/st-design/design-tool.md	Open `<project>/<file>` with `open_file`
AD-FR-007 SKILL.md	skills/st-design/SKILL.md	the screen's name and its saved design
AD-FR-007 agent	agents/st-design.md	name, its saved design and, for change and save, the document id
AD-FR-008 design-tool.md	skills/st-design/design-tool.md	--automation-write-root <project>/<dir>
AD-FR-008 design-tool.md	skills/st-design/design-tool.md	`<fc> cli run <dir>/.read/<screen>/export.json --in <file>`.
AD-FR-009 design-tool.md	skills/st-design/design-tool.md	`<file>` is committed with each screen. An old `<dir>/<screen>.figcraft`
AD-FR-012 design-tool.md	skills/st-design/design-tool.md	Link check for an app: when `cd <folder> && pwd -P` does not print `$(cd <project> && pwd -P)/<folder>`
AD-FR-012 design-tool.md	skills/st-design/design-tool.md	say `<dir> is a link. Make it a folder, then say go.` and stop.
AD-FR-012 quotes	skills/st-design/design-tool.md	Put each path in single quotes. An app whose folder name holds `'`: say so and stop.
AD-FR-009 root import	skills/st-design/design-tool.md	An app screen with no page yet and no old `<dir>/<screen>.figcraft` imports an old `design/<screen>.figcraft` the same way when it exists.
AD-FR-009 root import	skills/st-design/design-tool.md	or `design/<screen>.figcraft` that Draw imported is removed (`git rm`) in that screen's commit.
```

### 4c. New check, US1

```text
check "AD-FR-007 one fixed path" '[ "$(grep -o "design/app\.figcraft" "$root/skills/st-design/design-tool.md" | wc -l)" = 1 ] && ! grep -q "design/\.read" "$root/skills/st-design/design-tool.md"'
```

It goes red on any `design/app.figcraft` left in Draw, Save, Read or Files, and on any
`design/.read`.

### 4d. New rows, US4

```text
AD-FR-005 design-tool.md	skills/st-design/design-tool.md	Files under more than one app, or a new screen whose task names no app while `apps/` has a folder:
AD-FR-005 design-tool.md	skills/st-design/design-tool.md	ask the user one time which app, or none.
AD-FR-005 more apps	skills/st-design/design-tool.md	A task that names more than one app: ask the same question. The answer none gives the same `<file>` as a screen outside `apps/`.
```

### 4e. New rows, US5

```text
AD-FR-010 design-tool.md	skills/st-design/design-tool.md	Two screen tasks that change the same saved design own the same file, so they are never `[P]` together.
AD-FR-010 same checkout	skills/st-design/design-tool.md	Screens of different saved designs can be `[P]` together only when both design folders exist before Start, in the same checkout.
```
