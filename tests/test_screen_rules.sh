#!/usr/bin/env bash
# shellcheck disable=SC2088
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
dl11='A task marked `[screen: <mode>]` goes to `/stratum:st-design` (Skill tool) in that mode, not to `st-build`. Go on with the other tasks while the screen waits, and show the screen'\''s report with the story review.'
dl12='If the Design lane cannot start (its tool check fails, or no dev server answers), pause only that task. Tell the user what is missing in short, simple words, and go on with the other tasks. On the user'\''s "go", run the screen again from `/stratum:st-design` step 1.'
dl13='Never move a `[screen]` task to `st-build` and its screen skills without telling the user.'
dl14='If `/stratum:st-design` ends with no report, the screen task stays open: tell the user.'
dl15='User stories that tasks.md says share no files run at the same time.'
dl16='and merge it into the feature branch yourself.'
dl17='5. Screen tasks: before you build, load the screen skills for the task'\''s files with the Skill tool, with the task text as the input, and follow the project'\''s `DESIGN.md` if one exists.'
ui1='- A task with any `.dart` file: load only `st-ui-ux`.'
ui2='- A task with no `.dart` file: load `st-emil-design-eng` and `st-break-ui`. When the task picks a UI library, read `<plugin root>/skills/st-pick-ui-library/SKILL.md` with the Read tool: its frontmatter blocks the Skill tool. When the `package.json` nearest to the task'\''s files has `expo` in `dependencies` or `devDependencies`, also load `st-animate-expo`.'
ui3='- Use these skills as build rules for the task'\''s files. Add no toggle, fixture or package the task does not name, and do not wait for the user: fix each break in the task'\''s files, and list the rest as findings.'
ui4='- Web screen files (they render HTML in a browser): also load `st-mobile-native`, and build to four checks: text contrast at least 4.5:1, a name or label on every control, a visible keyboard focus, and the right HTML element for each control.'
ui5='load `st-ui-ux` (Skill tool) before you build'
ui6a='- `.dart` files: load `st-ui-ux`.'
ui6b='- Other files: load'
merge='merge it into `main`'
v7a='| `skills/st-ui-ux` | `licenses/ui-ux-pro-max.MIT.txt` |'
v8='Load it only when a Stratum agent step says to or the user names it.'
v8a="description: $v8 "
n1='| emilkowalski/skills (emil-design-eng, mobile-native, break-ui, pick-ui-library, animate-expo) | Copyright (c) 2026 Emil Kowalski | MIT | `skills/st-emil-design-eng`, `skills/st-mobile-native`, `skills/st-break-ui`, `skills/st-pick-ui-library`, `skills/st-animate-expo` | `licenses/emilkowalski-skills.MIT.txt` |'
n2='- **emilkowalski/skills:** upstream `skills/<name>` is `skills/st-<name>` here. The `name:` line of each `SKILL.md` changes to `st-<name>`, and the `description:` of every fork except `st-pick-ui-library` starts with "Load it only when a Stratum agent step says to or the user names it." The rest of the text is unchanged.'
r2='| `st-ui-ux`, `st-impeccable`, `st-hallmark` | Design build rules for Flutter, design review, new-look engine. `st-ui-ux` is deprecated: `st-build` loads it only for Flutter screen tasks. |'
r3='If ponytail, impeccable, ui-ux-pro-max, graphify'\''s skill, grilling, hallmark, or emilkowalski/skills are also installed globally,'
r4='Weather, hallmark, emilkowalski/skills, the theme colors of claude-powerline, and a page built from the system-atlas'
planned='a replacement is planned'
g1='Flutter (`.dart`) screen tasks still load `st-ui-ux`'
g2='  `st-impeccable`, `st-ui-ux`, `st-graphify`, `st-hallmark`, the five `emilkowalski/skills` forks, ponytail'\''s skills).'
g3='| emil-design-eng, mobile-native, break-ui, pick-ui-library, animate-expo | emilkowalski/skills | MIT |'
s1='~/.claude/skills/{grill-me,grilling,impeccable,graphify,ui-ux-pro-max,hallmark,emil-design-eng,mobile-native,break-ui,pick-ui-library,animate-expo}'
s2='plugin and the `emil@emilkowalski` plugin in `~/.claude/settings.json` `enabledPlugins`'
s3='`ponytail@ponytail`, `emil@emilkowalski` or token-weather plugin'
p1='  MUST stay with `st-build` and the screen skills of `agents/st-build.md` step 5 (#120), and'
p2='  `st-build` and its screen skills without telling the user (D5).'
p3a='   the st-build agent'\''s step 5 screen skills builds it, reading the project'\''s `DESIGN.md` if one exists.'
p3b='   and on "go" the screen runs again; Build never changes to `st-build` and its screen skills without telling the user.'
p4='`st-ui-ux`'
u1='Deprecated: kept only for Flutter (.dart) screen tasks in the st-build agent'\''s step 5.'
u2='this skill is dated and a replacement is planned'
fork_lock() {
python3 -I - "$root/vendor.lock" <<'PY'
import json, sys
h = json.load(open(sys.argv[1])).get("emilkowalski-skills", {})
sys.exit(not (h.get("repo") == "emilkowalski/skills" and h.get("ref") == "main" and h.get("commit") == "cdc447ac47ade70daa931b5134a56f9ba0b26e95" and h.get("license") == "MIT" and h.get("path") == ["skills/emil-design-eng", "skills/mobile-native", "skills/break-ui", "skills/pick-ui-library", "skills/animate-expo"]))
PY
}
ui_key() {
python3 -I -c 'import json, sys; sys.exit("ui-ux-pro-max" not in json.load(open(sys.argv[1])))' "$root/vendor.lock"
}
check "DL11 skills/st-build/SKILL.md" 'grep -qF "$dl11" "$root/skills/st-build/SKILL.md"'
check "DL12 skills/st-build/SKILL.md" 'grep -qF "$dl12" "$root/skills/st-build/SKILL.md"'
check "DL13 skills/st-build/SKILL.md" 'grep -qF "$dl13" "$root/skills/st-build/SKILL.md"'
check "DL14 skills/st-build/SKILL.md" 'grep -qF "$dl14" "$root/skills/st-build/SKILL.md"'
check "DL15 skills/st-build/SKILL.md" 'grep -qF "$dl15" "$root/skills/st-build/SKILL.md"'
check "DL16 skills/st-build/SKILL.md" 'grep -qF "$dl16" "$root/skills/st-build/SKILL.md"'
check "DL17 agents/st-build.md" 'grep -qF "$dl17" "$root/agents/st-build.md"'
check "UI1 agents/st-build.md" 'grep -qF -- "$ui1" "$root/agents/st-build.md"'
check "UI2 agents/st-build.md" 'grep -qF -- "$ui2" "$root/agents/st-build.md"'
check "UI3 agents/st-build.md" 'grep -qF -- "$ui3" "$root/agents/st-build.md"'
check "UI4 agents/st-build.md" 'grep -qF -- "$ui4" "$root/agents/st-build.md"'
check "UI5 agents/st-build.md" '[ -f "$root/agents/st-build.md" ] && ! grep -qF -- "$ui5" "$root/agents/st-build.md"'
check "UI6 agents/st-build.md" '[ -f "$root/agents/st-build.md" ] && ! grep -qF -e "$ui6a" -e "$ui6b" "$root/agents/st-build.md"'
check "design brief gone: agents/st-build.md" '[ -f "$root/agents/st-build.md" ] && ! grep -qF "design brief" "$root/agents/st-build.md"'
check "merge into main gone: skills/st-build/SKILL.md" '[ -f "$root/skills/st-build/SKILL.md" ] && ! grep -qF "$merge" "$root/skills/st-build/SKILL.md"'
for s in emil-design-eng mobile-native break-ui pick-ui-library animate-expo; do
  check "V1 skills/st-$s/SKILL.md" '[ -f "$root/skills/st-$s/SKILL.md" ] && [ "$(sed -n 2p "$root/skills/st-$s/SKILL.md")" = "name: st-$s" ]'
