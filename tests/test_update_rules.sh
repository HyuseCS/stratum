#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
scoped() { awk -v s="$3" -v e="$4" 'on && e != "" && $0 ~ e { exit } $0 ~ s { on = 1 } on' "$root/$2" | grep -qF -- "$5"; }

while IFS='|' read -r id file phrase; do
  check "$id $file" 'grep -qF -- "$phrase" "$root/$file"'
done <<'ROWS'
R1|skills/st-update/SKILL.md|bash <script> audit <folder>
R1b|skills/st-update/SKILL.md|show the line and stop.
R2|skills/st-update/SKILL.md|only the rows that are not `current`
R2b|skills/st-update/SKILL.md|one line per folder with the count
R3|skills/st-update/SKILL.md|OK to update all, or `skip <worktree>`
R3b|skills/st-update/SKILL.md|No: stop, nothing
R3c|skills/st-update/SKILL.md|or `skip <folder> <kind> <name>`
R3d|skills/st-update/SKILL.md|An item is named by its folder, kind and name, as the table shows them.
R3e|skills/st-update/SKILL.md|A skipped worktree or item is left out of every step after the gate
R3f|skills/st-update/SKILL.md|`skip <folder> allow <settings file>:<entry>`
R3g|skills/st-update/SKILL.md|A skip that names no row: say so and ask again.
R4|skills/st-update/SKILL.md|is on branch <branch>, not main. The update installs that branch.
R5|skills/st-update/SKILL.md|bash <script> plugin <folder>
R5b|skills/st-update/SKILL.md|go on with the next folder.
R5c|skills/st-update/SKILL.md|Steps 5 to 7 take their rows from this second audit.
R5d|skills/st-update/SKILL.md|Leave the skipped worktrees and items out of these rows.
R6|skills/st-update/SKILL.md|For each `ask` row: show the old and the new `statusLine` command and ask. Yes: `fix ... --force`. No: leave it.
R7|skills/st-update/SKILL.md|ask the question of st-init step 3, 4, 7 or 11, one at a time
R7b|skills/st-update/SKILL.md|Skip: leave the file missing.
R7c|skills/st-update/SKILL.md|tell the user to run `/stratum:st-constitution`
R8|skills/st-update/SKILL.md|git -C <checkout> add -- <paths> && git -C <checkout> commit -m 'chore(stratum): update harness files to <version>' -m '<one line per item>' -- <paths>
R8b|skills/st-update/SKILL.md|The commit ends with `-- <paths>`, so files the user staged before stay out of it.
R8c|skills/st-update/SKILL.md|No `-A`, no
R8d|skills/st-update/SKILL.md|`--amend`, no `--no-verify`, no push
R8e|skills/st-update/SKILL.md|`<paths>` are the files that `fix` printed in its `changed <file>` lines for this checkout
R9|skills/st-update/SKILL.md|A denied commit: quote the deny reason and
R9b|skills/st-update/SKILL.md|give the exact command (D11)
R9c|skills/st-update/SKILL.md|Name no personal script.
R10|skills/st-update/SKILL.md|A Bash call a hook or the classifier blocks: keep the exact command for the user
R11|skills/st-update/SKILL.md|Per folder: what changed, what was skipped and why, the commands the user must run.
R11b|skills/st-update/SKILL.md|Restart running Claude Code sessions in these folders to load Stratum <version>.
R11c|skills/st-update/SKILL.md|Name each worktree and item skipped at the gate.
R12|skills/st-update/SKILL.md|Never: change a user data file (FR-013), write before the gate, stage a path it did not change, run `claude plugin update` in a folder without its own record, edit `installed_plugins.json`.
R13|README.md|claude plugin update stratum@stratum -s local
R13b|README.md|claude plugin update stratum@stratum -s project
R13c|README.md|bash tests/test_st_update.sh
R13d|README.md|bash tests/test_update_rules.sh
R13e|README.md|bash tests/test_update_items.sh
GI1|skills/st-init/SKILL.md|12. **Git instructions.**
GI2|skills/st-init/SKILL.md|with jq into only that file. Keep every other key.
GI2b|skills/st-init/SKILL.md|A missing file is made as `{"includeGitInstructions": false}`. A file that is not valid JSON: write nothing, and name the file in the report.
GI3|skills/st-init/SKILL.md|`CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS` is set
GI4|skills/st-init/SKILL.md|13. **Report**
GI4b|skills/st-init/SKILL.md|Not at all: write no settings file, and write the empty file `.stratum/git-instructions-kept` so the question is not asked again.
GI4c|skills/st-init/SKILL.md|`.stratum/advisor.json`, `.stratum/git-instructions-kept`,
GI5|skills/st-update/SKILL.md|Built-in git instructions, once per run:
GI5b|skills/st-update/SKILL.md|or for "not at all" the marker in each listed folder
GI6|skills/st-update/SKILL.md|ponytail: one-time step for checkouts set up before 019, remove it when every Stratum checkout on the PC and the laptop has run this update
GI7|skills/st-update/SKILL.md|and `.claude/settings.json` or `.stratum/git-instructions-kept` when the git instructions paragraph wrote it,
GI8|agents/st-git.md|Form: `git commit -m 'subject' -m 'body'`. Single quotes. No heredoc, no `-F`, no backticks, no `$(`, `${`, `<(`, `>(` anywhere in the message.
GI8b|agents/st-git.md|Subject: `type(scope): what changed`, 72 characters or fewer, lower case type, no final period.
GI8c|agents/st-git.md|Types: feat, fix, refactor, docs, style, test, chore, spec, plan, sync.
GI8d|agents/st-git.md|`spec(NNN)` and `plan(NNN)`: spec and plan files of feature NNN. `sync(name)`: a synced upstream skill.
GI9|agents/st-git.md|Exception: a deny that starts with `Commit form denied:`.
GI9b|agents/st-git.md|Exception: a deny that starts with `Commit message denied:`.
CS1b|skills/st-init/SKILL.md|The git guard then denies a commit subject that is not `type(scope): what`, like `fix(019): handle empty list`."
CS2|skills/st-init/SKILL.md|`.stratum/git-instructions-kept`, `.stratum/commit-standard`, `.gitignore`,
CS4|README.md|A project with the empty, committed file `.stratum/commit-standard` also gets its commit subjects checked
CS4b|README.md|`st-init` asks whether to write it (default no). Delete the file to turn the check off.
ROWS

