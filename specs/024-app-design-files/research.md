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
- Limit: this proves 0.18.1 only. The spec says 0.16.0 accepts it too (spec Assumptions). The
  floor the plugin checks is 0.16.0 (`scripts/st-figcraft.sh:51`). Not proven on 0.16.0.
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
  this feature changes get the new text, in the same commit as the text (lessons L14). Sections
  1, 2, 3, 4, 8, 9 and 10.
- Rationale: #89 changed the same contract in place when it moved to one file per project
  (commit `2a725fd`). Its header says a change to any text in it changes the contract and the
  phrase table in the same commit.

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