done
check "V2 skills/st-break-ui/CATALOG.md" '[ -f "$root/skills/st-break-ui/CATALOG.md" ]'
check "V2 skills/st-animate-expo/RECIPES.md" '[ -f "$root/skills/st-animate-expo/RECIPES.md" ]'
check "V3 skills/st-pick-ui-library/SKILL.md" '[ -f "$root/skills/st-pick-ui-library/SKILL.md" ] && grep -qxF -- "disable-model-invocation: true" "$root/skills/st-pick-ui-library/SKILL.md"'
check "V4 vendor.lock" 'fork_lock'
check "V5 licenses/emilkowalski-skills.MIT.txt" '[ -f "$root/licenses/emilkowalski-skills.MIT.txt" ] && [ "$(sed -n 1p "$root/licenses/emilkowalski-skills.MIT.txt")" = "MIT License" ] && grep -qxF -- "Copyright (c) 2026 Emil Kowalski" "$root/licenses/emilkowalski-skills.MIT.txt"'
check "N1 THIRD_PARTY_NOTICES.md" 'grep -qF -- "$n1" "$root/THIRD_PARTY_NOTICES.md"'
check "N2 THIRD_PARTY_NOTICES.md" 'grep -qF -- "$n2" "$root/THIRD_PARTY_NOTICES.md"'
check "V7 skills/st-ui-ux/SKILL.md" '[ -f "$root/skills/st-ui-ux/SKILL.md" ]'
check "V7 vendor.lock ui-ux-pro-max" 'ui_key'
check "V7 licenses/ui-ux-pro-max.MIT.txt" '[ -f "$root/licenses/ui-ux-pro-max.MIT.txt" ]'
check "V7a THIRD_PARTY_NOTICES.md" 'grep -qF -- "$v7a" "$root/THIRD_PARTY_NOTICES.md"'
for s in emil-design-eng mobile-native break-ui animate-expo; do
  check "V8 skills/st-$s/SKILL.md" '[ -f "$root/skills/st-$s/SKILL.md" ] && case "$(sed -n 3p "$root/skills/st-$s/SKILL.md")" in "$v8a"*) ;; *) false ;; esac'
