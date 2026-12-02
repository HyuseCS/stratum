#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
agent="${ST_INSPECT_AGENT:-$root/agents/st-inspect.md}"
skill="${ST_INSPECT_SKILL:-$root/skills/st-inspect/SKILL.md}"
readme="${ST_INSPECT_README:-$root/README.md}"
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
report() { if [ "$ok" = 1 ]; then echo "ok   $cur"; else echo "FAIL $cur"; fail=1; fi; }
phrases() {
  cur=""; ok=1
  while IFS=$'\t' read -r name target phrase; do
    if [ "$name" != "$cur" ]; then
      [ -n "$cur" ] && report
      cur=$name; ok=1
    fi
    case $target in
      agent) f=$agent ;;
      skill) f=$skill ;;
      readme) f=$readme ;;
      *) f=$root/$target ;;
    esac
    grep -qF -- "$phrase" "$f" || ok=0
  done
  report
}

check "agent frontmatter" 'grep -qx "name: st-inspect" "$agent" && grep -qx "tools: Read, Grep, Glob, Bash, Edit" "$agent" && grep -qx "model: opus" "$agent"'
phrases <<'EOF'
C1	agent	Duplicate requirements
C2	agent	Vague words with no measure
C2	agent	leftover placeholders
C3	agent	a story with no acceptance criteria
C3	agent	a task naming a file the spec and plan never define
C4	agent	Any break of a constitution MUST rule is CRITICAL
C5	agent	a requirement with no task
C5	agent	a task with no requirement
C5	agent	a success criterion with no task
C6	agent	one concept with two names
C6	agent	conflicting requirements
C7	agent	a test task placed after its build task
C7	agent	`[P]` tasks that touch the same file
C8	agent	Severity: critical, high, medium, low
C9	agent	Coverage line: requirements covered by tasks / total, by tests / total
C10	agent	Offer each fix, never apply it
C10	agent	needs a user decision
C11	agent	a task that names an operator check as a gate without naming the action it gates
V1	agent	Do not install anything
V1	agent	read-only commands
V2	agent	a named test that can fail
V2	agent	the test command and its runner exist
V3	agent	Name each caller that breaks
V3	agent	Migrations need a rollback note
V4	agent	minors' data
V4	agent	Secrets never in code or git
V5	agent	PASS, CONCERN or FAIL
V5	agent	Any FAIL means BLOCKED. Only CONCERNs means CONDITIONAL.
V6	agent	replace an older `## Validate` section
V6	agent	Date: YYYY-MM-DD. Verdict: PASS | CONDITIONAL | BLOCKED
FR-003	agent	Edit anything except the `## Validate` section of `plan.md`
FR-003	agent	Install packages, run migrations, or change config
FR-003	agent	Run `git add` or `git commit`
FR-004	agent	Line 1: the net verdict (PASS, CONDITIONAL, BLOCKED) and counts
FR-004	agent	the per-check verdict (PASS, CONCERN, FAIL) of each validate check
EOF
check "skill frontmatter" 'grep -qx "name: st-inspect" "$skill"'
phrases <<'EOF'
FR-005	skill	Start the `st-inspect` subagent (`stratum:st-inspect`)
S1	skill	only `plan.md` may change
S1	skill	touches only its `## Validate` section
S1	skill	Note `git status --porcelain`
S2	skill	drop the false ones
S2	skill	one at a time
S3	skill	Fixes to spec, plan or tasks go to the `st-plan` subagent
S3	skill	have `st-git` commit them
S4	skill	If any CRITICAL finding was fixed, run `st-inspect` once more
S5	skills/st-plan/SKILL.md	a simpler or better approach
S5	skills/st-plan/SKILL.md	tasks to cut or merge
S5	skills/st-plan/SKILL.md	big ones go to the user before the gate
S7	skill	a fix removed or renamed a task
S6	skill	OK to build?
S6	skill	findings dropped
EOF
n=$(grep -cF '(`stratum:' "$skill")
check "one agent" '[ "$n" = 1 ]'

