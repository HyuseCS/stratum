#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

tpl="$root/templates/models.json"
init="$root/skills/st-init/SKILL.md"
want='{"st-build": {"model": "opus", "effort": "high"}, "st-debug": {"model": "opus", "effort": "high"}, "st-quick": {"model": "opus", "effort": "high"}, "st-plan": {"model": "opus", "effort": "high"}, "st-fast": {"model": "opus", "effort": "high"}, "st-close": {"model": "haiku", "effort": "xhigh"}, "st-git": {"model": "haiku", "effort": "xhigh"}, "st-test": {"model": "haiku", "effort": "xhigh"}}'
same() { python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1])) != json.loads(sys.argv[2]))' "$1" "$2"; }

check "template equals expected" 'same "$tpl" "$want"'

mkdir -p "$tmp/proj/.stratum"
cp "$tpl" "$tmp/proj/.stratum/models.json" 2>/dev/null
hook() { printf '{"cwd": "%s", "tool_name": "Agent", "tool_input": {"subagent_type": "stratum:%s", "prompt": "p", "description": "d"}}' "$tmp/proj" "$1" | python3 "$root/hooks/st-models.py"; }
git_out=$(hook st-git); quick_out=$(hook st-quick)
check "hook st-git haiku xhigh" 'grep -q "\"model\": \"haiku\"" <<<"$git_out" && grep -q "\"effort\": \"xhigh\"" <<<"$git_out" && ! grep -q deny <<<"$git_out"'
check "hook st-quick opus high" 'grep -q "\"model\": \"opus\"" <<<"$quick_out" && grep -q "\"effort\": \"high\"" <<<"$quick_out" && ! grep -q deny <<<"$quick_out"'

check "st-init step 2 names st-update.sh items" 'log "$init" "st-update.sh items"; sed -n "/^2\. /,/^3\. /p" "$init" | grep -qF "st-update.sh items"'
check "st-update items prints the models.json ignore row" 'bash "$root/scripts/st-update.sh" items | grep -qP "^ignore\t\.stratum/models\.json\t"'
check "st-init names the template" 'has "$init" "templates/models.json"'
check "st-init step 4 asks the question" 'log "$init" "effort for any agent?"; sed -n "/^4\. /,/^5\. /p" "$init" | grep -qF "effort for any agent?"'
check "st-init step 4 skips an existing file" 'log "$init" "this step and change nothing."; sed -n "/^4\. /,/^5\. /p" "$init" | grep -qF "this step and change nothing."'
check "st-init step 4 no writes no file" 'log "$init" "No: write no \`.stratum/models.json\`"; sed -n "/^4\. /,/^5\. /p" "$init" | grep -qF "No: write no \`.stratum/models.json\`"'
check "st-init step 4 no copy gone" '! sed -n "/^4\. /,/^5\. /p" "$init" | grep -qF "No: copy"'
check "st-init step 4 yes writes the file" 'log "$init" "write the result to"; sed -n "/^4\. /,/^5\. /p" "$init" | grep -qF "write the result to"'
check "docs/commands.md agent table matches agent files" '(for f in "$root"/agents/*.md; do n=$(basename "$f" .md); m=$(sed -n "s/^model: //p" "$f" | head -1); grep -qF "| \`$n\` | ${m^} |" "$root/docs/commands.md" || exit 1; done)'
check "st-init keeps st-status steps 4 and 5" 'has "$init" "/stratum:st-status\` steps 4 and 5"'
check ".gitignore ignores models.json" 'grep -qx ".stratum/models.json" "$root/.gitignore"'

if [ -e "$root/.stratum/models.json" ]; then
  check "repo models.json passes the hook" 'out=$(cd "$root" && echo "{\"tool_input\":{\"subagent_type\":\"stratum:st-inspect\"}}" | python3 "$root/hooks/st-models.py") && ! grep -q deny <<<"$out" && ! grep -q systemMessage <<<"$out"'
else
  echo "skip repo .stratum/models.json absent"
fi

sm="$root/skills/st-model/SKILL.md"
check "st-model skill exists" '[ -f "$sm" ]'
check "st-model frontmatter name" 'sed -n "1,/^---\$/p;" "$sm" | grep -qx "name: st-model"'
check "st-model description names models.json" 'log "$sm" ".stratum/models.json"; grep -m1 "^description:" "$sm" | grep -qF ".stratum/models.json"'
check "st-model description has examples" 'log "$sm" "make st-close use opus"; log "$sm" "put st-test on high effort"; log "$sm" "st-close back on its default"; d=$(grep -m1 "^description:" "$sm"); grep -qF "make st-close use opus" <<<"$d" && grep -qF "put st-test on high effort" <<<"$d" && grep -qF "st-close back on its default" <<<"$d"'
check "st-model description names model and effort" 'log "$sm" model; log "$sm" effort; d=$(grep -m1 "^description:" "$sm"); grep -qw model <<<"$d" && grep -qw effort <<<"$d"'
check "st-model names every agent" '(for a in $(ls "$root/agents" | sed "s/\.md$//"); do has "$sm" "\`$a\`" || exit 1; done)'
check "st-model Agents line names st-worker" 'log "$sm" "\`st-worker\`"; grep -A1 "^Agents:" "$sm" | grep -qF "\`st-worker\`"'
check "st-model names default forms" 'has "$sm" "\`model default\` | remove \`model\`" && has "$sm" "\`effort default\` | remove \`effort\`" && log "$sm" "remove the whole entry" && log "$sm" "\`default\`" && grep -F "remove the whole entry" "$sm" | grep -qF "\`default\`"'
check "st-model runs the hook" 'has "$sm" "hooks/st-models.py"'
check "st-model uses template" 'has "$sm" "templates/models.json"'
check "st-model adds gitignore line" 'has "$sm" ".gitignore"'
check "st-model applies on next start" 'has "$sm" "next start. A worker"'

ss="$root/skills/st-status/SKILL.md"
check "st-status step 4 is Tools" 'log "$ss" "4. **Tools:**"; grep -q "^4\. \*\*Tools:\*\*" "$ss"'
check "st-status has step 7" 'grep -q "^7\. " "$ss"'
check "st-status runs the hook" 'has "$ss" "hooks/st-models.py"'
check "st-status step 7 names models.json" 'log "$ss" ".stratum/models.json"; sed -n "/^7\. /,\$p" "$ss" | grep -qF ".stratum/models.json"'
check "st-model step 6 shows a warning" 'log "$sm" "a \`systemMessage\` warning, show it"; sed -n "/^6\. /,/^## /p" "$sm" | grep -qF "a \`systemMessage\` warning, show it"'
check "st-status step 7 own entry only" 'log "$ss" "stops only its own agent'\''s"; sed -n "/^7\. /,\$p" "$ss" | grep -qF "stops only its own agent'\''s"'
check "st-status step 7 old line gone" '! sed -n "/^7\. /,\$p" "$ss" | grep -qF "Stratum agents will not start until it is fixed."'

exit $fail
