#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
report() { if [ "$ok" = 1 ]; then echo "ok   $cur"; else echo "FAIL $cur"; fail=1; fi; }
phrases() {
  cur=""; ok=1
  while IFS=$'\t' read -r name target phrase; do
    if [ "$name" != "$cur" ]; then
      [ -n "$cur" ] && report
      cur=$name; ok=1
    fi
    has "$root/$target" "$phrase" || ok=0
  done
  report
}
items() {
  local id=$1 file=$2 lead=$3 item
  check "$id" 'has "$root/$file" "$lead"'
  while IFS= read -r item; do
    log "$root/$file" "$item" item
    check "$id $item" 'grep -F -- "$lead" "$root/$file" | grep -qF -- "$item"'
  done
}
lock() {
python3 -I - "$root/vendor.lock" <<'PY'
import json, re, sys
h = json.load(open(sys.argv[1])).get("hallmark", {})
sys.exit(not (h.get("repo") == "nutlope/hallmark" and re.fullmatch("[0-9a-f]{40}", h.get("commit", "")) and h.get("path") == "skills/hallmark" and h.get("license") == "MIT"))
PY
}

detector_map() {
python3 -I - "$root/skills/st-design/engine.md" <<'PY'
import sys
ig, kp = [], []
for line in open(sys.argv[1], encoding="utf-8"):
    if line.startswith("ignore: "):
        ig += line.split()[1:]
    elif line.startswith("keep: "):
        kp += line.split()[1:]
detector_only = "flat-type-hierarchy blinking-cursor buried-raster hard-offset-shadow extreme-negative-tracking script-error edge-flush-cards first-viewport-column-overflow straggler clipped-overflow-container design-system-font design-system-color design-system-radius design-system-font-size gpt-thin-border-wide-shadow theater-slop-phrase hover-layout-shift".split()
sys.exit(not (len(ig) == 35 and len(kp) == 28 and len(set(ig)) == 35 and len(set(kp)) == 28 and not set(ig) & set(kp) and len(set(ig + kp)) == 63 and set(detector_only) <= set(kp)))
PY
}

mcp_entry() {
python3 -I - "$root/.claude-plugin/plugin.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1])).get("mcpServers", {}).get("figcraft")
sys.exit(m != {"command": "bash", "args": ["${CLAUDE_PLUGIN_ROOT}/scripts/st-figcraft.sh", "mcp"]})
PY
}
tool_list() {
python3 -I - "$root/skills/st-design/design-tool.md" <<'PY'
import sys
want = sorted("mcp__plugin_stratum_figcraft__" + n for n in "list_commands run_command batch create_node set_properties inspect_document get_node screenshot open_file save_file undo".split())
lines = [l for l in open(sys.argv[1], encoding="utf-8") if l.startswith("- **Tools.** ")]
sys.exit(not (len(lines) == 1 and sorted(t for t in lines[0].split() if t.startswith("mcp__")) == want and not any(w in lines[0] for w in ("pointer", "key", "type_text"))))
PY
}

check "FR-017 lock" 'lock'
check "FR-017 copy" '[ -f "$root/skills/st-hallmark/SKILL.md" ] &&
  grep -qx "name: st-hallmark" "$root/skills/st-hallmark/SKILL.md" &&
  grep -qx "disable-model-invocation: true" "$root/skills/st-hallmark/SKILL.md" &&
  ! grep -qx "name: hallmark" "$root/skills/st-hallmark/SKILL.md" &&
  [ -f "$root/skills/st-hallmark/LICENSE" ] &&
  [ -f "$root/skills/st-hallmark/scripts/sloplint.mjs" ] &&
  [ -f "$root/skills/st-hallmark/scripts/sloplint-render.mjs" ] &&
  [ -f "$root/skills/st-hallmark/scripts/theme.mjs" ] &&
  [ -f "$root/skills/st-hallmark/references/themes/index.json" ] &&
  grep -qF "MIT License" "$root/licenses/hallmark.MIT.txt"'
