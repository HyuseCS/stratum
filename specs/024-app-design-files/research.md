# Research: app design files

## Sources

No `research/` folder and no st-research file for this feature. Sources are the code at
`7429eb8`, `figcraft --help` on this machine, and decisions D59 to D62 in [decisions.md](decisions.md).

## Decisions

### R1. FigCraft takes the write-root flag more than once

- Decision: Start passes one `--automation-write-root <dir>` for each design folder (D59).
- Rationale: `figcraft --help` on this machine prints
  `Usage: figcraft [--control PORT] [--automation-read-root DIR]... [--automation-write-root DIR]... [FILE | figcraft://join?...]...`.
  The `...` marks a flag that repeats. The installed CLI is `figcraft-cli 0.18.1`.
- Limit: this proves 0.18.1 only. The floor the plugin checks stays 0.16.0
  (`scripts/st-figcraft.sh:51`). The spec Assumption now says so (Inspect F4, user decision), and
  US7 keeps users on the supported version to lower the risk.
- Alternatives considered: the whole project as the write root (O16, rejected in D59).

### R2. The lane picks the saved design before Start, in the skill

- Decision: the main session (the `st-design` skill, section 6) picks the screen's saved design
  before it runs Start, and passes it in every agent brief. The rule lives on a new
  **Saved design** line of `skills/st-design/design-tool.md`, which the skill already reads.
  The built text says "saved design", not "design file": the lane already uses "design file"
  for `DESIGN.md` with `.impeccable/design.json` (`skills/st-design/SKILL.md:23`), and "saved
  design" for the `.figcraft` file (`skills/st-design/SKILL.md:102`).
- Rationale: FR-005 and FR-006 ask the user. The agent cannot ask
  (`agents/st-design.md`, Never: "Ask the user a question."). Start must also see an app's
  design folder to give it a write root (FR-001), and Draw ends with Save
  (`skills/st-design/design-tool.md:51`), so the folder and the root must exist before the first
  draw. So the skill makes the app's design folder with `mkdir -p` before Start (D1 = A,
  plan.md).
- Alternatives considered: the agent picks the file at Draw (cannot ask the user, and its Save
  fails with no write root); `st-figcraft.sh start` takes an app argument (more script for the
  same result).

### R3. No `figcraft` word in the skill or the agent body

- Decision: every new line that names a `.figcraft` path goes into `design-tool.md`. The new
  lines in `skills/st-design/SKILL.md` and `agents/st-design.md` say "saved design".
- Rationale: the check `C-FR-014 one place` (`tests/test_design_lane.sh:76`) allows the word
  `figcraft` only in `design-tool.md` and on the agent's `tools:` line.

### R4. The running-instance record

- Decision: line 1 of `<run>/st-figcraft-<port>` stays `<pid> <project>`. Each app write root
  follows on its own line, as an absolute path. `<project>/design` is not written to the record.
  Start with FigCraft running compares each app design folder that exists now with lines 2 and
  later. The first one that is missing gives the restart line (FR-002).
- Rationale: with no app design folder the record is the same bytes as today (FR-003, SC-002).
  A record that the old script wrote (one line) still reads, and it correctly gives the restart
  line when an app design folder exists. One path per line keeps app names with spaces whole.
  `<project>/design` is in every launch, so it can never be missing.
- Alternatives considered: all roots on line 1 (breaks `read -r pid rp` for a project path
  with spaces); also writing `<project>/design` (an old record would then give the restart line
  in a project with no apps, which breaks SC-002 for a FigCraft started before the update).

### R5. Finding the app design folders with builtins only

- Decision: a glob `"$proj"/apps/*/design`, each match kept when `[ -d ]` holds, in glob order.
  The record check reads the record with `$(<file)` and matches each root as a whole line.
- Rationale: the tests run the script with a stub PATH that holds only `python3`, `mkdir`,
  `nohup`, `tail`, `sleep` and `rm` (`tests/test_figcraft.sh:23`). No `ls`, `find`, `sort`,
  `cat` or `grep`. An unmatched glob stays as literal text, and `-d` drops it. An `apps/` folder
  with no folders in it gives no match, so the project acts as one with no `apps/`.

### R6. The restart line

- Decision: `FigCraft on port <port> has no write root for <dir>. Close it, then say go.`, exit 1.
  `<dir>` is the folder from the project root, for example `apps/admin/design`.
- Rationale: the same ending as the line for another project
  (`scripts/st-figcraft.sh:70`). Section 6 step 2 of the skill prints a Start line on exit 1 and
  stops, and on go it runs Start again, which then finds the port free and launches with every
  root.

