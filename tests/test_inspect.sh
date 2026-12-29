#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
agent="${ST_INSPECT_AGENT:-$root/agents/st-inspect.md}"
skill="${ST_INSPECT_SKILL:-$root/skills/st-inspect/SKILL.md}"
readme="${ST_INSPECT_README:-$root/README.md}"
commands="$root/docs/commands.md"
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
    has "$f" "$phrase" || ok=0
  done
  report
}

check "agent frontmatter" 'grep -qx "name: st-inspect" "$agent" && grep -qx "tools: Read, Grep, Glob, Bash, Edit" "$agent" && grep -qx "model: opus" "$agent"'
phrases <<'EOF'
C1	agent	Duplicate requirements
C2	agent	Vague words with no measure
C2	agent	leftover placeholders
C3	agent	story with no acceptance criteria
C3	agent	spec and plan never define
C4	agent	MUST rule is CRITICAL
C5	agent	a requirement with no task
C5	agent	a task with no requirement
C5	agent	success criterion with no task
C6	agent	one concept with two names
C6	agent	conflicting requirements
C7	agent	placed after its build task
C7	agent	that touch the same file
C8	agent	Severity: critical, high, medium, low
C8 levels	agent	**CRITICAL**: Violates constitution MUST
C8 levels	agent	**HIGH**: Duplicate or conflicting requirement
C8 levels	agent	**MEDIUM**: Terminology drift
C8 levels	agent	**LOW**: Style/wording improvements
C9	agent	requirements covered by tasks
C10	agent	fix, never apply it
C10	agent	decision or goes to st-plan
C10	agent	Offer each
C11	agent	operator check as a gate
C12	agent	Field citations, only when
V1	agent	Do not install anything
V1	agent	read-only commands
V2	agent	named test that can fail
V2	agent	and its runner exist
V3	agent	Name each caller that breaks
V3	agent	Migrations need a rollback note
V4	agent	minors' data
V4	agent	Secrets never in code
V5	agent	PASS, CONCERN or FAIL
V5	agent	Any FAIL means BLOCKED.
V5	agent	Only CONCERNs means CONDITIONAL.
V6	agent	replace an older `## Validate`
V6	agent	Date: YYYY-MM-DD. Verdict:
FR-003	agent	anything except the `## Validate`
FR-003	agent	Install packages,
FR-003	agent	Run `git add`
FR-004	agent	Line 1: the net verdict
FR-004	agent	per-check verdict (PASS, CONCERN, FAIL)
EOF
check "FR-003 items" '(for i in "run migrations" "change config"; do log "$agent" "$i" item; grep -F -- "Install packages," "$agent" | grep -qF -- "$i" || exit 1; done; log "$agent" "\`git commit\`" item; grep -F -- "Run \`git add\`" "$agent" | grep -qF -- "\`git commit\`")'
check "skill frontmatter" 'grep -qx "name: st-inspect" "$skill"'
phrases <<'EOF'
S0	skill	bash <plugin root>/scripts/check-prerequisites.sh --require-spec --require-plan --require-tasks
S0	skill	On a non-zero exit
S0	skill	its `ERROR:` line and stop
S0	skill	do not start the agent
FR-005	skill	Start the `st-inspect` subagent (`stratum:st-inspect`)
S1	skill	only `plan.md` may change
S1	skill	touches only its `## Validate`
S1	skill	Note `git status --porcelain`
S2	skill	drop the false ones
S2	skill	one at a time
S3	skill	go to the `st-plan` subagent
S3	skill	then commit them yourself,
S4	skill	fixed, run `st-inspect` once more
S5	skills/st-plan/SKILL.md	a simpler or better approach
S5	skills/st-plan/SKILL.md	tasks to cut or merge
S5	skills/st-plan/SKILL.md	ones go to the user
S7	skill	removed or renamed a task
S6	skill	Ask: "OK to build?"
S6	skill	findings dropped
EOF
n=$(grep -cF '(`stratum:' "$skill")
check "one agent" '[ "$n" = 1 ]'