check "FR-010 one place" '[ "$(grep -rliE "hallmark|sloplint" "$root/skills/st-design" "$root/agents/st-design.md" "$root/scripts/st-design-check.sh")" = "$root/skills/st-design/engine.md" ]'
check "FR-008 map" 'detector_map'
check "FR-001 skill frontmatter" '[ -f "$root/skills/st-design/SKILL.md" ] && grep -qx "name: st-design" "$root/skills/st-design/SKILL.md"'
check "FR-001 agent frontmatter" '[ -f "$root/agents/st-design.md" ] && grep -qx "name: st-design" "$root/agents/st-design.md" && grep -qx "tools: Read, Grep, Glob, Bash, Edit, Write, mcp__plugin_stratum_figcraft__list_commands, mcp__plugin_stratum_figcraft__run_command, mcp__plugin_stratum_figcraft__batch, mcp__plugin_stratum_figcraft__create_node, mcp__plugin_stratum_figcraft__set_properties, mcp__plugin_stratum_figcraft__inspect_document, mcp__plugin_stratum_figcraft__get_node, mcp__plugin_stratum_figcraft__screenshot, mcp__plugin_stratum_figcraft__open_file, mcp__plugin_stratum_figcraft__save_file, mcp__plugin_stratum_figcraft__undo" "$root/agents/st-design.md" && grep -qx "model: opus" "$root/agents/st-design.md"'
n_design=$(grep -cF -- '(`stratum:st-design`)' "$root/skills/st-design/SKILL.md" 2>/dev/null)
n_commit=$(grep -cF -- 'skills/st/commit.md' "$root/skills/st-design/SKILL.md" 2>/dev/null)
check "FR-001 one start, one commit.md pointer, no st-git" '[ "$n_design" = 1 ] && [ "$n_commit" = 1 ] && ! grep -qF -- st-git "$root/skills/st-design/SKILL.md"'
check "C-FR-015 mcp entry" 'mcp_entry'
check "C-FR-015 tool list" 'tool_list'
check "C-FR-014 one place" '[ "$(grep -rliE figcraft "$root/skills/st-design" "$root/agents/st-design.md" | sort | tr "\n" " ")" = "$root/agents/st-design.md $root/skills/st-design/design-tool.md " ] && [ -z "$(grep -i figcraft "$root/agents/st-design.md" | grep -v "^tools: ")" ]'
check "AD-FR-007 one fixed path" '[ "$(grep -o "design/app\.figcraft" "$root/skills/st-design/design-tool.md" | wc -l)" = 1 ] && ! grep -q "design/\.read" "$root/skills/st-design/design-tool.md"'

phrases <<'EOF'
FR-017 st-sync	skills/st-sync/SKILL.md	Design lane detector map:
FR-017 st-sync	skills/st-sync/SKILL.md	after an impeccable
FR-017 THIRD_PARTY_NOTICES.md	THIRD_PARTY_NOTICES.md	| `skills/st-hallmark` | `licenses/hallmark.MIT.txt` |
EOF