check "CS5 st-init step 1 asks the commit standard question" 'sed -n "/^1\. /,/^2\. /p" "$root/skills/st-init/SKILL.md" | grep -qF "If \`.stratum/commit-standard\` is missing, ask one question: \"Turn on the commit subject check (optional, default no)?"'
check "CS1c st-init step 1 writes the commit standard file on yes" 'sed -n "/^1\. /,/^2\. /p" "$root/skills/st-init/SKILL.md" | grep -qF "Yes: write the empty file \`.stratum/commit-standard\`. It is committed. No: write nothing."'
check "CS3 st-init step 13 sets the commit subject" 'sed -n "/^13\. /,\$p" "$root/skills/st-init/SKILL.md" | grep -qF "When \`.stratum/commit-standard\` exists, the commit subject is \`chore(stratum): set up Stratum\`."'
check "CS6 st-update does not ask the commit standard question" '[ -f "$root/skills/st-update/SKILL.md" ] && ! grep -qF -- commit-standard "$root/skills/st-update/SKILL.md"'

check "front matter skills/st-update/SKILL.md" 'head -n 5 "$root/skills/st-update/SKILL.md" | grep -qx "name: st-update"'

check "R9d no veent-commit-ask skills/st-update/SKILL.md" 'test -f "$root/skills/st-update/SKILL.md" && ! grep -qF -- veent-commit-ask "$root/skills/st-update/SKILL.md"'

while IFS='|' read -r id file start end phrase; do
  check "$id $file" 'scoped "$id" "$file" "$start" "$end" "$phrase"'
done <<'SCOPED'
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
SCOPED

exit $fail