(cd "$root" && git grep -qwE 'st-(check|validate)' -- . ':!specs'); old_rc=$?
check "old names gone" '[ "$old_rc" = 1 ]'
agents=("$root"/agents/*.md); count=${#agents[@]}
check "16 agents" '[ "$count" = 16 ]'
phrases <<'EOF'
rename skills/st/SKILL.md:32	skills/st/SKILL.md	`/stratum:st-plan`, `/stratum:st-inspect`, `/stratum:st-build`
rename skills/st-full/SKILL.md:12	skills/st-full/SKILL.md	3. `/stratum:st-inspect` (gate: user OKs
rename skills/st-plan/SKILL.md:35	skills/st-plan/SKILL.md	Next phase: `/stratum:st-inspect`.
rename skills/st-status/SKILL.md:13	skills/st-status/SKILL.md	Inspect → "you OK the
rename skills/st-status/SKILL.md:13	skills/st-status/SKILL.md	build"; Build →
rename skills/st-status/SKILL.md:37	skills/st-status/SKILL.md	stratum:st-inspect
rename skills/st-model/SKILL.md:35	skills/st-model/SKILL.md	stratum:st-inspect
rename skills/st-init/SKILL.md:28	skills/st-init/SKILL.md	table of the 16 agents
rename tests/test_model_files.sh:31	tests/test_model_files.sh	stratum:st-inspect
rename README.md:75	README.md	| 3 | Inspect | `st-inspect` checks the files agree and the plan can be built | You OK the build |
rename README.md:90	docs/commands.md	`st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close`
rename README.md:114-115	docs/commands.md	| `st-inspect` | Opus | Spec, plan, and tasks agree; setup, test coverage, breaking changes, security |
rename README.md:171-172	README.md	`st-inspect` and `st-review` have no entry and keep the plugin default
rename README.md:259	README.md	bash tests/test_inspect.sh
rename DESIGN.md:59-60	DESIGN.md	| `st-inspect` | Spec Kit analyze + vc validate | Opus | No | Spec, plan and tasks agree, and the plan is buildable: setup, test coverage, breaking changes, security. |
rename DESIGN.md:82	DESIGN.md	`st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close`
rename DESIGN.md:119	DESIGN.md	| 3 | Inspect (`st-inspect`) | analyze and validate in one pass. Findings that need a decision go to the user. | User OKs the build |
EOF
d=$(grep -m1 "^description:" "$root/skills/st-full/SKILL.md")
check "rename skills/st-full/SKILL.md:3" 'log "$root/skills/st-full/SKILL.md" "(Define, Plan, Inspect, Build, Close)"; grep -qF -- "(Define, Plan, Inspect, Build, Close)" <<<"$d"'
agrow='^\| `[^`]*` \| (Opus|Sonnet|Haiku|Fable) \|'
miss=$(diff <(for d in "$root"/skills/*/; do [ -f "$d/SKILL.md" ] && basename "$d"; done | sort) \
  <(grep -E '^\| `st' "$commands" | grep -vE "$agrow" | sed 's/ | .*//' | grep -oE '`(st[a-z-]*|-[a-z]+)' | tr -d '`' | sed 's/^-/st-ponytail-/' | sort -u))