done
check "V8 skills/st-pick-ui-library/SKILL.md" '[ -f "$root/skills/st-pick-ui-library/SKILL.md" ] && ! sed -n 3p "$root/skills/st-pick-ui-library/SKILL.md" | grep -qF -- "$v8"'
check "R2 README.md" 'grep -qF -- "$r2" "$root/README.md"'
check "R3 README.md" 'grep -qF -- "$r3" "$root/README.md"'
check "R4 README.md" 'grep -qF -- "$r4" "$root/README.md"'
check "R5 README.md" '[ -f "$root/README.md" ] && ! grep -qF -- "$planned" "$root/README.md"'
check "G1 DESIGN.md" 'grep -qF -- "$g1" "$root/DESIGN.md"'
check "G2 DESIGN.md" 'grep -qF -- "$g2" "$root/DESIGN.md"'
check "G3 DESIGN.md" 'grep -qF -- "$g3" "$root/DESIGN.md"'
check "G4 DESIGN.md" '[ -f "$root/DESIGN.md" ] && ! grep -qF -- "$planned" "$root/DESIGN.md"'
check "S1 skills/st-status/SKILL.md" 'grep -qF -- "$s1" "$root/skills/st-status/SKILL.md"'
check "S2 skills/st-status/SKILL.md" 'grep -qF -- "$s2" "$root/skills/st-status/SKILL.md"'
check "S3 skills/st-status/SKILL.md" 'grep -qF -- "$s3" "$root/skills/st-status/SKILL.md"'
check "P1 specs/010-workflow-overhaul/spec.md" 'grep -qF -- "$p1" "$root/specs/010-workflow-overhaul/spec.md"'
check "P2 specs/010-workflow-overhaul/spec.md" 'grep -qF -- "$p2" "$root/specs/010-workflow-overhaul/spec.md"'
check "P3a specs/010-workflow-overhaul/spec.md" 'grep -qF -- "$p3a" "$root/specs/010-workflow-overhaul/spec.md"'
check "P3b specs/010-workflow-overhaul/spec.md" 'grep -qF -- "$p3b" "$root/specs/010-workflow-overhaul/spec.md"'
check "P4 specs/010-workflow-overhaul/spec.md" '[ -f "$root/specs/010-workflow-overhaul/spec.md" ] && ! grep -qF -- "$p4" "$root/specs/010-workflow-overhaul/spec.md"'
check "U1 skills/st-ui-ux/SKILL.md" 'grep -qF -- "$u1" "$root/skills/st-ui-ux/SKILL.md"'
check "U2 skills/st-ui-ux/SKILL.md" '[ -f "$root/skills/st-ui-ux/SKILL.md" ] && ! grep -qF -- "$u2" "$root/skills/st-ui-ux/SKILL.md"'
exit $fail