(cd "$root" && git grep -qwE 'st-(check|validate)' -- . ':!specs'); old_rc=$?
check "old names gone" '[ "$old_rc" = 1 ]'
agents=("$root"/agents/*.md); count=${#agents[@]}
check "17 agents" '[ "$count" = 17 ]'
phrases <<'EOF'
rename skills/st/SKILL.md:32	skills/st/SKILL.md	`/stratum:st-plan`, `/stratum:st-inspect`, `/stratum:st-build`
rename skills/st-full/SKILL.md:12	skills/st-full/SKILL.md	3. `/stratum:st-inspect` (gate: user OKs the build)
rename skills/st-plan/SKILL.md:35	skills/st-plan/SKILL.md	Next phase: `/stratum:st-inspect`.
rename skills/st-status/SKILL.md:13	skills/st-status/SKILL.md	Inspect → "you OK the
rename skills/st-status/SKILL.md:37	skills/st-status/SKILL.md	stratum:st-inspect
rename skills/st-model/SKILL.md:35	skills/st-model/SKILL.md	stratum:st-inspect
rename skills/st-init/SKILL.md:28	skills/st-init/SKILL.md	Show a table of the 17 agents
rename tests/test_model_files.sh:31	tests/test_model_files.sh	stratum:st-inspect
rename README.md:75	README.md	| 3 | Inspect | `st-inspect` checks the files agree and the plan can be built | You OK the build |
rename README.md:90	README.md	`st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close`
rename README.md:114-115	README.md	| `st-inspect` | Opus | Spec, plan, and tasks agree; setup, test coverage, breaking changes, security |
rename README.md:171-172	README.md	`st-inspect` and `st-review` have no entry and keep the plugin default
rename README.md:259	README.md	bash tests/test_inspect.sh
rename DESIGN.md:59-60	DESIGN.md	| `st-inspect` | Spec Kit analyze + vc validate | Opus | No | Spec, plan and tasks agree, and the plan is buildable: setup, test coverage, breaking changes, security. |
rename DESIGN.md:82	DESIGN.md	`st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close`
rename DESIGN.md:119	DESIGN.md	| 3 | Inspect (`st-inspect`) | analyze and validate in one pass. Findings that need a decision go to the user. | User OKs the build |
EOF
d=$(grep -m1 "^description:" "$root/skills/st-full/SKILL.md")
check "rename skills/st-full/SKILL.md:3" 'grep -qF -- "Full lane (Define, Plan, Inspect, Build, Close)" <<<"$d"'
agrow='^\| `[^`]*` \| (Opus|Sonnet|Haiku|Fable) \|'
miss=$(diff <(for d in "$root"/skills/*/; do [ -f "$d/SKILL.md" ] && basename "$d"; done | sort) \
  <(grep -E '^\| `st' "$readme" | grep -vE "$agrow" | sed 's/ | .*//' | grep -oE '`(st[a-z-]*|-[a-z]+)' | tr -d '`' | sed 's/^-/st-ponytail-/' | sort -u))
