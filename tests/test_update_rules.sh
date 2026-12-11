#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
scoped() { log "$root/$2" "$5"; awk -v s="$3" -v e="$4" 'on && e != "" && $0 ~ e { exit } $0 ~ s { on = 1 } on' "$root/$2" | grep -qF -- "$5"; }
items() { local f=$root/$1 lead=$2 ok=0 i; has "$f" "$lead" || ok=1; shift 2; for i; do log "$f" "$i" item; grep -F -- "$lead" "$f" | grep -qF -- "$i" || ok=1; done; return $ok; }

while IFS='|' read -r id file phrase; do
  check "$id $file" 'has "$root/$file" "$phrase"'
done <<'ROWS'
R1|skills/st-update/SKILL.md|bash <script> audit <folder>
R1b|skills/st-update/SKILL.md|show the line and stop.
R2|skills/st-update/SKILL.md|rows that are not `current`
R2b|skills/st-update/SKILL.md|per folder with the count
R3|skills/st-update/SKILL.md|update all, or `skip <worktree>`
R3b|skills/st-update/SKILL.md|No: stop, nothing
R3c|skills/st-update/SKILL.md|or `skip <folder> <kind> <name>`
R3d|skills/st-update/SKILL.md|named by its folder, kind
R3e|skills/st-update/SKILL.md|left out of every step
R3f|skills/st-update/SKILL.md|`skip <folder> allow <settings file>:<entry>`
R3g|skills/st-update/SKILL.md|skip that names no row:
R4|skills/st-update/SKILL.md|The update installs that branch.
R4b|skills/st-update/SKILL.md|<branch>, not main.
R5|skills/st-update/SKILL.md|bash <script> plugin <folder>
R5b|skills/st-update/SKILL.md|with the next folder.
R5c|skills/st-update/SKILL.md|rows from this second audit.
R5d|skills/st-update/SKILL.md|Leave the skipped worktrees
R5e|skills/st-update/SKILL.md|Steps 5 to 7 take
R6|skills/st-update/SKILL.md|new `statusLine` command and ask.
R6b|skills/st-update/SKILL.md|For each `ask` row:
R7|skills/st-update/SKILL.md|question of st-init step 3,
R7d|skills/st-update/SKILL.md|3, 7 or 11, one
R7b|skills/st-update/SKILL.md|Skip: leave the file missing.
R7c|skills/st-update/SKILL.md|user to run `/stratum:st-constitution`
R8|skills/st-update/SKILL.md|git -C <checkout> add -- <paths> && git -C <checkout> commit -m 'chore(stratum): update harness files to <version>' -m '<one line per item>' -- <paths>
R8b|skills/st-update/SKILL.md|commit ends with `-- <paths>`,
R8f|skills/st-update/SKILL.md|user staged before
R8c|skills/st-update/SKILL.md|No `-A`, no
R8d|skills/st-update/SKILL.md|`--amend`, no `--no-verify`, no push
R8e|skills/st-update/SKILL.md|files that `fix` printed
R9b|skills/st-update/SKILL.md|give the exact command (D11)
R9c|skills/st-update/SKILL.md|Name no personal script.
R10|skills/st-update/SKILL.md|blocks: keep the exact command
R11|skills/st-update/SKILL.md|Per folder: what changed,
R11b|skills/st-update/SKILL.md|Restart running Claude Code sessions
R11c|skills/st-update/SKILL.md|item skipped at the gate.
R11d|skills/st-update/SKILL.md|the user must run.
R11e|skills/st-update/SKILL.md|Name each worktree and
R13|README.md|claude plugin update stratum@stratum -s local
R13b|README.md|claude plugin update stratum@stratum -s project
R13c|README.md|bash tests/test_st_update.sh
R13d|README.md|bash tests/test_update_rules.sh
R13e|README.md|bash tests/test_update_items.sh
R13f|README.md|say `risk <level>` again in each worktree that runs work
GI1|skills/st-init/SKILL.md|12. **Git instructions.**
GI2|skills/st-init/SKILL.md|jq into only that file.
GI2b|skills/st-init/SKILL.md|made as `{"includeGitInstructions": false}`.
GI2c|skills/st-init/SKILL.md|Not at all: write no
GI2d|skills/st-init/SKILL.md|is not valid JSON:
GI3|skills/st-init/SKILL.md|`CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS` is set
GI4|skills/st-init/SKILL.md|13. **Report**
GI4b|skills/st-init/SKILL.md|write the empty file `.stratum/git-instructions-kept`
GI4c|skills/st-init/SKILL.md|`.stratum/advisor.json`, `.stratum/git-instructions-kept`,
GI5|skills/st-update/SKILL.md|instructions, once per run:
GI5b|skills/st-update/SKILL.md|marker in each listed folder
GI6|skills/st-update/SKILL.md|ponytail: one-time step for checkouts
GI6b|skills/st-update/SKILL.md|up before 019,
GI6c|skills/st-update/SKILL.md|every Stratum checkout on
GI7|skills/st-update/SKILL.md|`.claude/settings.json` or `.stratum/git-instructions-kept` when
GI7|skills/st-update/SKILL.md|the git instructions paragraph wrote
GI8d|agents/st-git.md|`plan(NNN)`: spec and plan files
GI9|agents/st-git.md|starts with `Commit form denied:`.
GI9b|agents/st-git.md|starts with `Commit message denied:`.
CS1b|skills/st-init/SKILL.md|is not `type(scope): what`,
CS2|skills/st-init/SKILL.md|`.stratum/git-instructions-kept`, `.stratum/commit-standard`, `.gitignore`,
CS4|README.md|A project with the empty, committed file `.stratum/commit-standard` also gets its commit subjects checked
CS4b|README.md|`st-init` asks whether to write it (default no). Delete the file to turn the check off.
ROWS