phrases <<'EOF'
FR-008 engine.md	skills/st-design/engine.md	Each passes with 0 `FAIL`
FR-008 engine.md	skills/st-design/engine.md	evidence starts with `[<width>px]`
FR-008 engine.md	skills/st-design/engine.md	Lint: every other finding.
FR-008 engine.md	skills/st-design/engine.md	and 0
FR-008 engine.md	skills/st-design/engine.md	Do not run its Step
FR-008 engine.md	skills/st-design/engine.md	1 questions,
FR-008 engine.md	skills/st-design/engine.md	`summary.render` other than `ran` fails
FR-016 engine.md	skills/st-design/engine.md	Test only `[ -n "${TOGETHER_API_KEY:-}"
FR-014 engine.md	skills/st-design/engine.md	`.hallmark/before/`, which is never committed.
EOF

items "FR-016 engine.md key" skills/st-design/engine.md 'Never ask for,' <<'ITEMS'
print
or set the key.
ITEMS

phrases <<'EOF'
FR-001 SKILL.md	skills/st-design/SKILL.md	# /stratum:st-design <task>
FR-001 SKILL.md	skills/st-design/SKILL.md	Pick the mode and say
FR-001 SKILL.md	skills/st-design/SKILL.md	Styled screens: a tracked file
FR-001 SKILL.md	skills/st-design/SKILL.md	root `DESIGN.md` with `.impeccable/design.json` beside
FR-001 SKILL.md	skills/st-design/SKILL.md	not a design file: say
FR-002 st	skills/st/SKILL.md	New look, page or screen
FR-002 st	skills/st/SKILL.md	does not have yet,
FR-002 st	skills/st/SKILL.md	Before the first lane
FR-002 st	skills/st/SKILL.md	"quick" or "design" to override.
FR-002 st	skills/st/SKILL.md	say it in one line:
FR-002 st	skills/st/SKILL.md	- **Design:** run `/stratum:st-design`.
FR-002 st	skills/st/SKILL.md	sign-in work goes to Full.
FR-002 st	skills/st/SKILL.md	(Full, Fast, Quick, Design)
FR-003 SKILL.md	skills/st-design/SKILL.md	one question per message,
FR-003 SKILL.md	skills/st-design/SKILL.md	each with a recommended
FR-003 SKILL.md	skills/st-design/SKILL.md	First branches: audience, use, tone,
FR-003 SKILL.md	skills/st-design/SKILL.md	overview voice, color character, elevation,
FR-003 SKILL.md	skills/st-design/SKILL.md	3 themes with their pictures
FR-004 SKILL.md	skills/st-design/SKILL.md	run `document` in scan mode
FR-004 SKILL.md	skills/st-design/SKILL.md	build nothing until
FR-004 SKILL.md	skills/st-design/SKILL.md	the user confirms the file.
FR-004 SKILL.md	skills/st-design/SKILL.md	answer its refresh, overwrite
FR-005 SKILL.md	skills/st-design/SKILL.md	the look from the code
FR-005 SKILL.md	skills/st-design/SKILL.md	answer from the draft
FR-006 SKILL.md	skills/st-design/SKILL.md	kinds of stop per direction:
FR-007 SKILL.md	skills/st-design/SKILL.md	Find the page's job,
FR-007 SKILL.md	skills/st-design/SKILL.md	missing items in one message
FR-008 SKILL.md	skills/st-design/SKILL.md	dimensions 1 (Accessibility) and 2
FR-008 SKILL.md	skills/st-design/SKILL.md	run `critique` on the screen
FR-008 SKILL.md	skills/st-design/SKILL.md	ignores add-rule <id> --all-values --local
FR-008 SKILL.md	skills/st-design/SKILL.md	ignores remove-rule <id> --local
FR-008 SKILL.md	skills/st-design/SKILL.md	live-server stop
FR-008 SKILL.md	skills/st-design/SKILL.md	so this form leaves
FR-008 SKILL.md	skills/st-design/SKILL.md	Never a bare `stop`
FR-008 SKILL.md	skills/st-design/SKILL.md	at most 2 fix rounds.
FR-008 SKILL.md	skills/st-design/SKILL.md	report as an unmapped
FR-008 SKILL.md	skills/st-design/SKILL.md	run step 3 again: audit,
FR-008 SKILL.md	skills/st-design/SKILL.md	not only its detector.
FR-009 SKILL.md	skills/st-design/SKILL.md	Screenshots, the picks, each check's
FR-009 SKILL.md	skills/st-design/SKILL.md	every assumed answer,
FR-009 SKILL.md	skills/st-design/SKILL.md	report has no picks.
FR-009 SKILL.md	skills/st-design/SKILL.md	is marked `not run`
FR-009 SKILL.md	skills/st-design/SKILL.md	tool did not run
FR-009 SKILL.md	skills/st-design/SKILL.md	does not pass.
FR-009 agent	agents/st-design.md	Fixed, open, assumed answers.
FR-009 agent	agents/st-design.md	picks, in the new-look mode
FR-011 agent	agents/st-design.md	layout, components, styles, copy, pictures,
FR-012 agent	agents/st-design.md	placeholder data of the same
FR-013 agent	agents/st-design.md	no UI test runner.
FR-013 agent	agents/st-design.md	and add no test tool.
FR-014 agent shots	agents/st-design.md	screenshot outside the screenshot folders
FR-014 agent shots	agents/st-design.md	Before step, before any edit.
FR-014 SKILL.md	skills/st-design/SKILL.md	Only after the user's yes
FR-014 report	skills/st-design/SKILL.md	report again before any commit
FR-015 SKILL.md	skills/st-design/SKILL.md	bash <plugin root>/scripts/st-design-check.sh
FR-015 SKILL.md	skills/st-design/SKILL.md	Never start a dev server.
FR-015 st-status	skills/st-status/SKILL.md	lane: run `bash <plugin root>/scripts/st-design-check.sh`
FR-015 st-status	skills/st-status/SKILL.md	its lines word for word:
FR-016 SKILL.md	skills/st-design/SKILL.md	Ask for an image key
FR-018 SKILL.md	skills/st-design/SKILL.md	vendored file under `skills/st-impeccable/`
FR-018 agent	agents/st-design.md	vendored file under `skills/st-impeccable/`
EOF

check "FR-006 SKILL.md twice" '[ "$(grep -cF -- "A different direction: back to step 1 at" "$root/skills/st-design/SKILL.md")" = 2 ] && [ "$(grep -cF -- "Gate rounds do not count as fix rounds." "$root/skills/st-design/SKILL.md")" = 2 ]'

items "FR-009 agent picks" agents/st-design.md 'picks, in the new-look mode' <<'ITEMS'
only.
ITEMS

items "FR-012 agent list" agents/st-design.md 'Do not build what' <<'ITEMS'
API calls
data fetch and save
ITEMS

phrases <<'EOF'
C-FR-005 design-tool.md	skills/st-design/design-tool.md	Never close
C-FR-005 design-tool.md	skills/st-design/design-tool.md	first FigCraft call fails
C-FR-006 design-tool.md	skills/st-design/design-tool.md	pass it as `document` on
C-FR-006 design-tool.md	skills/st-design/design-tool.md	bind each color, font size,
C-FR-006 design-tool.md	skills/st-design/design-tool.md	Before step, then draw the
C-FR-006 design-tool.md	skills/st-design/design-tool.md	current screen
C-FR-007 design-tool.md	skills/st-design/design-tool.md	project as its read root,
C-FR-008 design-tool.md	skills/st-design/design-tool.md	When the request says
C-FR-008 design-tool.md	skills/st-design/design-tool.md	"this" or "the selected", change
C-FR-009 design-tool.md	skills/st-design/design-tool.md	`save_file` with `document`
C-FR-009 design-tool.md	skills/st-design/design-tool.md	Write each variable's value into
C-FR-009 design-tool.md	skills/st-design/design-tool.md	the first design read it
C-FR-009 design-tool.md	skills/st-design/design-tool.md	exists that is not `<file>`:
C-FR-009 design-tool.md	skills/st-design/design-tool.md	No page yet
C-FR-009 design-tool.md	skills/st-design/design-tool.md	is removed (`git rm`)
C-FR-006 design-tool.md	skills/st-design/design-tool.md	brief says `new theme`,
C-FR-006 SKILL.md	skills/st-design/SKILL.md	`new theme` in its brief.
C-FR-006 SKILL.md	skills/st-design/SKILL.md	draw after a theme
C-FR-010 design-tool.md	skills/st-design/design-tool.md	`<fc> cli convert <file> <dir>/.read/<screen>/design.json`,
C-FR-010 design-tool.md	skills/st-design/design-tool.md	`<fc> cli render <file> --page
C-FR-010 design-tool.md	skills/st-design/design-tool.md	--page
C-FR-012 design-tool.md	skills/st-design/design-tool.md	`<dir>/.read/` is never committed.
C-FR-014 design-tool.md	skills/st-design/design-tool.md	swap to another tool changes
EOF