### R7. The 011 contract changes in place

- Decision: the lines of `specs/011-custom-design-mode/contracts/custom-mode.md` that quote a text
  this feature changes get the new text. Sections 1, 2, 3, 4, 8, 9 and 10. It is its own
  `docs(011)` commit, after the `feat` commits that change the built text (T010, Inspect F7).
- Rationale: #89 changed the same contract in place when it moved to one file per project
  (commit `2a725fd`). A separate `docs(011)` commit keeps the old feature's docs apart from this
  feature's code, and T010 runs after every build task, so the contract never quotes text that
  is not built yet.

### R8. Phrase rows that break

- Decision: rows `tests/test_design_lane.sh:159, 161, 163, 167, 168, 170, 186, 194` quote text
  that changes. The test tasks replace them before the text changes, under the same names.
  New rows get the name prefix `AD-` (app design), so a `FAIL` line never shares a name with
  009's `FR-` rows or 011's `C-` rows.
- Rationale: `phrases` greps one line at a time (`tests/test_design_lane.sh:7-16`), so each row
  must sit on one line of the built file.

### R9. Linked design folders get no write root (FR-012)

- Decision: an app design folder whose real path (`cd <folder> && pwd -P`) is not its path gets
  no write root and is left out of the restart compare. A root `design/` that is linked stops
  Start: `design is a link. Make it a folder, then say go.`, exit 1, no launch.
- Rationale: FR-012 says FigCraft never gets a write root outside the project through a link.
  A bare `[ -L ]` misses `apps/z` linked outside with a real `design/` in it; the real-path
  compare catches both forms and is the same size. `<proj>` is already a real path
  (`pwd -P`), so a plain folder always matches. Skipping the root `design/` is not safe: the
  launch would have no write root at all, and FigCraft's behavior with none is not known.
- Alternatives considered: `[ -L ]` only (misses a linked app folder); an inside-the-project
  test for link targets (more code, and the spec does not ask to keep inside links); skipping
  a linked root `design/` (launch with no write root).
- The Saved design line runs the same check on `apps/<app>` and an existing `<dir>` before its
  `mkdir -p` (Inspect F2), against `$(cd <project> && pwd -P)/<folder>`, the real project path,
  as Start does (Inspect F19). So a linked app folder stops the lane before the draw, with
  `<dir> is a link. Make it a folder, then say go.`, not at Save after a full draw.

### R10. Copying pages from one `.figcraft` file into another (US6)

Probe on this machine, `figcraft-cli 0.18.1`, in the scratchpad (commands from
`figcraft-cli commands`):

1. Root file with pages `Admin / settings`, `Rider / booking`, `reports` and one variable
   `tokens/brand`. App file `admin.figcraft` with one page `reports`.
2. `figcraft-cli run trim.json --in design/app.figcraft --out apps/admin/design/.read/migrate/part.figcraft`
   with `page.select {index: 2}`, `page.delete {}`, `page.select {index: 1}`, `page.delete {}`:
   the copy holds only `Admin / settings`, and the variable. `sha256sum` of the root file did not
   change. This file was new, so its page ids equalled their places. Inspect F15 then showed
   that `info` prints the page id (`page <id> "<name>"`), not the place: in a file whose page 1
   was deleted, `info` lists pages 2 and 3, `{"index": <n - 1>}` picks the wrong page or fails
   with `no such page`, and `page.select {"id": 3}` picks the right one. So `trim.json` uses
   `{"id": <id>}`; ids do not change after a delete, so the order of the pairs does not matter.
3. `file.import {path: part.figcraft}` run `--in` and `--out` the app file: the app file holds
   `reports` and `Admin / settings`, and `tokens/brand`.
4. `--automation-read-root <proj> --automation-write-root <proj>/apps/admin/design` works for
   both runs. The script file itself must be inside a read root
   (`error: automation path rejected: trim.json is outside the folders that may be read`), so it
   goes in `apps/<app>/design/.read/migrate/`.
5. Import into a file that has its own `tokens` collection with a `brand` variable of another
   value: the file then has two collections named `tokens`. The design tool's Draw rule says the
   variables are one shared collection per file, so an import into an app file that already
   has variables breaks that rule. Decision D2 = A: such an app gets nothing.

- Decision: the migration trims a copy of `design/app.figcraft` to one app's pages and writes it
  as that app's new saved design (`--out`), with no import. The root file is only read.