check "R9 skills/st-update/SKILL.md" '[ "$(grep -cF -- "A denied commit: quote the deny reason and" "$root/skills/st-update/SKILL.md")" = 2 ]'
check "R12 skills/st-update/SKILL.md" 'items skills/st-update/SKILL.md "Never: change" "a user data file" "write before the gate" "stage a path" "it did not change," "run \`claude plugin update\`" "edit \`installed_plugins.json\`"'
check "GI8 agents/st-git.md" 'items agents/st-git.md "Form: \`git commit -m '\''subject'\''" "Single quotes." "No heredoc" "no \`-F\`" "no backticks" "no \`\$(\`" "\`\${\`" "\`<(\`" "\`>(\`" "anywhere in the message"'
check "GI8b agents/st-git.md" 'items agents/st-git.md "Subject: \`type(scope): what changed\`," "72 characters or fewer" "lower case type" "no final period"'
check "GI8c agents/st-git.md" 'items agents/st-git.md "Types: feat," feat fix refactor docs style test chore spec plan sync'

check "CS5 st-init step 1 asks the commit standard question" 'log "$root/skills/st-init/SKILL.md" "is missing, ask one question:"; sed -n "/^1\. /,/^2\. /p" "$root/skills/st-init/SKILL.md" | grep -qF "is missing, ask one question:"'
check "CS1c st-init step 1 writes the commit standard file on yes" 'log "$root/skills/st-init/SKILL.md" "write the empty file \`.stratum/commit-standard\`."; sed -n "/^1\. /,/^2\. /p" "$root/skills/st-init/SKILL.md" | grep -qF "write the empty file \`.stratum/commit-standard\`."'
check "CS3 st-init step 13 sets the commit subject" 'log "$root/skills/st-init/SKILL.md" "is \`chore(stratum): set up Stratum\`."; sed -n "/^13\. /,\$p" "$root/skills/st-init/SKILL.md" | grep -qF "is \`chore(stratum): set up Stratum\`."'
check "CS6 st-update does not ask the commit standard question" '[ -f "$root/skills/st-update/SKILL.md" ] && ! grep -qF -- commit-standard "$root/skills/st-update/SKILL.md"'

check "front matter skills/st-update/SKILL.md" 'head -n 5 "$root/skills/st-update/SKILL.md" | grep -qx "name: st-update"'

check "R9d no veent-commit-ask skills/st-update/SKILL.md" 'test -f "$root/skills/st-update/SKILL.md" && ! grep -qF -- veent-commit-ask "$root/skills/st-update/SKILL.md"'

while IFS='|' read -r id file start end phrase; do
  check "$id $file" 'scoped "$id" "$file" "$start" "$end" "$phrase"'
done <<'SCOPED'
OQ1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|never go to the gate
OQ1b|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|run, before the rules
FV1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|ask one question, "Update FigCraft
FV2|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|`uname -m`. Never run it.
DM1|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|run the Design migration section
DM2|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|Then leave both rows out
DM2b|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|of every later step,
DM2c|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|of step 4 included.
FV3|skills/st-update/SKILL.md|^1[.] [*][*]|^2[.] [*][*]|give the release page
DM3|skills/st-update/SKILL.md|^Never:|^## Design migration|never changes `design/app.figcraft`.
DM3b|skills/st-update/SKILL.md|^Never:|^## Design migration|behind its own yes
DM3c|skills/st-update/SKILL.md|^Never:|^## Design migration|to "write before the gate":
DM3d|skills/st-update/SKILL.md|^Never:|^## Design migration|one write before the gate
DM3e|skills/st-update/SKILL.md|^Never:|^## Design migration|It only makes new
DM4|skills/st-update/SKILL.md|^## Design migration||reads `design/app.figcraft` and changes nothing.
DM4b|skills/st-update/SKILL.md|^## Design migration||moves '<c>'
DM5|skills/st-update/SKILL.md|^## Design migration||with the reason: no app,
DM5b|skills/st-update/SKILL.md|^## Design migration||No question per page.
DM6|skills/st-update/SKILL.md|^## Design migration||No `move` line: ask nothing.
DM6b|skills/st-update/SKILL.md|^## Design migration||run after a migration asks
DM6c|skills/st-update/SKILL.md|^## Design migration||each app that got pages
DM7|skills/st-update/SKILL.md|^## Design migration||once: move them, or no.
DM7b|skills/st-update/SKILL.md|^## Design migration||No: change nothing.
DM8|skills/st-update/SKILL.md|^## Design migration||A no writes nothing,
DM9|skills/st-update/SKILL.md|^## Design migration||a `page.select` with `{"id": <id>}`
DM9b|skills/st-update/SKILL.md|^## Design migration||is not a `move` line
DM10|skills/st-update/SKILL.md|^## Design migration||--in '<c>/design/app.figcraft' --out '<c>/apps/<app>/design/<app>.figcraft'
DM11|skills/st-update/SKILL.md|^## Design migration||same as the sum taken
DM11b|skills/st-update/SKILL.md|^## Design migration||before the first `cli run`.
DM12|skills/st-update/SKILL.md|^## Design migration||git -C '<c>' commit -m 'chore(stratum): move app screens out of design/app.figcraft'
DM14|skills/st-update/SKILL.md|^## Design migration||and never a page name.
DM15|skills/st-update/SKILL.md|^## Design migration||first take `sha256sum '<c>/design/app.figcraft'`
DM16|skills/st-update/SKILL.md|^## Design migration||fails): do not commit,
DM17|skills/st-update/SKILL.md|^## Design migration|^Run `<fc> cli run|`*.figcraft` file, skip that app
DM18|skills/st-update/SKILL.md|^## Design migration||run `rm -rf '<c>/apps/<app>/design/.read/migrate'`,
DM18b|skills/st-update/SKILL.md|^## Design migration||After each app's check,
DM18c|skills/st-update/SKILL.md|^## Design migration||also after a skip
DM18d|skills/st-update/SKILL.md|^## Design migration||so no `trim.json`
DM13|README.md|||stay there until `/stratum:st-update` moves them into the app's own saved design.
SY1|skills/st-sync/SKILL.md|^4[.] |^5[.] |`gh release view -R storytold/figcraft --json tagName -q .tagName`.
SY2|skills/st-sync/SKILL.md|^4[.] |^5[.] |commit `sync(figcraft): supported version (v<old>..v<new>)`.
SY3|skills/st-sync/SKILL.md|^4[.] |^5[.] |both places on the Install
SY4|skills/st-sync/SKILL.md|^4[.] |^5[.] |`check` does not change.
SCOPED

exit $fail