check "README skills" '[ -z "$miss" ]'
miss=$(diff <(for f in "$root"/agents/*.md; do
    m=$(sed -n 's/^model: //p' "$f"); echo "$(basename "$f" .md) $(echo "${m:0:1}" | tr a-z A-Z)${m:1}"
  done | sort) \
  <(grep -E "$agrow" "$readme" | sed -E 's/^\| `([^`]*)` \| ([A-Za-z]+) \|.*/\1 \2/' | sort -u))
check "README agents" '[ -z "$miss" ]'
miss=""
while read -r t; do
  [ -e "$root/$t" ] || miss="$miss $t"
done < <({ grep -oE '`(agents|hooks|licenses|procedures|scripts|skills|statusline|templates|tests)/[^` ]*`|`vendor\.lock`' "$readme"; grep -oE '\]\([^)]*\.md\)' "$readme"; } | tr -d '`' | sed -E 's/^\]\((.*)\)$/\1/')
check "README paths" '[ -z "$miss" ]'
miss=""
while read -r t; do
  [ -e "$root/$t" ] || miss="$miss $t"
done < <(grep -oE 'tests/[A-Za-z0-9_.-]*[A-Za-z0-9_]' "$readme")
for f in "$root"/tests/test_*; do
  grep -qF -- "tests/$(basename "$f")" "$readme" || miss="$miss $(basename "$f")"
done
check "README tests" '[ -z "$miss" ]'
miss=""
keys=$(python3 -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))))' "$root/statusline/themes.json")
for k in $keys; do grep -qF -- "\`$k\`" "$readme" || miss="$miss $k"; done
check "README themes" '[ -n "$keys" ] && [ -z "$miss" ]'
miss=""
keys=$(python3 -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))["userConfig"]))' "$root/.claude-plugin/plugin.json")
for k in $keys; do grep -qF -- "\`$k\`" "$readme" || miss="$miss $k"; done
check "README git guard" '[ -n "$keys" ] && [ -z "$miss" ]'
phrases <<'EOF'
README st-status	readme	missing tools, duplicate installs, days since the last upstream sync, model overrides
README st-init	readme	asks for the git guard modes and any model overrides
README st-init	readme	writes the `AGENTS.md` and `CLAUDE.md` pointers
README python3	readme	git guard, model overrides hook, phase hook, statusline, handoff facts
EOF
check "statusline test passes under LC_ALL=C" 'out=$(LC_ALL=C bash "$root/tests/test_statusline.sh" 2>&1); [ $? = 0 ] && ! grep -qv "^ok" <<<"$out"'
phrases <<'EOF'
lessons st-close target	agents/st-close.md	the target file, and the reason for that target
lessons st-close target	agents/st-close.md	before any file of the app is opened
lessons st-close write	skills/st-close/SKILL.md	write the rule to the target file yourself
lessons st-close write	skills/st-close/SKILL.md	`@ORDINANCE.md`
lessons st-fast	skills/st-fast/SKILL.md	the files a kept lesson went to
lessons st-close no app	agents/st-close.md	If no changed file is under `apps/`, the target
lessons st-close missing	skills/st-close/SKILL.md	create it with that one rule
lessons st-close missing	skills/st-close/SKILL.md	show the user the line `@.stratum/<app>-constitution.md`
lessons st-close missing	skills/st-close/SKILL.md	tell the user and do not write the rule
lessons st-fast skip	skills/st-fast/SKILL.md	kept no lesson and added no `.gitignore` line
split st-constitution	skills/st-constitution/SKILL.md	| `apps/<app>/ORDINANCE.md`
split st-constitution	skills/st-constitution/SKILL.md	before any file of the app is opened
split st-init	skills/st-init/SKILL.md	| `apps/<app>/ORDINANCE.md`
split st-init	skills/st-init/SKILL.md	before any file of the app is opened
lessons design	DESIGN.md	each with a target file and the reason
EOF
check "no docs/lessons.md" '! grep -rqF -- "docs/lessons.md" "$root/agents" "$root/skills" "$root/DESIGN.md" "$root/README.md"'

phrases <<'EOF'
lessons holding st-close	agents/st-close.md	lessons to `<project>/.stratum/lessons.md`
lessons holding st-close	agents/st-close.md	you may write `.stratum/lessons.md`
lessons holding empty	skills/st-close/SKILL.md	Remove a dropped lesson from
lessons holding empty	skills/st-close/SKILL.md	a kept lesson once its rule is in the target file
lessons holding empty	skills/st-close/SKILL.md	has `.stratum/lessons.md`
lessons holding st-init	skills/st-init/SKILL.md	`.stratum/lessons.md`,
lessons holding design	DESIGN.md	`.stratum/lessons.md` (not tracked by git)
ordinance read	agents/st-plan.md	`<project>/apps/<app>/ORDINANCE.md` for each app the feature touches
ordinance read	agents/st-inspect.md	`<project>/apps/<app>/ORDINANCE.md` for each app the feature touches
ordinance rule	agents/st-inspect.md	break a constitution or app ordinance rule
ordinance rule	agents/st-plan.md	Respect the constitution and the app ordinances
EOF
check "no report-only lessons" '! grep -qF -- "Write no lessons file" "$root/agents/st-close.md"'