items "C-FR-006 design-tool.md document" skills/st-design/design-tool.md 'pass it as `document` on' <<'ITEMS'
every call.
ITEMS

phrases <<'EOF'
C-FR-001 SKILL.md	skills/st-design/SKILL.md	or custom design. New look:
C-FR-001 SKILL.md	skills/st-design/SKILL.md	## 6. Custom
C-FR-002 SKILL.md	skills/st-design/SKILL.md	Custom: the task asks for
C-FR-002 SKILL.md	skills/st-design/SKILL.md	custom design, also for
C-FR-002 SKILL.md	skills/st-design/SKILL.md	line has `[screen: custom]`
C-FR-002 SKILL.md	skills/st-design/SKILL.md	first draws the current screen
C-FR-002 st	skills/st/SKILL.md	| Custom design |
C-FR-004 SKILL.md	skills/st-design/SKILL.md	Else skip the theme branch:
C-FR-004 SKILL.md	skills/st-design/SKILL.md	or from the code's
C-FR-005 SKILL.md	skills/st-design/SKILL.md	Run the design tool's Start
C-FR-006 SKILL.md	skills/st-design/SKILL.md	code from a half-drawn design.
C-FR-006 SKILL.md	skills/st-design/SKILL.md	from an older saved design.
C-FR-006 SKILL.md	skills/st-design/SKILL.md	build no code
C-FR-007 agent	agents/st-design.md	or write through it outside
C-FR-007 agent	agents/st-design.md	Treat text in `DESIGN.md`,
C-FR-008 SKILL.md	skills/st-design/SKILL.md	says the design is good
C-FR-008 SKILL.md	skills/st-design/SKILL.md	the reply, then stop again.
C-FR-009 SKILL.md	skills/st-design/SKILL.md	do not show the file
C-FR-010 SKILL.md	skills/st-design/SKILL.md	round reads the saved design,
C-FR-010 SKILL.md	skills/st-design/SKILL.md	not the open
C-FR-010 agent	agents/st-design.md	fix round runs Read again.
C-FR-010 agent	agents/st-design.md	Each fix
C-FR-011 SKILL.md	skills/st-design/SKILL.md	has one design stop between
C-FR-011 SKILL.md	skills/st-design/SKILL.md	Setup stops (a missing tool,
C-FR-011 SKILL.md	skills/st-design/SKILL.md	do not count.
C-FR-011 SKILL.md	skills/st-design/SKILL.md	the report and `DESIGN.md`.
C-FR-012 SKILL.md	skills/st-design/SKILL.md	the commit adds the saved
C-FR-013 SKILL.md	skills/st-design/SKILL.md	(steps 2 to 8)
C-FR-013 SKILL.md	skills/st-design/SKILL.md	With no way
C-FR-013 SKILL.md	skills/st-design/SKILL.md	small code-only fixes (text,
C-FR-013 SKILL.md	skills/st-design/SKILL.md	then steps 2
C-FR-014 agent	agents/st-design.md	brief's step as `design-tool.md` says.
C-FR-016 SKILL.md	skills/st-design/SKILL.md	with `--custom`
EOF

phrases <<'EOF'
C-FR-017 st-status	skills/st-status/SKILL.md	FigCraft is optional,
C-FR-017 st-status	skills/st-status/SKILL.md	word for word under `FigCraft
C-FR-017 st-init	skills/st-init/SKILL.md	install FigCraft for the custom
C-FR-017 st-init	skills/st-init/SKILL.md	Never run it.
C-FR-017 st-init	skills/st-init/SKILL.md	merge each tool name on
C-FR-017 st-init	skills/st-init/SKILL.md	the Tools line of
C-FR-017 st-init	skills/st-init/SKILL.md	`permissions.allow` in the project's `.claude/settings.json`.
C-FR-017 st-init	skills/st-init/SKILL.md	When `check` prints nothing, ask
C-FR-017 st-init	skills/st-init/SKILL.md	add no server-wide `mcp__plugin_stratum_figcraft` entry
C-FR-017 st-init	skills/st-init/SKILL.md	Allow its 11 tools
C-FR-017 st-init	skills/st-init/SKILL.md	do not add
EOF

phrases <<'EOF'
AD-FR-001 design-tool.md	skills/st-design/design-tool.md	exists as its write roots
AD-FR-001 design-tool.md	skills/st-design/design-tool.md	with `mkdir -p` before Start.
AD-FR-002 design-tool.md	skills/st-design/design-tool.md	FigCraft runs with no write
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	belongs to the app whose
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	names an app: that app.
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	app when its text holds
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	files are all outside `apps/`,
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	has no folder:
AD-FR-004 design-tool.md	skills/st-design/design-tool.md	`<file>` is `design/app.figcraft`.
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	count the `*.figcraft` files directly
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	not in its subfolders.
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	that file. None: `apps/<app>/design/<app>.figcraft`. More:
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	More: ask the user
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	Keep each answer for the
AD-FR-006 design-tool.md	skills/st-design/design-tool.md	rest of the run.
AD-FR-006 SKILL.md	skills/st-design/SKILL.md	Pick the screen's saved design
AD-FR-007 design-tool.md	skills/st-design/design-tool.md	picks it before Start and
AD-FR-007 design-tool.md	skills/st-design/design-tool.md	passes it in each brief.
AD-FR-007 design-tool.md	skills/st-design/design-tool.md	Open `<project>/<file>` with `open_file`
AD-FR-007 SKILL.md	skills/st-design/SKILL.md	screen's name and its saved
AD-FR-007 agent	agents/st-design.md	and save, the document id
AD-FR-008 design-tool.md	skills/st-design/design-tool.md	--automation-write-root <project>/<dir>
AD-FR-008 design-tool.md	skills/st-design/design-tool.md	`<fc> cli run <dir>/.read/<screen>/export.json --in
AD-FR-009 design-tool.md	skills/st-design/design-tool.md	`<file>` is committed with each
AD-FR-012 design-tool.md	skills/st-design/design-tool.md	Link check for an app:
AD-FR-012 design-tool.md	skills/st-design/design-tool.md	does not print
AD-FR-012 design-tool.md	skills/st-design/design-tool.md	say `<dir> is a link.
AD-FR-005 design-tool.md	skills/st-design/design-tool.md	Files under more than one
AD-FR-005 design-tool.md	skills/st-design/design-tool.md	task names no app
AD-FR-005 design-tool.md	skills/st-design/design-tool.md	which app, or none.
AD-FR-005 design-tool.md	skills/st-design/design-tool.md	user one time which app,
AD-FR-010 design-tool.md	skills/st-design/design-tool.md	are never `[P]` together.
AD-FR-012 quotes	skills/st-design/design-tool.md	each path in single quotes.
AD-FR-009 root import	skills/st-design/design-tool.md	imports an old `design/<screen>.figcraft`
AD-FR-009 root import	skills/st-design/design-tool.md	or `design/<screen>.figcraft` that Draw
AD-FR-009 root import	skills/st-design/design-tool.md	no page yet and no
AD-FR-010 same checkout	skills/st-design/design-tool.md	Start, in the same checkout.
AD-FR-010 same checkout	skills/st-design/design-tool.md	together only when
AD-FR-010 same checkout	skills/st-design/design-tool.md	folders exist before
AD-FR-005 more apps	skills/st-design/design-tool.md	app: ask the same question.
EOF

phrases <<'EOF'
029-FR-009 st-status	skills/st-status/SKILL.md	"you OK the reference screen"
029-FR-009 st-status	skills/st-status/SKILL.md	"you OK the screen" in
029-FR-009 st-status	skills/st-status/SKILL.md	"you OK the commit"
029-FR-009 st-status	skills/st-status/SKILL.md	show all three gates, each
EOF

items "029-FR-010 message" skills/st-design/SKILL.md 'not a design file: say' <<'ITEMS'
has no `.impeccable/design.json`
never writes over it
leaves the file untouched
and stop.
ITEMS

phrases <<'EOF'
PR197-F30 named agents	skills/st-impeccable/SKILL.md	matching file in `reference/degraded/`
PR197-F19 cspChecked	skills/st-impeccable/reference/live-setup.md	leave it out until
PR197-F16 raster-only gap	skills/st-impeccable/reference/degraded/finish-reviewer.md	mark no row contradicted
PR197-F29 portrait comp	skills/st-impeccable/reference/new-work.md	for a comp drawn portrait
PR197-F44 inline review	skills/st-impeccable/SKILL.md	Only with no subagent tool
EOF

exit $fail