check "docs/commands.md skills" '[ -z "$miss" ]'
miss=$(diff <(for f in "$root"/agents/*.md; do
    m=$(sed -n 's/^model: //p' "$f"); echo "$(basename "$f" .md) $(echo "${m:0:1}" | tr a-z A-Z)${m:1}"
  done | sort) \
  <(grep -E "$agrow" "$commands" | sed -E 's/^\| `([^`]*)` \| ([A-Za-z]+) \|.*/\1 \2/' | sort -u))
check "docs/commands.md agents" '[ -z "$miss" ]'
check "D159 docs/commands.md names each skill folder and agent file" '[ -f "$commands" ] && (for d in "$root"/skills/*/; do [ -f "$d/SKILL.md" ] || continue; n=$(basename "$d"); grep -qF -e "\`$n\`" -e "\`$n " -- "$commands" || exit 1; done; for f in "$root"/agents/*.md; do grep -qF -- "\`$(basename "$f" .md)\`" "$commands" || exit 1; done)'
check "D159 README links docs/commands.md once and has no command table" '[ "$(grep -cF -- "](docs/commands.md)" "$readme")" = 1 ] && ! grep -qF -- "| Skill | What it does |" "$readme" && ! grep -qF -- "| Agent | Model | Job |" "$readme"'
check "D159 README first task before the requirements and the by-hand update" 'u=$(grep -nF -- "/stratum:st add a parent notice" "$readme" | head -1 | cut -d: -f1); q=$(grep -nxF -- "### Requirements" "$readme" | cut -d: -f1); h=$(grep -nF -- "claude plugin update stratum@stratum -s local" "$readme" | cut -d: -f1); [ -n "$u" ] && [ -n "$q" ] && [ -n "$h" ] && [ "$u" -lt "$q" ] && [ "$u" -lt "$h" ]'
check "D167 README requirements say Linux only" 'sed -n "/^### Requirements$/,/^#/p" "$readme" | grep -qF -- "Stratum is tested on Linux only."'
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
README st-status	docs/commands.md	missing tools, duplicate installs, days since the last upstream sync, model overrides
README st-init	readme	asks for the commit setting, the git rules and any model overrides
README st-init	readme	writes the `AGENTS.md` and `CLAUDE.md` pointers
README python3	readme	git guard, model overrides hook, phase hook, statusline, handoff facts
EOF
check "statusline test passes under LC_ALL=C" 'out=$(LC_ALL=C bash "$root/tests/test_statusline.sh" 2>&1); [ $? = 0 ] && ! grep -qv "^ok" <<<"$out"'
phrases <<'EOF'
lessons st-close target	agents/st-close.md	the reason for that target
lessons st-close target	agents/st-close.md	of the app is opened
lessons st-close write	skills/st-close/SKILL.md	to the target file yourself
lessons st-close write	skills/st-close/SKILL.md	`@ORDINANCE.md`
lessons st-fast	skills/st-fast/SKILL.md	a kept lesson went to
lessons st-close no app	agents/st-close.md	changed file is under `apps/`,
lessons st-close missing	skills/st-close/SKILL.md	create it with that one
lessons st-close missing	skills/st-close/SKILL.md	user the line `@.stratum/<app>-constitution.md`
lessons st-close missing	skills/st-close/SKILL.md	do not write the rule
lessons st-fast skip	skills/st-fast/SKILL.md	added no `.gitignore` line
lessons st-fast skip	skills/st-fast/SKILL.md	kept no lesson and
split st-constitution	skills/st-constitution/SKILL.md	| `apps/<app>/ORDINANCE.md`
split st-constitution	skills/st-constitution/SKILL.md	of the app is opened
split st-init	skills/st-init/SKILL.md	| `apps/<app>/ORDINANCE.md`
split st-init	skills/st-init/SKILL.md	of the app is opened
lessons design	DESIGN.md	each with a target file and the reason
EOF
check "no docs/lessons.md" '! grep -rqF -- "docs/lessons.md" "$root/agents" "$root/skills" "$root/DESIGN.md" "$root/README.md"'

phrases <<'EOF'
lessons holding st-close	agents/st-close.md	lessons to `<project>/.stratum/lessons.md`
lessons holding st-close	agents/st-close.md	you may write `.stratum/lessons.md`
lessons holding empty	skills/st-close/SKILL.md	Remove a dropped lesson from
lessons holding empty	skills/st-close/SKILL.md	`.stratum/lessons.md` at once,
lessons holding empty	skills/st-close/SKILL.md	kept lesson once its rule
lessons holding empty	skills/st-close/SKILL.md	has `.stratum/lessons.md`
lessons holding st-init	scripts/st-update.sh	".stratum/lessons.md"
lessons holding design	DESIGN.md	`.stratum/lessons.md` (not tracked by git)
ordinance read	agents/st-plan.md	`<project>/apps/<app>/ORDINANCE.md` for each app
ordinance read	agents/st-inspect.md	`<project>/apps/<app>/ORDINANCE.md` for each app
ordinance rule	agents/st-inspect.md	constitution or app ordinance rule
ordinance rule	agents/st-plan.md	constitution and the app ordinances
EOF
check "no report-only lessons" '! grep -qF -- "Write no lessons file" "$root/agents/st-close.md"'

phrases <<'EOF'
H1 st-close constitution	agents/st-close.md	constitution.md`, if present
H2 st-close never	agents/st-close.md	Edit product code, tests,
H2 st-close skill phase	skills/st-close/SKILL.md	After the commit
H2 readme phase	readme	the `st-close` skill (Full Close) and the `st-fast` skill set `phase` to `done` after their last commit
H2 design phase	DESIGN.md	The `st-close` skill (Full Close) and the `st-fast` skill set `phase` to `done` after their last commit.
EOF
check "H2 st-close never items" '(f=$root/agents/st-close.md; for i in "\`.stratum/constitution.md\`" "\`.stratum/\` state" "plugin files"; do log "$f" "$i" item; grep -F -- "Edit product code, tests," "$f" | grep -qF -- "$i" || exit 1; done)'
check "H2 st-close agent writes no phase" '! grep -qF -- "set \`phase\` to \`done\`" "$root/agents/st-close.md"'

phrases <<'EOF'
#83 FR-005 plan read	agents/st-plan.md	`<project>/specs/programs/<name>/decisions.md`, when `<feature>/spec.md` has
#83 FR-005 plan read	agents/st-plan.md	starts with `Program: `;
#83 FR-005 plan read	agents/st-plan.md	read no program file and
#83 FR-005 plan read	agents/st-plan.md	say so.
#83 FR-005 plan read	agents/st-plan.md	never from `.stratum/state.json`.
#83 FR-005 plan read	agents/st-plan.md	With no such line, read
#83 FR-005 plan read	agents/st-plan.md	no program file.
#83 FR-005 plan read	agents/st-plan.md	`<name>` is not lower-case
#83 FR-005 inspect read	agents/st-inspect.md	`<project>/specs/programs/<name>/decisions.md`, when `<feature>/spec.md` has
#83 FR-005 inspect read	agents/st-inspect.md	starts with `Program: `;
#83 FR-005 inspect read	agents/st-inspect.md	read no program file and
#83 FR-005 inspect read	agents/st-inspect.md	say so.
#83 FR-005 inspect read	agents/st-inspect.md	never from `.stratum/state.json`.
#83 FR-005 inspect read	agents/st-inspect.md	With no such line, read
#83 FR-005 inspect read	agents/st-inspect.md	no program file.
#83 FR-005 inspect read	agents/st-inspect.md	`<name>` is not lower-case
#83 FR-010 plan cites	agents/st-plan.md	Program decisions followed: <P codes>
#83 FR-010 plan cites	agents/st-plan.md	follow `P<n>`, not its text.
#83 FR-010 plan cites	agents/st-plan.md	follow each live `P`
#83 FR-010 plan cites	agents/st-plan.md	Only for a feature
#83 FR-011 inspect flags	agents/st-inspect.md	goes against a live `P`
#83 FR-011 inspect flags	agents/st-inspect.md	never against its old text.
#83 FR-011 inspect flags	agents/st-inspect.md	it does not stop
#83 FR-011 inspect flags	agents/st-inspect.md	Each such finding needs
#83 FR-013 close heading	agents/st-close.md	### 5. Program report
#83 FR-006 close no line	agents/st-close.md	Only when the orchestrator tells
#83 FR-006 close no line	agents/st-close.md	never from `.stratum/state.json`.
#83 FR-006 close no line	agents/st-close.md	write no report and read
#83 FR-006 close no line	agents/st-close.md	no file in `specs/programs/`.
#83 FR-006 close no line	agents/st-close.md	With no such instruction
#83 FR-006 close no line	agents/st-close.md	or no such line,
#83 FR-013 close missing	agents/st-close.md	If `<name>` is not lower-case
#83 FR-013 close missing	agents/st-close.md	read no file in `specs/programs/`,
#83 FR-013 close missing	agents/st-close.md	write no report file, and
#83 FR-013 close missing	agents/st-close.md	say in your report that
#83 FR-013 close missing	agents/st-close.md	is not in that form,
#83 FR-013 close no folder	agents/st-close.md	`<project>/specs/programs/<name>/` is missing,
#83 FR-013 close no folder	agents/st-close.md	and write no report file.
#83 FR-018 close own report	agents/st-close.md	as a whole new file,
#83 FR-018 close own report	agents/st-close.md	Change no other file in
#83 FR-013 close parts	agents/st-close.md	Its parts, in this order:
#83 FR-014 close IDs	agents/st-close.md	one line `- <NNN>-F<n>: <item>`,
#83 FR-014 close IDs	agents/st-close.md	counted from 1 in
#83 FR-014 close IDs	agents/st-close.md	Each forward item is
#83 FR-018 close keep IDs	agents/st-close.md	a rerun, keep the ID
#83 FR-018 close keep IDs	agents/st-close.md	of each item that
#83 FR-015 close closed items	agents/st-close.md	add `## Closed forward items`
#83 FR-015 close closed items	agents/st-close.md	ID no report lists
#83 FR-015 close closed items	agents/st-close.md	right after `## Forward items`,
#83 FR-013 close release	agents/st-close.md	state of the feature's branch
#83 FR-013 close report	agents/st-close.md	Program report: its path,
#83 FR-013 skill passes	skills/st-close/SKILL.md	write the program report.
#83 FR-013 skill verify	skills/st-close/SKILL.md	the five parts in order,
#83 FR-013 skill none	skills/st-close/SKILL.md	If st-close reports `none`
#83 FR-001 skill commit	skills/st-close/SKILL.md	the commit also has
#83 close drift no programs	agents/st-close.md	change a file in `specs/programs/`
#83 close drift no programs	agents/st-close.md	Never change
#83 close drift no programs	agents/st-close.md	only step 5 writes there.
#83 fast skill drift no programs	skills/st-fast/SKILL.md	never lists or changes
#83 fast agent no programs	agents/st-fast.md	`specs/programs/` in the change plan.
EOF
check "#83 FR-018 close own report items" '(f=$root/agents/st-close.md; i="\`specs/programs/\`."; log "$f" "$i" item; grep -F -- "Change no other file in" "$f" | grep -qF -- "$i")'
check "#83 FR-013 close parts items" '(f=$root/agents/st-close.md; l=$(grep -F -- "Its parts, in this order:" "$f"); for i in "\`## What was built\`" "\`## Known differences from the plan\`" "\`## Risks left\`" "\`## Forward items\`" "\`## Release status\`"; do log "$f" "$i" item; case $l in *"$i"*) l=${l#*"$i"} ;; *) exit 1 ;; esac; done)'
check "#83 fast writes no report" '! grep -qF -- "write the program report" "$root/skills/st-fast/SKILL.md"'
check "#139 FR-002 README four gates" 'has "$readme" "five phases and four gates" && ! grep -qF -- "three gates" "$readme" "$commands"'
check "#139 FR-002 README gate column" 'has "$readme" "| You agree the spec |" && has "$readme" "| You answer its open decisions |" && has "$readme" "| You OK the build |" && has "$readme" "| Push only when you say"'
check "#139 FR-002 atlas gates" '(for p in "five phases and four gates" "gate: you agree the spec" "gate: you answer each open decision" "gate: OK to build" "gate: push"; do has "$root/docs/harness/atlas/data.mjs" "$p" || exit 1; done)'
check "#139 FR-002 st-status gates" '(s=$(sed -n "/^2\. /,/^3\. /p" "$root/skills/st-status/SKILL.md" | tr -s " \n" "  "); for p in "you agree the spec" "you answer its open decisions" "you OK the build" "push on your word"; do case $s in *"$p"*) ;; *) exit 1 ;; esac; done)'
check "#139 FR-006 README test scope" 'grep -F -- "**Test scope:**" "$readme" | grep -qF -- "CI is the check"'

exit $fail