- Rationale: one `run` per app, no variable clash, nothing to overwrite. The copy keeps every
  variable of the root file, which holds the variables the moved pages use (FR-014).
- Alternatives considered: import into an existing app file (D2 = B, two collections).
- Limit: proven on 0.18.1 only, like R1.

### R11. Where the supported FigCraft version lives (US7)

- Decision: the `v<N.N.N>` in `releases/download/` on the Install line of
  `skills/st-design/design-tool.md`. `scripts/st-update.sh audit` reads it, and st-sync moves it.
- Rationale: one place. The Install line must hold the version anyway, for the install command
  that st-init and st-update give. A `vendor.lock` entry would be a second place: `vendor.lock`
  pins upstream code that Stratum forks, by commit, and st-sync step 1 lists its commits, which
  does not fit an app release.
- The floor in `scripts/st-figcraft.sh` `check` (0.16.0) is a separate number: the lowest version
  the lane runs on. It does not move with the supported version (spec Assumptions).
- Today the Install line says v0.16.0, and the newest release is v0.19.0
  (`gh release list -R storytold/figcraft`, 2026-11-30). This feature leaves it (D3 = A).

### R12. How st-update finds the migration (US6)

- Decision: the audit gives a `design-move` candidate row when the main checkout has a
  `design/app.figcraft` that is not empty and at least one folder in `apps/`, not a dot folder,
  has no `*.figcraft` file directly in its `design/`. Only then does the skill run
  `st-update.sh moves`, which runs `cli info` (Inspect F21). The skill asks nothing when no page
  moves. No marker file.
- Page to app (Inspect F20), computed once by `moves` (Codex plan review): the screen is the
  page name after the last ` / `, in lower case with only `a-z` and `0-9` kept. Its app is the
  one app with a file or folder name that, normalized the same way, starts with the screen; each
  app's names are read once with `os.walk`, leaving out `design`, `node_modules` and dot folders,
  and dot folders in `apps/` are no app (FR-004). No match or more than one app: the page stays
  and is listed, with no question per page. A linked app folder, `design/` or `design/.read`,
  and a folder name with `'` or a control character also make the page stay. The same output
  feeds the question and each `trim.json`, so they cannot disagree, and fixture cases MV-a to
  MV-o test the grouping with a fake `info` output (built in `f9cf948`, review fixes after it).
- Alternatives considered for the grouping: the skill maps pages itself with one `find` per page
  (no test can check it, and the question and the trim could disagree).
- A failed `cli info`, also with no FigCraft CLI: one line, `Design migration not checked: ...`,
  and no question (Inspect F21).
- One-time: the root file never changes, so "done" is read from the app files. After a yes,
  each app that got pages has its own saved design, and D2 = A moves nothing into such an app.
  So the next run has no page to move: no question, and once every app has a saved design, no
  row at all (contracts/update-text.md DM-d, MV-f, DM6).
- Rationale: the page-to-app rule needs the screen's files (FR-004), which is a judgment the
  skill makes, not the script. Without a marker, a project whose root file holds only root
  screens shows no row (acceptance 4). A no writes nothing (acceptance 3), so the next run asks
  again (DM8); the PR text says so. The audit stays free of FigCraft calls; only `moves` makes
  one.
- Alternatives considered: a committed marker after the answer (shows the row once in a project
  with only root screens, which acceptance 4 forbids).

### R14. The two st-update rows have their own question (Inspect F16)

- Decision: step 1 asks one question for each of the `figcraft-app` and `design-move` rows, once
  per run, before the step 3 gate and before step 1's stop rules, then leaves both rows out of
  every later step. The FigCraft question shows the install command on yes. The migration asks
  its one yes or no, and on yes moves and commits its own files.
- Rationale: through the gate, a no at "OK to update all" would hide the install command
  (FR-015), a run with only these rows would ask "update all" for rows with no fix, and the
  migration would get two questions where FR-013 says once. Its own commit removes the need for
  step 7, which a gate no would skip.
- An app folder name with `'` is skipped and listed (Inspect F18): every path the migration
  passes is in single quotes, and a `'` in the name would end the quote.
- Alternatives considered: through the gate (the three problems above); escaping `'` as `'\''`
  (more text for a rare name).

### R13. st-update's "never change a user data file" rule

- Decision: one sentence makes the migration the only exception: it makes new saved designs,
  after its own yes, and never changes `design/app.figcraft`.
- Rationale: the existing Never line (`skills/st-update/SKILL.md`, last line, row R12 of
  `tests/test_update_rules.sh`) would forbid US6. The row stays as it is.