phrases <<'EOF'
H1 st-close constitution	agents/st-close.md	constitution.md`, if present
H2 st-close skill phase	skills/st-close/SKILL.md	After the commit lands, say `Phase: done` on its own line: the Stratum hook sets `phase` to `done`.
H2 st-close never	agents/st-close.md	`.stratum/constitution.md`, `.stratum/` state, or plugin files.
H2 readme phase	readme	the `st-close` skill (Full Close) and the `st-fast` skill set `phase` to `done` after their last commit
H2 design phase	DESIGN.md	The `st-close` skill (Full Close) and the `st-fast` skill set `phase` to `done` after their last commit.
EOF
check "H2 st-close agent writes no phase" '! grep -qF -- "set \`phase\` to \`done\`" "$root/agents/st-close.md"'

phrases <<'EOF'
#83 FR-005 plan read	agents/st-plan.md	- `<project>/specs/programs/<name>/decisions.md`, when `<feature>/spec.md` has a line that starts with `Program: `; `<name>` is the rest of that line. If `<name>` is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`), read no program file and say so. Take the program from that line only, never from `.stratum/state.json`. With no such line, read no program file.
#83 FR-005 inspect read	agents/st-inspect.md	- `<project>/specs/programs/<name>/decisions.md`, when `<feature>/spec.md` has a line that starts with `Program: `; `<name>` is the rest of that line. If `<name>` is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`), read no program file and say so. Take the program from that line only, never from `.stratum/state.json`. With no such line, read no program file.
#83 FR-010 plan cites	agents/st-plan.md	- For a feature with a program, follow each live `P` decision, a line that starts with `- P`. A line that starts with `- CHANGED by P<n>` is history: follow `P<n>`, not its text. Only for a feature with a program, under `## Constitution Check` in plan.md, write one line `Program decisions followed: <P codes>`, or `Program decisions followed: none`. A plan that breaks a live `P` decision is an open decision. If the program `decisions.md` is missing, say so as a finding and go on.
#83 FR-011 inspect flags	agents/st-inspect.md	- Program decisions: a spec, plan or task line that goes against a live `P` decision, a line that starts with `- P`. Name the `P` code and quote the line. A line that starts with `- CHANGED by P<n>` is history: check against `P<n>`, never against its old text. Each such finding needs a user decision. If the program `decisions.md` is missing, report it as a low finding; it does not stop the lane.
#83 FR-013 close heading	agents/st-close.md	### 5. Program report
#83 FR-006 close no line	agents/st-close.md	Only when the orchestrator tells you to write the program report and `<feature>/spec.md` has a line that starts with `Program: `; `<name>` is the rest of that line. Take the program from that line only, never from `.stratum/state.json`. With no such instruction or no such line, write no report and read no file in `specs/programs/`.
#83 FR-013 close missing	agents/st-close.md	If `<name>` is not lower-case letters and digits in words joined by hyphens (`[a-z0-9]+(-[a-z0-9]+)*`), read no file in `specs/programs/`, write no report file, and say in your report that the name is not in that form, with the form.
#83 FR-013 close no folder	agents/st-close.md	If `<project>/specs/programs/<name>/` is missing, say so in your report and write no report file.
#83 FR-018 close own report	agents/st-close.md	Write `<project>/specs/programs/<name>/<feature folder name>-report.md` as a whole new file, also when it exists. Change no other file in `specs/programs/`.
#83 FR-013 close parts	agents/st-close.md	Its parts, in this order: `## What was built`, `## Known differences from the plan`, `## Risks left`, `## Forward items`, `## Release status`. A part with nothing says `None`.
#83 FR-014 close IDs	agents/st-close.md	Each forward item is one line `- <NNN>-F<n>: <item>`, with `<NNN>` the feature number and `<n>` counted from 1 in this report.
#83 FR-018 close keep IDs	agents/st-close.md	On a rerun, keep the ID of each item that was already in the old report.
#83 FR-015 close closed items	agents/st-close.md	An open forward item is a line under `## Forward items` of another report of the program whose ID no report lists under `## Closed forward items`. For this check, ignore this feature's own old report. When the built code closes open forward items, add `## Closed forward items` right after `## Forward items`, with one line `- <ID>` for each.
#83 FR-013 close release	agents/st-close.md	Release status: the state of the feature's branch at Close, for example "not merged, PR open".
#83 FR-013 close report	agents/st-close.md	- Program report: its path, or `none`.
#83 FR-013 skill passes	skills/st-close/SKILL.md	Also tell it: write the program report.
#83 FR-013 skill verify	skills/st-close/SKILL.md	For a feature with a program, check that the program report has the five parts in order, then show its path.
#83 FR-013 skill none	skills/st-close/SKILL.md	If st-close reports `none` for a feature with a program, show its reason.
#83 FR-001 skill commit	skills/st-close/SKILL.md	For a feature with a program, the commit also has the program report.
#83 close drift no programs	agents/st-close.md	Never change a file in `specs/programs/` in this step; only step 5 writes there.
#83 fast skill drift no programs	skills/st-fast/SKILL.md	The drift fix never lists or changes a file in `specs/programs/`.
#83 fast agent no programs	agents/st-fast.md	- List a file in `specs/programs/` in the change plan.
EOF
check "#83 fast writes no report" '! grep -qF -- "write the program report" "$root/skills/st-fast/SKILL.md"'

exit $fail
