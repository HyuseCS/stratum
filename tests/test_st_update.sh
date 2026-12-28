#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/scripts/st-update.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)
fail=0
check() { local n=$1; shift; if "$@"; then echo "ok   $n"; else echo "FAIL $n"; fail=1; fi; }
exits() { [ "$rc" = "$1" ] && "${@:2}"; }

unset "${!GIT_@}" "${!CLAUDE_PLUGIN_OPTION_@}"
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" GIT_CONFIG_GLOBAL="$tmp/gitconfig" GIT_CONFIG_SYSTEM="$tmp/gitsystem"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export CLAUDE_CONFIG_DIR="$tmp/cfg" CLAUDE_PROJECT_DIR="$tmp/proj" PATH="$tmp/bin:$PATH"

mkdir -p "$tmp/home" "$tmp/bin" "$tmp/cfg/plugins" "$tmp/mkt/.claude-plugin" "$tmp/mkt/agents" "$tmp/mkt/skills/st-init" "$tmp/mkt/skills/st-design" "$tmp/proj/.stratum" "$tmp/proj/.claude" "$tmp/proj/apps/a" "$tmp/user-home" "$tmp/plain"
for v in 0.1.22 0.7.0; do
  mkdir -p "$tmp/cfg/plugins/cache/stratum/stratum/$v/statusline"
  touch "$tmp/cfg/plugins/cache/stratum/stratum/$v/statusline/st-statusline.sh"
done

cat > "$tmp/bin/claude" <<EOF
#!/usr/bin/env bash
echo "\$(pwd -P) \$*" >> "$tmp/claude.log"
[ "\$1 \$2 \$3" = "plugin update --json" ] || exit 9
scope=\$5
if [ -n "\${STUB_FAIL:-}" ]; then
  echo '{"command":"update","outcome":"failed","message":"stub refused the update","failureCode":"not_found"}'
  exit 1
fi
target=\$(pwd -P)
[ -n "\${STUB_OTHER:-}" ] && target="$tmp/other-x"
[ -n "\${STUB_NOMOVE:-}" ] || python3 -I - "$tmp/cfg/plugins/installed_plugins.json" "\$target" "\$scope" "$tmp/cfg/plugins/cache/stratum/stratum/0.7.0" <<'PY' || { echo '{"command":"update","outcome":"failed","message":"no record for this folder","failureCode":"not_found"}'; exit 1; }
import datetime, json, sys
path, target, scope, cache = sys.argv[1:]
doc = json.load(open(path))
hit = [r for r in doc["plugins"]["stratum@stratum"] if r["projectPath"] == target and r["scope"] == scope]
if not hit:
    sys.exit(1)
for rec in hit:
    rec.update(version="0.7.0", installPath=cache, lastUpdated=datetime.datetime.now(datetime.timezone.utc).isoformat())
with open(path, "w") as f:
    json.dump(doc, f, indent=2)
PY
printf '{"command":"update","outcome":"ok","scope":"%s","message":"Updated stratum@stratum","updateOutcome":"updated","oldVersion":"0.1.22","newVersion":"0.7.0"}\n' "\$scope"
EOF
chmod +x "$tmp/bin/claude"

cat > "$tmp/mkt/.claude-plugin/plugin.json" <<'EOF'
{"name": "stratum", "version": "0.7.0", "mcpServers": {"figcraft": {"command": "bash"}}}
EOF
printf 'name: st-build\n' > "$tmp/mkt/agents/st-build.md"
printf 'name: st-init\n' > "$tmp/mkt/skills/st-init/SKILL.md"
cat > "$tmp/mkt/skills/st-design/design-tool.md" <<'EOF'
- **Tools.** mcp__plugin_stratum_figcraft__get_node mcp__plugin_stratum_figcraft__set_properties
EOF

printf '{"enabledPlugins": {"ponytail@ponytail": true}}\n' > "$tmp/cfg/settings.json"
printf '{"stratum": {"source": {"source": "directory", "path": "%s"}, "installLocation": "%s"}}\n' "$tmp/mkt" "$tmp/mkt" > "$tmp/cfg/plugins/known_marketplaces.json"
cat > "$tmp/cfg/plugins/installed_plugins.json" <<EOF
{"version": 2, "plugins": {"stratum@stratum": [
{"scope": "local", "projectPath": "$tmp/proj", "installPath": "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22", "version": "0.1.22"},
{"scope": "local", "projectPath": "$tmp/proj-wt", "installPath": "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22", "version": "0.1.22"},
{"scope": "local", "projectPath": "$tmp/proj/apps/a", "installPath": "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22", "version": "0.1.22"},
{"scope": "local", "projectPath": "$tmp/proj/apps/gone", "installPath": "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22", "version": "0.1.22"},
{"scope": "local", "projectPath": "$tmp/proj-worker-w1a", "installPath": "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22", "version": "0.1.22"},
{"scope": "local", "projectPath": "$tmp/other-x", "installPath": "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22", "version": "0.1.22"},
{"scope": "user", "projectPath": "$tmp/user-home", "installPath": "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22", "version": "0.1.22"}
]}}
EOF

git init -q -b main "$tmp/proj"
printf 'node_modules/\n' > "$tmp/proj/.gitignore"
printf '@AGENTS.md\n' > "$tmp/proj/CLAUDE.md"
printf 'Agents.\n' > "$tmp/proj/AGENTS.md"
printf '{}\n' > "$tmp/proj/.claude/settings.json"
printf '# Constitution\n' > "$tmp/proj/.stratum/constitution.md"
git -C "$tmp/proj" add -A
git -C "$tmp/proj" commit -qm init
printf '{}\n' > "$tmp/proj/.claude/settings.local.json"
printf '.stratum/handoff.md\n' >> "$tmp/proj/.git/info/exclude"
git -C "$tmp/proj" worktree add -q -b feat-wt "$tmp/proj-wt"
git -C "$tmp/proj" worktree add -q -b feat-norec "$tmp/proj-norec"
git init -q -b main "$tmp/plain"

audit() { rows=$(cd "$tmp" && bash "$script" audit "$@"); rc=$?; }
rowsof() { awk -F'\t' -v f="$1" -v k="$2" -v n="$3" '$1 == f && $2 == k && $3 == n' <<<"$rows"; }
rowsin() { awk -F'\t' -v f="$1" -v k="$2" -v n="$3" '$1 == f && $2 == k && index($3, n)' <<<"$rows"; }
state() { rowsof "$@" | cut -f4 | head -n1; }
statein() { rowsin "$@" | cut -f4 | head -n1; }
folderrows() { awk -F'\t' -v f="$1" '$1 == f' <<<"$rows"; }
kindrows() { awk -F'\t' -v f="$1" -v k="$2" '$1 == f && $2 == k' <<<"$rows"; }
listedcount() { awk -F'\t' '$2 == "install" && $4 == "listed" { n++ } END { print n + 0 }' <<<"$rows"; }
contains() { case "$1" in *"$2"*) return 0 ;; esac; return 1; }
srules() { python3 -I "$root/scripts/st-rules.py" "$@"; }
snap() {
  find "$tmp" -path '*/.git' -prune -o -type f -exec sha256sum {} + | sort
  for d in "$tmp/proj" "$tmp/proj-wt" "$tmp/proj-norec"; do git -C "$d" status --porcelain; done
}
slcmd() { printf '{"statusLine": {"type": "command", "command": "%s"}}\n' "$1" > "$tmp/proj/.claude/settings.local.json"; audit "$tmp/proj"; state "$tmp/proj" statusline statusLine; }
slraw() { printf '%s\n' "$1" > "$tmp/proj/.claude/settings.local.json"; audit "$tmp/proj"; state "$tmp/proj" statusline statusLine; }

before=$(snap)
err=$(cd "$tmp" && bash "$script" audit "$tmp/plain" 2>&1 >/dev/null); rc=$?
after=$(snap)
check "U1 exits 1" [ "$rc" = 1 ]
check "U1 st-init line on stderr" [ "$err" = "Not a Stratum project: $tmp/plain. Run /stratum:st-init there." ]
check "U1 changes nothing" exits 1 [ "$before" = "$after" ]

audit "$tmp/proj"
check "U2 audit exits 0" [ "$rc" = 0 ]
check "U2 main has an install row" [ -n "$(rowsof "$tmp/proj" install stratum@stratum)" ]
check "U2 linked worktree has an install row" [ -n "$(rowsof "$tmp/proj-wt" install stratum@stratum)" ]
check "U2 record subfolder has an install row" [ -n "$(rowsof "$tmp/proj/apps/a" install stratum@stratum)" ]
check "U2 worktree with no record is listed" [ "$(state "$tmp/proj-norec" install stratum@stratum)" = listed ]
check "U2 no-record row says no install" contains "$(rowsof "$tmp/proj-norec" install stratum@stratum)" "no install"
check "U2 gone record under a checkout" [ "$(state "$tmp/proj/apps/gone" install stratum@stratum)" = gone ]
check "U2 gone sibling of the main checkout" [ "$(state "$tmp/proj-worker-w1a" install stratum@stratum)" = gone ]
check "U2 gone folder of another project has no row" exits 0 [ -z "$(folderrows "$tmp/other-x")" ]
check "U2 user record, no-record worktree and record worktree are listed" exits 0 [ "$(listedcount)" = 3 ]

check "U3 0.1.22 record outdated" [ "$(state "$tmp/proj" install stratum@stratum)" = outdated ]
check "U3 worktree record follows an outdated main record: listed" [ "$(state "$tmp/proj-wt" install stratum@stratum)" = listed ]
check "U3 worktree row says it follows the main checkout" contains "$(rowsof "$tmp/proj-wt" install stratum@stratum)" "follows the main checkout"
check "U3 subfolder 0.1.22 record outdated" [ "$(state "$tmp/proj/apps/a" install stratum@stratum)" = outdated ]

check "U4 statusLine at an old cache path outdated" [ "$(slcmd "bash $tmp/cfg/plugins/cache/stratum/stratum/0.1.0/statusline/st-statusline.sh")" = outdated ]
check "U4 statusLine at a missing path outdated" [ "$(slcmd "bash $tmp/gone-cache/statusline/st-statusline.sh")" = outdated ]
check "U4 statusLine at the source folder outdated" [ "$(slcmd "bash $tmp/mkt/statusline/st-statusline.sh")" = outdated ]
check "U4 statusLine at the record path current" [ "$(slcmd "bash $tmp/cfg/plugins/cache/stratum/stratum/0.1.22/statusline/st-statusline.sh")" = current ]
check "U4 no statusLine is new" [ "$(slraw '{}')" = new ]
check "U4 custom statusLine is ask" [ "$(slcmd 'bash /opt/mine/statusline.sh')" = ask ]
check "U4 bad JSON is invalid" [ "$(slraw '{"statusLine": ')" = invalid ]
audit "$tmp/proj"
check "U4 bad settings.local.json gives one invalid row" [ "$(awk -F'\t' -v f="$tmp/proj" '$1 == f && $4 == "invalid" && index($5, "settings.local.json")' <<<"$rows" | wc -l)" = 1 ]

printf '{"st-gone": {"model": "haiku"}, "st-build": {"model": "opus"}}\n' > "$tmp/proj/.stratum/models.json"
cat > "$tmp/proj/.claude/settings.json" <<'EOF'
{"permissions": {"allow": ["Skill(stratum:st-gone)", "Skill(stratum:x$(touch pwned))", "Skill(stratum:../x)", "Bash(npm test:*)", "mcp__plugin_stratum_figcraft__get_node", "mcp__plugin_stratum_figcraft__gone_tool", "mcp__plugin_stratum_figcraft__*"]}}
EOF
git -C "$tmp/proj" commit -qam "fixture: settings for the U5 and U7 rows"
audit "$tmp/proj"
check "U5 audit exits 0" [ "$rc" = 0 ]
check "U5 dead model key discontinued" exits 0 [ "$(state "$tmp/proj" models-key st-gone)" = discontinued ]
check "U5 live model key current" exits 0 [ "$(state "$tmp/proj" models-key st-build)" = current ]
check "U5 dead skill allow entry discontinued" exits 0 [ "$(statein "$tmp/proj" allow 'Skill(stratum:st-gone)')" = discontinued ]
check "U5 dead FigCraft allow entry discontinued" exits 0 [ "$(statein "$tmp/proj" allow mcp__plugin_stratum_figcraft__gone_tool)" = discontinued ]
check "U5 injected allow entry invalid" exits 0 [ "$(statein "$tmp/proj" allow 'Skill(stratum:x$(touch pwned))')" = invalid ]
check "U5 skill entry with a slash invalid" exits 0 [ "$(statein "$tmp/proj" allow 'Skill(stratum:../x)')" = invalid ]
check "U5 no file pwned under the temp folder" exits 0 [ -z "$(find "$tmp" -name pwned)" ]
check "U5 user Bash rule has no row" exits 0 [ -z "$(statein "$tmp/proj" allow 'npm test')" ]
check "U5 FigCraft wildcard allow entry current" exits 0 [ "$(state "$tmp/proj" allow 'mcp__plugin_stratum_figcraft__*')" = current ]
for d in agents skills; do
  mv "$tmp/mkt/$d" "$tmp/mkt/$d.off"
  err=$(cd "$tmp" && bash "$script" audit "$tmp/proj" 2>&1 >/dev/null); rc=$?
  mv "$tmp/mkt/$d.off" "$tmp/mkt/$d"
  check "U5 missing marketplace $d/ exits 1 with one line" exits 1 [ "$err" = "Cannot read $tmp/mkt/$d in the Stratum marketplace." ]
done

printf 'auto\n' > "$tmp/proj/.stratum/commit-mode"
audit "$tmp/proj"
check "U6 commit-mode discontinued" exits 0 [ "$(state "$tmp/proj" gone-file .stratum/commit-mode)" = discontinued ]
rm -f "$tmp/proj/.stratum/commit-mode"

printf '@.stratum/constitution.md\n' > "$tmp/proj/CLAUDE.local.md"
printf '{"enabledPlugins": {"ponytail@ponytail": false}}\n' > "$tmp/proj/.claude/settings.local.json"
audit "$tmp/proj"
check "U7 audit exits 0" [ "$rc" = 0 ]
check "U7 ignored only by .git/info/exclude is current" exits 0 [ "$(state "$tmp/proj" ignore .stratum/handoff.md)" = current ]
check "U7 ignored nowhere is new" exits 0 [ "$(state "$tmp/proj" ignore .stratum/weather.json)" = new ]
check "U7 constitution named only in CLAUDE.local.md is current" exits 0 [ "$(state "$tmp/proj" pointer @.stratum/constitution.md)" = current ]
check "U7 constitution named nowhere is new" exits 0 [ "$(state "$tmp/proj-wt" pointer @.stratum/constitution.md)" = new ]
check "U7 plugin false only in settings.local.json is current" exits 0 [ "$(state "$tmp/proj" plugins-off ponytail@ponytail)" = current ]
check "U7 plugin in neither file is new" exits 0 [ "$(state "$tmp/proj-wt" plugins-off ponytail@ponytail)" = new ]
check "U7 allowed FigCraft tool is current" exits 0 [ "$(statein "$tmp/proj" figcraft get_node)" = current ]
check "U7 unallowed FigCraft tool is new" exits 0 [ "$(statein "$tmp/proj" figcraft set_properties)" = new ]
check "U7 no FigCraft row when none is allowed" exits 0 [ -z "$(kindrows "$tmp/proj-wt" figcraft)" ]
printf '{"enabledPlugins": {"ponytail@ponytail": true, "token-weather$(touch pwned)@x": true}}\n' > "$tmp/cfg/settings.json"
audit "$tmp/proj"
check "U7 unsafe plugin key is invalid" exits 0 [ "$(state "$tmp/proj" plugins-off 'token-weather$(touch pwned)@x')" = invalid ]
printf '{"enabledPlugins": {"ponytail@ponytail": true}}\n' > "$tmp/cfg/settings.json"
printf 'lessons\n' > "$tmp/proj/.stratum/lessons.md"
git -C "$tmp/proj" add -- .stratum/lessons.md
printf '.stratum/lessons.md\n' >> "$tmp/proj/.gitignore"
git -C "$tmp/proj" commit -qm "fixture: tracked lessons named in .gitignore" -- .gitignore .stratum/lessons.md
audit "$tmp/proj"
check "U7 tracked path named in .gitignore is current" exits 0 [ "$(state "$tmp/proj" ignore .stratum/lessons.md)" = current ]
out=$(bash "$script" fix "$tmp/proj" ignore .stratum/lessons.md 2>&1); rc=$?
check "U7 fix ignore on that path prints same" exits 0 contains "$out" "same .gitignore"
check "U27 ignored nowhere .stratum/worker is new" exits 0 [ "$(state "$tmp/proj" ignore .stratum/worker)" = new ]

before=$(snap)
audit "$tmp/proj"
after=$(snap)
check "U8 audit exits 0 and changes no file" exits 0 [ "$before" = "$after" ]

git init -q -b feat-x "$tmp/mkt"
git -C "$tmp/mkt" add -A
git -C "$tmp/mkt" commit -qm init
audit "$tmp/proj"
check "U20 feat-x marketplace warns naming the branch" exits 0 [ "$(state - marketplace-branch feat-x)" = warn ]
git -C "$tmp/mkt" branch -q -m main
audit "$tmp/proj"
check "U20 main has no marketplace-branch row" exits 0 [ -z "$(kindrows - marketplace-branch)" ]
rm -rf "$tmp/mkt/.git"
audit "$tmp/proj"
check "U20 plain folder has no marketplace-branch row" exits 0 [ -z "$(kindrows - marketplace-branch)" ]

check "no audit calls claude" exits 0 [ ! -e "$tmp/claude.log" ]

calls() { cat "$tmp/claude.log" 2>/dev/null | wc -l; }
calledwith() { grep -qxF -- "$1" "$tmp/claude.log" 2>/dev/null; }
run() { out=$(bash "$script" "$@" 2>&1); rc=$?; }
rec() { python3 -I -c 'import json, sys
for r in json.load(open(sys.argv[1]))["plugins"]["stratum@stratum"]:
    if r["projectPath"] == sys.argv[2] and r["scope"] == "local":
        print(r.get(sys.argv[3], ""))' "$tmp/cfg/plugins/installed_plugins.json" "$1" "$2"; }
pyq() { python3 -I -c 'import json, sys
v = eval(sys.argv[2], {"d": json.load(open(sys.argv[1]))})
print(v if isinstance(v, str) else json.dumps(v))' "$1" "$2" 2>/dev/null; }
fullrun() {
  local f k n s d
  audit "$tmp/proj"
  while IFS=$'\t' read -r f k n s d; do
    [ "$k" = install ] && [ "$s" = outdated ] && bash "$script" plugin "$f" >/dev/null 2>&1 </dev/null
  done <<< "$rows"
  audit "$tmp/proj"
  while IFS=$'\t' read -r f k n s d; do
    case "$s" in outdated|new|discontinued) ;; *) continue ;; esac
    case "$k" in
      statusline) bash "$script" fix "$f" statusline "$n" >/dev/null 2>&1 </dev/null ;;
      allow) bash "$script" fix "$f" allow "$d:$n" >/dev/null 2>&1 </dev/null ;;
      ignore|pointer|plugins-off|figcraft|file|models-key|gone-file) bash "$script" fix "$f" "$k" "$n" >/dev/null 2>&1 </dev/null ;;
    esac
  done <<< "$rows"
  audit "$tmp/proj"
}
cache7="$tmp/cfg/plugins/cache/stratum/stratum/0.7.0"

run fix "$tmp/proj" install stratum@stratum
check "U9 fix on an outdated install row exits 3, no fix for that kind" exits 3 contains "$out" "skip: install has no fix"
run plugin "$tmp/proj"
check "U9 plugin exits 0" [ "$rc" = 0 ]
check "U9 plugin prints ok, the new version and path" contains "$out" "ok 0.7.0 $cache7"
check "U9 claude runs in the folder with the record scope" calledwith "$tmp/proj plugin update --json -s local stratum@stratum"
check "U9 record version moves to 0.7.0" [ "$(rec "$tmp/proj" version)" = 0.7.0 ]
check "U9 record path moves to the 0.7.0 cache" [ "$(rec "$tmp/proj" installPath)" = "$cache7" ]
audit "$tmp/proj"
check "U9 worktree with a stale record is current once the main record is" [ "$(state "$tmp/proj-wt" install stratum@stratum)" = current ]
check "U9 the worktree record itself stays at 0.1.22" [ "$(rec "$tmp/proj-wt" version)" = 0.1.22 ]
before=$(calls); run plugin "$tmp/proj/apps/gone"
check "U9 gone record under a checkout exits 1, claude not called" exits 1 [ "$(calls)" = "$before" ]
before=$(calls); run plugin "$tmp/proj-worker-w1a"
check "U9 gone sibling exits 1, claude not called" exits 1 [ "$(calls)" = "$before" ]
before=$(calls); run plugin "$tmp/user-home"
check "U9 user record exits 1, claude not called" exits 1 [ "$(calls)" = "$before" ]
before=$(calls); run plugin "$tmp/proj-norec"
check "U9 folder with no record exits 1, claude not called" exits 1 [ "$(calls)" = "$before" ]
out=$(STUB_FAIL=1 bash "$script" plugin "$tmp/proj/apps/a" 2>&1); rc=$?
check "U9 failed CLI update exits 1 and leaves the record at 0.1.22" exits 1 [ "$(rec "$tmp/proj/apps/a" version)" = 0.1.22 ]
check "U9 failed CLI update prints the CLI message" contains "$out" "stub refused the update"
check "U9 failed CLI update prints the command" contains "$out" "Run: cd $tmp/proj/apps/a && claude plugin update stratum@stratum -s local"
out=$(STUB_NOMOVE=1 bash "$script" plugin "$tmp/proj/apps/a" 2>&1); rc=$?
check "U9 ok outcome with an unmoved record exits 1" exits 1 [ "$(rec "$tmp/proj/apps/a" version)" = 0.1.22 ]

out=$(STUB_OTHER=1 bash "$script" plugin "$tmp/proj-wt" 2>&1); rc=$?
check "U10 update of another record exits 1" [ "$rc" = 1 ]
check "U10 prints the command" contains "$out" "Run: cd $tmp/proj-wt && claude plugin update stratum@stratum -s local"

run fix "$tmp/proj/apps/a" statusline statusLine
check "U11 fix statusline before plugin exits 3 with the reason" exits 3 contains "$out" "skip: install not updated"
check "U11 fix statusline before plugin writes nothing" exits 3 [ ! -e "$tmp/proj/apps/a/.claude/settings.local.json" ]
run fix "$tmp/proj" statusline statusLine
check "U11 fix statusline after plugin exits 0" [ "$rc" = 0 ]
check "U11 statusLine points at the record's new path" [ "$(pyq "$tmp/proj/.claude/settings.local.json" 'd["statusLine"]["command"]')" = "bash $cache7/statusline/st-statusline.sh" ]
check "U11 other keys kept" exits 0 [ "$(pyq "$tmp/proj/.claude/settings.local.json" 'd["enabledPlugins"]["ponytail@ponytail"]')" = false ]
run fix "$tmp/proj-norec" statusline statusLine
check "U11 fix statusline with no settings.local.json exits 0" [ "$rc" = 0 ]
check "U11 that new file holds only statusLine" [ "$(pyq "$tmp/proj-norec/.claude/settings.local.json" 'sorted(d)')" = '["statusLine"]' ]
check "U11 its statusLine is the main record's new path" [ "$(pyq "$tmp/proj-norec/.claude/settings.local.json" 'd["statusLine"]["command"]')" = "bash $cache7/statusline/st-statusline.sh" ]
run fix "$tmp/proj-wt" statusline statusLine
check "U11 fix statusline in a worktree with a stale record exits 0" [ "$rc" = 0 ]
check "U11 its statusLine is the main record's new path, not its own" [ "$(pyq "$tmp/proj-wt/.claude/settings.local.json" 'd["statusLine"]["command"]')" = "bash $cache7/statusline/st-statusline.sh" ]

run fix "$tmp/proj" file .stratum/state.json
check "U13 fix file state.json exits 0" [ "$rc" = 0 ]
check "U13 state.json holds the st-init value" [ "$(pyq "$tmp/proj/.stratum/state.json" 'd == {"feature_directory": None, "phase": None, "lane": None}')" = true ]
check "U13 new state.json has mode 644" [ "$(stat -c %a "$tmp/proj/.stratum/state.json")" = 644 ]
run fix "$tmp/proj" file .stratum/advisor.json
check "U13 fix file advisor.json exits 3 and writes nothing" exits 3 [ ! -e "$tmp/proj/.stratum/advisor.json" ]

run fix "$tmp/proj" models-key st-gone
check "U14 fix models-key st-gone exits 0" [ "$rc" = 0 ]
check "U14 models-key keeps st-build and drops st-gone" [ "$(pyq "$tmp/proj/.stratum/models.json" 'd == {"st-build": {"model": "opus"}}')" = true ]
printf 'auto\n' > "$tmp/proj/.stratum/commit-mode"
run fix "$tmp/proj" gone-file .stratum/commit-mode
check "U14 gone-file commit-mode exits 0 and deletes it" exits 0 [ ! -e "$tmp/proj/.stratum/commit-mode" ]
printf 'lessons\n' > "$tmp/proj/.stratum/lessons.md"
run fix "$tmp/proj" gone-file .stratum/lessons.md
check "U14 gone-file lessons.md exits 3 and keeps it" exits 3 [ -e "$tmp/proj/.stratum/lessons.md" ]
mkdir "$tmp/proj/.stratum/commit-mode"
run fix "$tmp/proj" gone-file .stratum/commit-mode
check "U14 gone-file on a commit-mode folder exits 3 and keeps it" exits 3 [ -d "$tmp/proj/.stratum/commit-mode" ]
rmdir "$tmp/proj/.stratum/commit-mode"

mkdir -p "$tmp/bin18"
for b in /usr/bin/*; do [ "${b##*/}" = claude ] || ln -s "$b" "$tmp/bin18/${b##*/}"; done
out=$(PATH="$tmp/bin18" bash "$script" plugin "$tmp/proj/apps/a" 2>&1); rc=$?
check "U18 no claude on PATH: plugin exits 1" [ "$rc" = 1 ]
check "U18 no claude on PATH: plugin prints the command" contains "$out" "claude not found. Run: cd $tmp/proj/apps/a && claude plugin update stratum@stratum -s local"
out=$(PATH="$tmp/bin18" bash "$script" fix "$tmp/proj-norec" plugins-off ponytail@ponytail 2>&1); rc=$?
check "U18 no claude on PATH: fix exits 0 and changes a file" exits 0 contains "$out" "changed"
check "U18 no claude on PATH: the fix wrote the plugin key" [ "$(pyq "$tmp/proj-norec/.claude/settings.json" 'd["enabledPlugins"]["ponytail@ponytail"]')" = false ]

printf '{"permissions": {"allow": ["Skill(stratum:st-gone)", "mcp__plugin_stratum_figcraft__get_node", "mcp__plugin_stratum_figcraft__gone_tool"]}}\n' > "$tmp/proj/.claude/settings.json"
git -C "$tmp/proj" commit -qam "fixture: settings"
printf '{}\n' > "$tmp/proj/.stratum/git-guard.json"
printf '{}\n' > "$tmp/proj/.stratum/powerline.json"
printf '{}\n' > "$tmp/proj/.stratum/advisor.json"
srules add "$tmp/proj" local >/dev/null
fullrun
check "U17 audit exits 0" [ "$rc" = 0 ]
check "U17 main install is current" [ "$(state "$tmp/proj" install stratum@stratum)" = current ]
bad=$(awk -F'\t' '$4 != "current" && $4 != "gone" && $4 != "listed"' <<<"$rows")
check "U17 only current, gone and listed rows" [ -z "$bad" ]
[ -z "$bad" ] || printf '%s\n' "$bad"

noggit() { ! grep -Eq '\bgit\b.*\b(add|commit|push)\b' "$script"; }
check "U19 script has the fix subcommand" grep -q '^ *fix)' "$script"
check "U19 script runs no git add, commit or push" noggit

u3="$tmp/u3"
git init -q -b main "$u3"
mkdir -p "$u3/.stratum" "$u3/.claude"
printf 'node_modules/\nuser-line/\n' > "$u3/.gitignore"
printf '@AGENTS.md\nuser pointer\n' > "$u3/CLAUDE.md"
printf 'Agents.\n' > "$u3/AGENTS.md"
printf '{"env": {"SECRET": "hunter2"}, "enabledPlugins": {"ponytail@ponytail": true}, "permissions": {"allow": ["Skill(stratum:st-gone)", "Bash(npm test:*)", "mcp__plugin_stratum_figcraft__get_node"]}}\n' > "$u3/.claude/settings.json"
printf '# My constitution\n' > "$u3/.stratum/constitution.md"
git -C "$u3" add -A
git -C "$u3" commit -qm init
printf '{"feature_directory": "specs/x", "phase": "build", "lane": "x"}\n' > "$u3/.stratum/state.json"
printf 'my lessons\n' > "$u3/.stratum/lessons.md"
printf 'my handoff\n' > "$u3/.stratum/handoff.md"
printf '{"mode": "auto"}\n' > "$u3/.stratum/git-guard.json"
printf '{"theme": "mine"}\n' > "$u3/.stratum/powerline.json"
printf '{"enabled": true}\n' > "$u3/.stratum/advisor.json"
printf '{"st-gone": {"model": "haiku"}, "st-build": {"model": "opus"}}\n' > "$u3/.stratum/models.json"
printf 'auto\n' > "$u3/.stratum/commit-mode"
printf '{"env": {"SECRET": "hunter2"}, "statusLine": {"type": "command", "command": "bash %s/statusline/st-statusline.sh", "padding": 2, "refreshInterval": 7}}\n' "$tmp/cfg/plugins/cache/stratum/stratum/0.1.22" > "$u3/.claude/settings.local.json"
cat > "$tmp/cfg/plugins/installed_plugins.json" <<EOF
{"version": 2, "plugins": {"stratum@stratum": [
{"scope": "local", "projectPath": "$u3", "installPath": "$cache7", "version": "0.7.0"}
]}}
EOF

userfiles() { (cd "$u3/.stratum" && sha256sum constitution.md state.json lessons.md handoff.md git-guard.json powerline.json advisor.json); }
before=$(userfiles)
run fix "$u3" ignore .stratum/handoff.md
check "U12 ignore fix changes .gitignore" exits 0 contains "$out" "changed .gitignore"
run fix "$u3" pointer @.stratum/constitution.md
check "U12 pointer fix changes CLAUDE.md" exits 0 contains "$out" "changed CLAUDE.md"
run fix "$u3" plugins-off ponytail@ponytail
check "U12 plugins-off fix changes settings.json" exits 0 contains "$out" "changed .claude/settings.json"
run fix "$u3" statusline statusLine
check "U12 statusline fix changes settings.local.json" exits 0 contains "$out" "changed .claude/settings.local.json"
run fix "$u3" figcraft mcp__plugin_stratum_figcraft__set_properties
check "U12 figcraft fix changes settings.json" exits 0 contains "$out" "changed .claude/settings.json"
run fix "$u3" file .stratum/advisor.json
check "U12 file fix refuses a user file" exits 3 contains "$out" "skip:"
run fix "$u3" models-key st-gone
check "U12 models-key fix changes models.json" exits 0 contains "$out" "changed .stratum/models.json"
run fix "$u3" allow ".claude/settings.json:Skill(stratum:st-gone)"
check "U12 allow fix changes settings.json" exits 0 contains "$out" "changed .claude/settings.json"
run fix "$u3" gone-file .stratum/commit-mode
check "U12 gone-file fix removes commit-mode" exits 0 [ ! -e "$u3/.stratum/commit-mode" ]
after=$(userfiles)
check "U12 user data files byte-equal" [ "$before" = "$after" ]
check "U12 .gitignore keeps the user line" grep -qxF 'user-line/' "$u3/.gitignore"
check "U12 CLAUDE.md keeps the user line" grep -qxF 'user pointer' "$u3/CLAUDE.md"
check "U12 settings.json keeps env" [ "$(pyq "$u3/.claude/settings.json" 'd["env"] == {"SECRET": "hunter2"}')" = true ]
check "U12 settings.json keeps the user allow rule and drops the dead one" [ "$(pyq "$u3/.claude/settings.json" 'd["permissions"]["allow"] == ["Bash(npm test:*)", "mcp__plugin_stratum_figcraft__get_node", "mcp__plugin_stratum_figcraft__set_properties"]')" = true ]
check "U12 settings.json turns the plugin off" [ "$(pyq "$u3/.claude/settings.json" 'd["enabledPlugins"] == {"ponytail@ponytail": False}')" = true ]
check "U12 settings.local.json keeps env" [ "$(pyq "$u3/.claude/settings.local.json" 'd["env"] == {"SECRET": "hunter2"}')" = true ]
check "U12 statusLine moves to the record's path" [ "$(pyq "$u3/.claude/settings.local.json" 'd["statusLine"]["command"]')" = "bash $cache7/statusline/st-statusline.sh" ]
check "U12 statusLine keeps its other keys" [ "$(pyq "$u3/.claude/settings.local.json" '{k: v for k, v in d["statusLine"].items() if k != "command"} == {"type": "command", "padding": 2, "refreshInterval": 7}')" = true ]
check "U12 models-key keeps the live key" [ "$(pyq "$u3/.stratum/models.json" 'd == {"st-build": {"model": "opus"}}')" = true ]
audit "$u3"
check "U12 audit output does not show the env value" [ "$(grep -c hunter2 <<<"$rows")" = 0 ]

printf '{"statusLine": {"type": "static", "command": "bash /opt/mine/statusline.sh", "padding": 2, "refreshInterval": 7}}\n' > "$u3/.claude/settings.local.json"
slbefore=$(sha256sum "$u3/.claude/settings.local.json")
run fix "$u3" statusline statusLine
check "U16 custom statusLine is refused with exit 3" exits 3 contains "$out" "skip: not a Stratum statusline"
check "U16 refused statusLine fix writes nothing" [ "$slbefore" = "$(sha256sum "$u3/.claude/settings.local.json")" ]
run fix "$u3" statusline statusLine --force
check "U16 statusLine fix with --force exits 0 and changes it" exits 0 contains "$out" "changed .claude/settings.local.json"
check "U16 --force points statusLine at the record's path" [ "$(pyq "$u3/.claude/settings.local.json" 'd["statusLine"]["command"]')" = "bash $cache7/statusline/st-statusline.sh" ]
check "U16 --force keeps the other statusLine keys and sets type" [ "$(pyq "$u3/.claude/settings.local.json" '{k: v for k, v in d["statusLine"].items() if k != "command"} == {"type": "command", "padding": 2, "refreshInterval": 7}')" = true ]
printf '{"statusLine": "x"}\n' > "$u3/.claude/settings.local.json"
run fix "$u3" statusline statusLine --force
check "U16 --force on a statusLine that is not an object exits 0" [ "$rc" = 0 ]
check "U16 --force on a statusLine that is not an object writes type and command" [ "$(pyq "$u3/.claude/settings.local.json" 'd["statusLine"] == {"type": "command", "command": "bash '"$cache7"'/statusline/st-statusline.sh"}')" = true ]

git -C "$u3" worktree add -q -b feat-dirty "$tmp/u3-dirty"
printf 'user edit\n' >> "$tmp/u3-dirty/CLAUDE.md"
git -C "$u3" worktree add -q --detach "$tmp/u3-det"
dirtysum=$(sha256sum "$tmp/u3-dirty/CLAUDE.md")
audit "$u3"
check "U15 audit exits 0" [ "$rc" = 0 ]
check "U15 non-current CLAUDE.md row in the dirty worktree is skip" [ "$(state "$tmp/u3-dirty" pointer @.stratum/constitution.md)" = skip ]
check "U15 skip row names CLAUDE.md as uncommitted" [ "$(rowsof "$tmp/u3-dirty" pointer @.stratum/constitution.md | cut -f5)" = "CLAUDE.md has uncommitted changes" ]
check "U15 current CLAUDE.md row in the dirty worktree stays current" [ "$(state "$tmp/u3-dirty" pointer @AGENTS.md)" = current ]
check "U15 other rows of the dirty worktree are not skip" [ -z "$(awk -F'\t' -v f="$tmp/u3-dirty" '$1 == f && $4 == "skip" && $2 != "pointer"' <<<"$rows")" ]
check "U15 dirty CLAUDE.md is byte-equal after audit" [ "$dirtysum" = "$(sha256sum "$tmp/u3-dirty/CLAUDE.md")" ]
check "U15 detached worktree has committed-file rows" [ -n "$(awk -F'\t' -v f="$tmp/u3-det" '$1 == f && $2 == "ignore"' <<<"$rows")" ]
check "U15 non-current committed-file rows of the detached worktree are skip with the detached reason" [ -z "$(awk -F'\t' -v f="$tmp/u3-det" '$1 == f && ($2 == "ignore" || $2 == "pointer" || $2 == "plugins-off" || $2 == "figcraft" || $2 == "allow") && $4 != "current" && ($4 != "skip" || $5 != "detached HEAD, no branch to commit on")' <<<"$rows")" ]
check "U15 detached worktree has a non-current committed-file row" [ -n "$(awk -F'\t' -v f="$tmp/u3-det" '$1 == f && $2 == "pointer" && $4 == "skip"' <<<"$rows")" ]
check "U15 current CLAUDE.md row in the detached worktree stays current" [ "$(state "$tmp/u3-det" pointer @AGENTS.md)" = current ]

git init -q -b main "$tmp/u21"
git -C "$tmp/u21" commit -q --allow-empty -m init
mkdir -p "$tmp/u21/.stratum"
run fix "$tmp/u21" pointer @AGENTS.md
check "U21 pointer @AGENTS.md with no AGENTS.md is same" exits 0 contains "$out" "same CLAUDE.md"
check "U21 that fix creates no CLAUDE.md" [ ! -e "$tmp/u21/CLAUDE.md" ]
check "U21 that fix creates no AGENTS.md" [ ! -e "$tmp/u21/AGENTS.md" ]
run fix "$tmp/u21" pointer @.stratum/constitution.md
check "U21 CLAUDE.md gets only the constitution pointer" [ "$(cat "$tmp/u21/CLAUDE.md")" = "@.stratum/constitution.md" ]
check "U21 no AGENTS.md after the constitution fix" [ ! -e "$tmp/u21/AGENTS.md" ]

printf '{"st-gone": {}, "st-build": {}}\n' > "$tmp/u21-models.json"
ln -s "$tmp/u21-models.json" "$tmp/u21/.stratum/models.json"
outsum=$(sha256sum "$tmp/u21-models.json")
run fix "$tmp/u21" models-key st-gone
check "JSON write through a symlink outside the checkout exits 3" exits 3 contains "$out" "skip: .stratum/models.json points outside $tmp/u21"
check "JSON write leaves the outside file byte-equal" [ "$outsum" = "$(sha256sum "$tmp/u21-models.json")" ]
rm "$tmp/u21/.stratum/models.json"
printf '{"st-gone": {}, "st-build": {}}\n' > "$tmp/u21/models-real.json"
chmod 600 "$tmp/u21/models-real.json"
ln -s ../models-real.json "$tmp/u21/.stratum/models.json"
run fix "$tmp/u21" models-key st-gone
check "JSON write through a symlink exits 0" [ "$rc" = 0 ]
check "JSON write keeps the symlink" [ -L "$tmp/u21/.stratum/models.json" ]
check "JSON write changes the link target" [ "$(pyq "$tmp/u21/models-real.json" 'sorted(d)')" = '["st-build"]' ]
check "JSON write keeps mode 600" [ "$(stat -c %a "$tmp/u21/models-real.json")" = 600 ]
check "JSON write leaves no .tmp file" [ -z "$(find "$tmp" -name '*.tmp')" ]
printf '%s\n' '{"st-gone": {}, "x": "\ud800"}' > "$tmp/u21/models-real.json"
surrsum=$(sha256sum "$tmp/u21/models-real.json")
run fix "$tmp/u21" models-key st-gone
check "JSON write of a lone surrogate exits 3" exits 3 contains "$out" "skip: cannot write .stratum/models.json:"
check "JSON write of a lone surrogate leaves no .tmp file" [ -z "$(find "$tmp" -name '*.tmp')" ]
check "JSON write of a lone surrogate leaves the file byte-equal" [ "$surrsum" = "$(sha256sum "$tmp/u21/models-real.json")" ]

mkdir -p "$tmp/u21/.claude"
printf '{}\n' > "$tmp/u21/.claude/settings.json"
chmod 644 "$tmp/u21/.claude/settings.json"
printf 'victim\n' > "$tmp/victim"
victimsum=$(sha256sum "$tmp/victim")
ln -s ../../victim "$tmp/u21/.claude/settings.json.tmp"
run fix "$tmp/u21" plugins-off ponytail@ponytail
check "JSON write with a planted .tmp symlink exits 0" [ "$rc" = 0 ]
check "JSON write does not follow the .tmp symlink" [ "$victimsum" = "$(sha256sum "$tmp/victim")" ]
check "JSON write leaves settings.json not a symlink" [ ! -L "$tmp/u21/.claude/settings.json" ]
check "JSON write turns the plugin off in settings.json" [ "$(pyq "$tmp/u21/.claude/settings.json" 'd["enabledPlugins"]["ponytail@ponytail"]')" = false ]
check "JSON write keeps mode 644" [ "$(stat -c %a "$tmp/u21/.claude/settings.json")" = 644 ]
rm "$tmp/u21/.claude/settings.json.tmp"

git init -q -b main "$tmp/u22"
mkdir -p "$tmp/u22/.stratum" "$tmp/u22/docs"
printf 'victim\n' > "$tmp/u22-victim"
ln -s ../u22-victim "$tmp/u22/CLAUDE.md"
git -C "$tmp/u22" add -A
git -C "$tmp/u22" commit -qm init
victimsum=$(sha256sum "$tmp/u22-victim")
audit "$tmp/u22"
check "audit of a committed CLAUDE.md symlink outside the checkout keeps new" [ "$(rowsof "$tmp/u22" pointer @.stratum/constitution.md | cut -f4,5)" = "$(printf 'new\tCLAUDE.md')" ]
run fix "$tmp/u22" pointer @.stratum/constitution.md
check "append through a committed CLAUDE.md symlink outside the checkout exits 3" exits 3 contains "$out" "skip: CLAUDE.md points outside $tmp/u22"
check "append leaves the outside file byte-equal" [ "$victimsum" = "$(sha256sum "$tmp/u22-victim")" ]
rm "$tmp/u22/CLAUDE.md"
printf 'mine\n' > "$tmp/u22/docs/claude.md"
ln -s docs/claude.md "$tmp/u22/CLAUDE.md"
run fix "$tmp/u22" pointer @.stratum/constitution.md
check "append through a CLAUDE.md symlink inside the checkout exits 0" [ "$rc" = 0 ]
check "append writes the line into the link target" grep -qxF '@.stratum/constitution.md' "$tmp/u22/docs/claude.md"
check "append keeps the CLAUDE.md symlink" [ -L "$tmp/u22/CLAUDE.md" ]

mkdir -p "$tmp/u23/.stratum"
audit "$tmp/u23"
check "U15 non-git folder audit exits 0" [ "$rc" = 0 ]
check "U15 non-git folder has a new pointer row" exits 0 [ "$(state "$tmp/u23" pointer @.stratum/constitution.md)" = new ]
check "U15 non-git folder has no skip row" exits 0 [ -z "$(awk -F'\t' '$4 == "skip"' <<<"$rows")" ]

git init -q -b main "$tmp/u24"
mkdir -p "$tmp/u24/.stratum"
printf 'x\n' > "$tmp/u24/CLAUDE.md"
git -C "$tmp/u24" add -A
git -C "$tmp/u24" commit -qm init
printf 'corrupt\n' > "$tmp/u24/.git/index"
audit "$tmp/u24"
check "U15 corrupt index audit exits 0" [ "$rc" = 0 ]
check "U15 corrupt index gives a skip row with the git status detail" exits 0 [ "$(rowsof "$tmp/u24" pointer @.stratum/constitution.md | cut -f4,5)" = "skip	git status failed for CLAUDE.md" ]
git init -q -b main "$tmp/u25"
mkdir -p "$tmp/u25/.stratum"
printf 'node_modules/\n.stratum/models.json\n.stratum/weather.json.bak\nxstratum/handoff_md\nx/.stratum/powerline.json\n.stratum/lessons.md\n!.stratum/lessons.md\n' > "$tmp/u25/.gitignore"
printf '@AGENTS.md\n@.stratum/constitution.md\n' > "$tmp/u25/CLAUDE.md"
printf 'Agents.\n' > "$tmp/u25/AGENTS.md"
git -C "$tmp/u25" add -A
git -C "$tmp/u25" commit -qm init
printf 'node_modules/\n.stratum/lessons.md\n!.stratum/lessons.md\n' > "$tmp/u25/.gitignore"
printf '@AGENTS.md\n' > "$tmp/u25/CLAUDE.md"
git -C "$tmp/u25" commit -qam "fixture: drop the stratum lines"
sha=$(git -C "$tmp/u25" log -1 --format=%h)
audit "$tmp/u25"
check "U25 ignore .stratum/models.json removed in the commit that dropped it" [ "$(rowsof "$tmp/u25" ignore .stratum/models.json | cut -f4,5)" = "$(printf 'new\tremoved in %s' "$sha")" ]
check "U25 pointer @.stratum/constitution.md removed in the commit that dropped it" [ "$(rowsof "$tmp/u25" pointer @.stratum/constitution.md | cut -f4,5)" = "$(printf 'new\tremoved in %s' "$sha")" ]
check "U25 ignore never committed keeps .gitignore" [ "$(rowsof "$tmp/u25" ignore .stratum/handoff.md | cut -f4,5)" = "$(printf 'new\t.gitignore')" ]
check "U25 ignore whose only removed line is a longer .bak keeps .gitignore" [ "$(rowsof "$tmp/u25" ignore .stratum/weather.json | cut -f4,5)" = "$(printf 'new\t.gitignore')" ]
check "U25 ignore whose line is in the file now keeps .gitignore" [ "$(rowsof "$tmp/u25" ignore .stratum/lessons.md | cut -f4,5)" = "$(printf 'new\t.gitignore')" ]
check "U25 ignore whose only removed line has a prefix keeps .gitignore" [ "$(rowsof "$tmp/u25" ignore .stratum/powerline.json | cut -f4,5)" = "$(printf 'new\t.gitignore')" ]
audit "$tmp/u23"
check "U25 non-git folder pointer keeps CLAUDE.md" [ "$(rowsof "$tmp/u23" pointer @.stratum/constitution.md | cut -f5)" = CLAUDE.md ]
printf 'x\n' >> "$tmp/u25/.gitignore"
audit "$tmp/u25"
check "U25 uncommitted .gitignore wins over the lookup" [ "$(rowsof "$tmp/u25" ignore .stratum/models.json | cut -f4,5)" = "$(printf 'skip\t.gitignore has uncommitted changes')" ]
check "U25 no ignore or pointer name holds an ERE special character but . and *" [ -z "$(bash "$script" items | awk -F'\t' '$1 == "ignore" || $1 == "pointer" { print $2 }' | grep -E '[][(){}+?|^$\\]')" ]

mkdir -p "$tmp/u26/.stratum" "$tmp/u26/.claude"
printf '{"permissions": {"allow": ["Skill(stratum:st-gone)"]}}\n' > "$tmp/u26/.claude/settings.json"
printf '{"permissions": {"allow": ["Skill(stratum:st-gone)"]}}\n' > "$tmp/u26/.claude/settings.local.json"
audit "$tmp/u26"
check "U26 audit gives the dead allow entry in both settings files" [ "$(rowsof "$tmp/u26" allow 'Skill(stratum:st-gone)' | cut -f4,5)" = "$(printf 'discontinued\t.claude/settings.json\ndiscontinued\t.claude/settings.local.json')" ]
jsonsum=$(sha256sum "$tmp/u26/.claude/settings.json")
run fix "$tmp/u26" allow ".claude/settings.local.json:Skill(stratum:st-gone)"
check "U26 fix of the local row exits 0 and changes that file" exits 0 contains "$out" "changed .claude/settings.local.json"
check "U26 the skipped settings.json row is byte-equal" [ "$jsonsum" = "$(sha256sum "$tmp/u26/.claude/settings.json")" ]
audit "$tmp/u26"
check "U26 second audit keeps only the settings.json row" [ "$(rowsof "$tmp/u26" allow 'Skill(stratum:st-gone)' | cut -f4,5)" = "$(printf 'discontinued\t.claude/settings.json')" ]

for n in .stratum/handoff.md .stratum/lessons.md .stratum/weather.json .stratum/powerline.json .stratum/git-guard.json .stratum/worker .stratum/models.json graphify-out/ '**/.claude/settings.local.json' '.stratum/advisor/' '.stratum/approve/' '.stratum/autonomous/' '.hallmark/' .stratum/st-grant.json '.stratum/typed/' .stratum/st-gates.json; do
  check "U31 items has an ignore row for $n" [ -n "$(bash "$script" items | awk -F'\t' -v n="$n" '$1 == "ignore" && $2 == n')" ]
done

git init -q "$tmp/u32"
bash "$script" items | awk -F'\t' '$1 == "ignore" { print $2 }' > "$tmp/u32/.gitignore"
notign() { git -C "$tmp/u32" check-ignore -q --no-index -- "$1"; [ $? = 1 ]; }
isign() { git -C "$tmp/u32" check-ignore -q --no-index -- "$1"; }
for p in .stratum/state.json .stratum/advisor.json .stratum/constitution.md .stratum/commit-standard .stratum/git-instructions-kept .stratum/templates/x.md .stratum/worker-setup.sh .claude/settings.json apps/a/.claude/settings.json; do
  check "U32 $p is not ignored" notign "$p"
done
check "U32 apps/a/.claude/settings.local.json is ignored" isign apps/a/.claude/settings.local.json
check "U32 apps/a/.hallmark/salt is ignored" isign apps/a/.hallmark/salt
check "U32 a per-session typed stamp is ignored" isign .stratum/typed/s1.json

while IFS= read -r n; do
  check "U33 plugin .gitignore has the line $n" grep -qxF -- "$n" "$root/.gitignore"
done < <(bash "$script" items | awk -F'\t' '$1 == "ignore" { print $2 }')
pluginsalt() { [ "$(git -C "$root" check-ignore -v --no-index -- skills/st-hallmark/.hallmark/salt | cut -d: -f1)" = .gitignore ] && git -C "$root" check-ignore -q --no-index -- skills/st-hallmark/.hallmark/salt; }
check "U33 plugin .gitignore ignores skills/st-hallmark/.hallmark/salt" pluginsalt

git init -q -b main "$tmp/u34"
mkdir -p "$tmp/u34/.stratum"
bash "$script" items | awk -F'\t' '$1 == "ignore" && $2 != "**/.claude/settings.local.json" { print $2 }' > "$tmp/u34/.gitignore"
printf '*/.claude/settings.local.json\n' >> "$tmp/u34/.gitignore"
git -C "$tmp/u34" add -A
git -C "$tmp/u34" commit -qm init
audit "$tmp/u34"
check "U34 consumer .gitignore with only */.claude/settings.local.json leaves the **/ row new" [ "$(state "$tmp/u34" ignore '**/.claude/settings.local.json')" = new ]

git init -q -b main "$tmp/u35"
mkdir -p "$tmp/u35/.stratum" "$tmp/u35-claude"
bash "$script" items | awk -F'\t' '$1 == "ignore" { print $2 }' > "$tmp/u35/.gitignore"
ln -s ../u35-claude "$tmp/u35/.claude"
git -C "$tmp/u35" add .gitignore
git -C "$tmp/u35" commit -qm init
audit "$tmp/u35"
while IFS= read -r n; do
  [ "$n" = '**/.claude/settings.local.json' ] && continue
  check "U35 .claude as a symlink keeps the $n row current" [ "$(state "$tmp/u35" ignore "$n")" = current ]
done < <(bash "$script" items | awk -F'\t' '$1 == "ignore" { print $2 }')

git init -q -b main "$tmp/u27"
mkdir -p "$tmp/u27-out"
printf 'auto\n' > "$tmp/u27-out/commit-mode"
ln -s ../u27-out "$tmp/u27/.stratum"
run fix "$tmp/u27" gone-file .stratum/commit-mode
check "gone-file through a .stratum symlink outside the checkout exits 3" exits 3 contains "$out" "skip: .stratum/commit-mode points outside $tmp/u27"
check "gone-file through a .stratum symlink keeps the outside file" [ -e "$tmp/u27-out/commit-mode" ]
rm "$tmp/u27/.stratum"
mkdir -p "$tmp/u27/.stratum"
ln -s ../../u27-out/commit-mode "$tmp/u27/.stratum/commit-mode"
outsum=$(sha256sum "$tmp/u27-out/commit-mode")
run fix "$tmp/u27" gone-file .stratum/commit-mode
check "gone-file on a commit-mode symlink removes the link" exits 0 [ ! -L "$tmp/u27/.stratum/commit-mode" ]
check "gone-file on a commit-mode symlink prints the link path" contains "$out" "changed .stratum/commit-mode"
check "gone-file on a commit-mode symlink keeps the target byte-equal" [ "$outsum" = "$(sha256sum "$tmp/u27-out/commit-mode")" ]

git init -q -b main "$tmp/u29"
mkdir -p "$tmp/u29/.stratum" "$tmp/u29/docs"
printf 'mine\n' > "$tmp/u29/docs/instructions.md"
ln -s docs/instructions.md "$tmp/u29/CLAUDE.md"
printf '{"feature_directory": null, "phase": null, "lane": null}\n' > "$tmp/u29/.stratum/state.json"
git -C "$tmp/u29" add -A
git -C "$tmp/u29" commit -qm init
rm "$tmp/u29/.stratum/state.json"
audit "$tmp/u29"
check "deleted tracked state.json is skip" [ "$(rowsof "$tmp/u29" file .stratum/state.json | cut -f4,5)" = "$(printf 'skip\t.stratum/state.json has uncommitted changes')" ]
printf '{"feature_directory": null, "phase": null, "lane": null}\n' > "$tmp/u29/.stratum/state.json"
printf 'user edit\n' >> "$tmp/u29/docs/instructions.md"
audit "$tmp/u29"
check "dirty target of a CLAUDE.md symlink is skip" [ "$(rowsof "$tmp/u29" pointer @.stratum/constitution.md | cut -f4,5)" = "$(printf 'skip\tdocs/instructions.md has uncommitted changes')" ]
printf 'mine\n' > "$tmp/u29/docs/instructions.md"
audit "$tmp/u29"
check "clean target of a CLAUDE.md symlink is new" [ "$(state "$tmp/u29" pointer @.stratum/constitution.md)" = new ]
run fix "$tmp/u29" pointer @.stratum/constitution.md
check "fix through a CLAUDE.md symlink prints the real file" exits 0 [ "$out" = "changed docs/instructions.md" ]

git init -q -b main "$tmp/u30"
mkdir -p "$tmp/u30/.stratum"
printf '.stratum/state.json\n' > "$tmp/u30/.gitignore"
printf '{}\n' > "$tmp/u30/.stratum/advisor.json"
git -C "$tmp/u30" add -A
git -C "$tmp/u30" commit -qm init
git -C "$tmp/u30" checkout -q --detach
rm "$tmp/u30/.stratum/advisor.json"
audit "$tmp/u30"
check "detached checkout with an ignored missing state.json keeps new" [ "$(rowsof "$tmp/u30" file .stratum/state.json | cut -f4,5)" = "$(printf 'new\tmissing')" ]
check "detached checkout with a tracked missing advisor.json is skip" [ "$(rowsof "$tmp/u30" file .stratum/advisor.json | cut -f4,5)" = "$(printf 'skip\tdetached HEAD, no branch to commit on')" ]
check "missing models.json is current" [ "$(state "$tmp/u30" file .stratum/models.json)" = current ]

sp="$tmp/sp ace/0.7.0"
mkdir -p "$sp/statusline" "$tmp/u28/.stratum"
printf 'echo ran\n' > "$sp/statusline/st-statusline.sh"
cat > "$tmp/cfg/plugins/installed_plugins.json" <<EOF
{"version": 2, "plugins": {"stratum@stratum": [
{"scope": "local", "projectPath": "$tmp/u28", "installPath": "$sp", "version": "0.7.0"}
]}}
EOF
run fix "$tmp/u28" statusline statusLine
cmd=$(pyq "$tmp/u28/.claude/settings.local.json" 'd["statusLine"]["command"]')
check "statusline fix with a space in the install path quotes the script" exits 0 [ "$cmd" = "bash '$sp/statusline/st-statusline.sh'" ]
audit "$tmp/u28"
check "statusline with a quoted path is current on a second audit" [ "$(state "$tmp/u28" statusline statusLine)" = current ]
check "quoted statusline command runs the script" [ "$(bash -c "$cmd" 2>&1)" = ran ]
printf '{"statusLine": {"type": "command", "command": "bash '"'"'%s/statusline/st-statusline.sh'"'"'"}}\n' "$tmp/old cache" > "$tmp/u28/.claude/settings.local.json"
audit "$tmp/u28"
check "quoted statusline at an old path is outdated" [ "$(state "$tmp/u28" statusline statusLine)" = outdated ]

mkdir -p "$tmp/proj/design" "$tmp/proj-wt/design" "$tmp/proj-wt/apps/b"
printf x > "$tmp/proj/design/app.figcraft"
printf x > "$tmp/proj-wt/design/app.figcraft"
audit "$tmp/proj"
check "DM-a root file and apps/a: design-move row is new" [ "$(state "$tmp/proj" design-move design/app.figcraft)" = new ]
check "DM-a row detail counts 1 app without a saved design" [ "$(rowsof "$tmp/proj" design-move design/app.figcraft | cut -f5)" = "apps without a saved design: 1" ]
check "DM-a audit lists the linked worktree" exits 0 [ -n "$(folderrows "$tmp/proj-wt")" ]
check "DM-a linked worktree with the same paths has no design-move row" exits 0 [ -z "$(rowsof "$tmp/proj-wt" design-move design/app.figcraft)" ]
mv "$tmp/proj/apps" "$tmp/apps.off"
audit "$tmp/proj"
check "DM-b no apps folder: no design-move row" exits 0 [ -z "$(rowsof "$tmp/proj" design-move design/app.figcraft)" ]
mv "$tmp/apps.off" "$tmp/proj/apps"
audit "$tmp/proj"
dmbefore=$(state "$tmp/proj" design-move design/app.figcraft)
mkdir -p "$tmp/proj/apps/a/design"
printf x > "$tmp/proj/apps/a/design/a.figcraft"
audit "$tmp/proj"
dmd() { [ "$rc" = 0 ] && [ "$dmbefore" = new ] && [ -z "$(rowsof "$tmp/proj" design-move design/app.figcraft)" ]; }
check "DM-d after a yes: new row before the app file, no row after" dmd
rm -f "$tmp/proj/apps/a/design/a.figcraft"
rmdir "$tmp/proj/apps/a/design"
mkdir -p "$tmp/proj/apps/a/design/.read"
printf x > "$tmp/proj/apps/a/design/.read/x.figcraft"
audit "$tmp/proj"
check "DM-e a figcraft file only in a subfolder of design/: row is new" [ "$(state "$tmp/proj" design-move design/app.figcraft)" = new ]
rm -r "$tmp/proj/apps/a/design"
: > "$tmp/proj/design/app.figcraft"
audit "$tmp/proj"
check "DM-f empty root file: no design-move row" exits 0 [ -z "$(rowsof "$tmp/proj" design-move design/app.figcraft)" ]
rm "$tmp/proj/design/app.figcraft"
audit "$tmp/proj"
check "DM-c no root file: no design-move row" exits 0 [ -z "$(rowsof "$tmp/proj" design-move design/app.figcraft)" ]

mkdir -p "$tmp/mkt/scripts"
cp "$root/scripts/st-figcraft.sh" "$tmp/mkt/scripts/"
printf '%s\n' '`<rel>` is `https://github.com/storytold/figcraft/releases/download/v0.16.0`.' >> "$tmp/mkt/skills/st-design/design-tool.md"
cat > "$tmp/bin/figcraft-cli" <<EOF
#!/usr/bin/env bash
case "\$1" in
  --version) cat "$tmp/fc-version" ;;
  info)
    [ "\${@: -1}" = "$tmp/mv/design/app.figcraft" ] || { echo 'error: no design file' >&2; exit 1; }
    [ -e "$tmp/fc-fail" ] && { echo 'error: bad file' >&2; exit 1; }
    cat "$tmp/fc-info" ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$tmp/bin/figcraft-cli"
fvrow() { rowsof - figcraft-app figcraft-cli | cut -f4,5; }
fvro() { [ "$fvb" = "$(snap)" ] && "$@"; }
printf 'figcraft-cli 0.15.9\n' > "$tmp/fc-version"
fvb=$(snap); audit "$tmp/proj"
check "FV-a 0.15.9 is outdated against supported 0.16.0" fvro [ "$(fvrow)" = "$(printf 'outdated\t0.15.9, supported 0.16.0')" ]
printf 'figcraft-cli 0.16.0\n' > "$tmp/fc-version"
fvb=$(snap); audit "$tmp/proj"
check "FV-b 0.16.0 is current" fvro [ "$(fvrow)" = "$(printf 'current\t0.16.0, supported 0.16.0')" ]
printf 'figcraft-cli 0.18.1\n' > "$tmp/fc-version"
fvb=$(snap); audit "$tmp/proj"
check "FV-b 0.18.1 is current" fvro [ "$(fvrow)" = "$(printf 'current\t0.18.1, supported 0.16.0')" ]
: > "$tmp/fc-version"
fvb=$(snap); audit "$tmp/proj"
check "FV-c no version output: no figcraft-app row" fvro exits 0 [ -z "$(rowsof - figcraft-app figcraft-cli)" ]
printf 'figcraft-cli 0.9.0\n' > "$tmp/fc-version"
fvb=$(snap); audit "$tmp/proj"
check "FV-d 0.9.0 is outdated, 9 is lower than 16" fvro [ "$(fvrow)" = "$(printf 'outdated\t0.9.0, supported 0.16.0')" ]
sed -i '/releases\/download\//d' "$tmp/mkt/skills/st-design/design-tool.md"
fvb=$(snap); audit "$tmp/proj"
check "FV-e no Install line: no figcraft-app row" fvro exits 0 [ -z "$(rowsof - figcraft-app figcraft-cli)" ]

tab=$'\t'
mkdir -p "$tmp/mv/design" "$tmp/mv/apps/admin/src" "$tmp/mv/apps/web/src" "$tmp/mv/apps/web/node_modules" "$tmp/mv/apps/o'q/src"
printf x > "$tmp/mv/design/app.figcraft"
for f in apps/admin/src/settings.ts apps/admin/src/billing.ts apps/admin/src/reports.ts apps/web/src/booking.ts apps/web/src/reports.ts "apps/o'q/src/profile.ts" apps/web/node_modules/landing.js; do printf 'x\n' > "$tmp/mv/$f"; done
printf '%s\n' 'Design file: 6 pages' 'page 2 "Admin / settings": 0 nodes' 'page 3 "Rider / booking": 0 nodes' 'page 4 "landing": 0 nodes' 'page 5 "Shared / reports": 0 nodes' 'page 6 "Admin / billing": 0 nodes' 'page 7 "Q / profile": 0 nodes' > "$tmp/fc-info"
mvsum() { find "$tmp/mv" -type f -exec sha256sum {} + | sort; }
mvro() { [ "$mvb" = "$(mvsum)" ] && "$@"; }
mvline() { grep -qxF -- "$1" <<<"$out"; }
mvrun() { mvb=$(mvsum); run moves "$tmp/mv"; }
mvexp="move${tab}admin${tab}2${tab}Admin / settings
move${tab}web${tab}3${tab}Rider / booking
stay${tab}no app${tab}4${tab}landing
stay${tab}more than one app: admin, web${tab}5${tab}Shared / reports
move${tab}admin${tab}6${tab}Admin / billing
stay${tab}folder name has a quote${tab}7${tab}Q / profile"
mvrun
check "MV-a admin moves page 2" mvro mvline "move${tab}admin${tab}2${tab}Admin / settings"
check "MV-a admin moves page 6" mvro mvline "move${tab}admin${tab}6${tab}Admin / billing"
check "MV-b web moves page 3" mvro mvline "move${tab}web${tab}3${tab}Rider / booking"
check "MV-c page with no candidate app stays" mvro mvline "stay${tab}no app${tab}4${tab}landing"
check "MV-d page in two apps stays and names both apps" mvro mvline "stay${tab}more than one app: admin, web${tab}5${tab}Shared / reports"
check "MV-e quoted folder name stays" mvro mvline "stay${tab}folder name has a quote${tab}7${tab}Q / profile"
check "MV-a to MV-e exactly six lines in id order, exit 0" mvro exits 0 [ "$out" = "$mvexp" ]
mkdir -p "$tmp/mv/apps/web/design"
printf x > "$tmp/mv/apps/web/design/web.figcraft"
mvrun
mvf="move${tab}admin${tab}2${tab}Admin / settings
stay${tab}has its own saved design${tab}3${tab}Rider / booking
stay${tab}no app${tab}4${tab}landing
stay${tab}more than one app: admin, web${tab}5${tab}Shared / reports
move${tab}admin${tab}6${tab}Admin / billing
stay${tab}folder name has a quote${tab}7${tab}Q / profile"
check "MV-f web with its own saved design stays, the other lines hold" mvro exits 0 [ "$out" = "$mvf" ]
touch "$tmp/fc-fail"
mvrun
check "MV-g cli info fails: exit 1 and the one line" mvro exits 1 [ "$out" = "Design migration not checked: error: bad file" ]
rm -f "$tmp/fc-fail"
mvb=$(mvsum)
run moves
check "MV-h no path: exit 2 and the usage line ends with moves" mvro exits 2 contains "$out" "[--force] | moves <checkout>"
rm -r "$tmp/mv/apps/web/design"
printf 'x\n' > "$tmp/mv/apps/web/src/AdminSettingsPage.tsx"
mkdir -p "$tmp/lnk-target/src"
printf 'x\n' > "$tmp/lnk-target/src/linked.ts"
ln -s "$tmp/lnk-target" "$tmp/mv/apps/lnk"
printf '%s\n' 'Design file: 2 pages' 'page 8 "Admin / admin-settings": 0 nodes' 'page 9 "Linked / linked": 0 nodes' > "$tmp/fc-info"
mvrun
check "MV-i case, - and _ do not count: AdminSettingsPage.tsx holds admin-settings" mvro exits 0 mvline "move${tab}web${tab}8${tab}Admin / admin-settings"
check "MV-j app folder that is a link is not walked: no app" mvro exits 0 mvline "stay${tab}no app${tab}9${tab}Linked / linked"
check "MV-i and MV-j exactly two lines" mvro exits 0 [ "$out" = "move${tab}web${tab}8${tab}Admin / admin-settings
stay${tab}no app${tab}9${tab}Linked / linked" ]
ctl=$'c\tl'
mkdir -p "$tmp/mv/apps/.turbo/src" "$tmp/mv/apps/rd/src" "$tmp/mv/apps/rd/design" "$tmp/rd-read" "$tmp/mv/apps/$ctl/src"
for f in apps/admin/src/platform.ts "apps/admin/src/user profile.tsx" apps/.turbo/src/turbo.ts apps/rd/src/readlink.ts "apps/$ctl/src/ctlpage.ts"; do printf 'x\n' > "$tmp/mv/$f"; done
ln -s "$tmp/rd-read" "$tmp/mv/apps/rd/design/.read"
printf '%s\n' 'Design file: 7 pages' 'page 8 "Admin / admin-settings": 0 nodes' 'page 9 "Linked / linked": 0 nodes' 'page 10 "Admin / form": 0 nodes' 'page 11 "Admin / user profile": 0 nodes' 'page 12 "Turbo / turbo": 0 nodes' 'page 13 "Rd / readlink": 0 nodes' 'page 14 "Ctl / ctlpage": 0 nodes' > "$tmp/fc-info"
mvrun
check "MV-k platform.ts does not hold the screen form" mvro exits 0 mvline "stay${tab}no app${tab}10${tab}Admin / form"
check "MV-l user profile.tsx holds the screen user profile" mvro exits 0 mvline "move${tab}admin${tab}11${tab}Admin / user profile"
check "MV-m apps/.turbo is not a candidate app" mvro exits 0 mvline "stay${tab}no app${tab}12${tab}Turbo / turbo"
check "MV-n design/.read that is a link stays" mvro exits 0 mvline "stay${tab}folder is a link${tab}13${tab}Rd / readlink"
check "MV-o folder name with a control character stays" mvro exits 0 mvline "stay${tab}folder name has a control character${tab}14${tab}Ctl / ctlpage"
check "MV-i to MV-o exactly seven lines in id order" mvro exits 0 [ "$out" = "move${tab}web${tab}8${tab}Admin / admin-settings
stay${tab}no app${tab}9${tab}Linked / linked
stay${tab}no app${tab}10${tab}Admin / form
move${tab}admin${tab}11${tab}Admin / user profile
stay${tab}no app${tab}12${tab}Turbo / turbo
stay${tab}folder is a link${tab}13${tab}Rd / readlink
stay${tab}folder name has a control character${tab}14${tab}Ctl / ctlpage" ]
mkdir -p "$tmp/proj/design" "$tmp/proj/apps/.turbo"
printf x > "$tmp/proj/design/app.figcraft"
audit "$tmp/proj"
check "DM-g apps/.turbo does not count as an app" [ "$(rowsof "$tmp/proj" design-move design/app.figcraft | cut -f5)" = "apps without a saved design: 1" ]
rm -r "$tmp/proj/apps/.turbo" "$tmp/proj/design/app.figcraft"
printf '%s\n' 'Design file: 1 page' 'page 15 "设置": 0 nodes' > "$tmp/fc-info"
mvrun
check "MV-p page name with no a-z or 0-9 stays" mvro exits 0 [ "$out" = "stay${tab}no app${tab}15${tab}设置" ]
mkdir -p "$tmp/mv/apps/mg/src" "$tmp/mv/apps/mg/design/.read" "$tmp/mg-out"
printf 'x\n' > "$tmp/mv/apps/mg/src/migpage.ts"
printf 'x\n' > "$tmp/lnk-target/src/onlylink.ts"
ln -s "$tmp/mg-out" "$tmp/mv/apps/mg/design/.read/migrate"
printf '%s\n' 'Design file: 2 pages' 'page 16 "Lnk / onlylink": 0 nodes' 'page 17 "Mg / migpage": 0 nodes' > "$tmp/fc-info"
mvrun
check "MV-q a file only in a linked app's target is not seen: no app" mvro exits 0 mvline "stay${tab}no app${tab}16${tab}Lnk / onlylink"
check "MV-r design/.read/migrate that is a link stays" mvro exits 0 mvline "stay${tab}folder is a link${tab}17${tab}Mg / migpage"

ugrepo() {
  git init -q -b main "$1"
  mkdir -p "$1/.stratum" "$1/.claude"
  printf '# Constitution\n' > "$1/.stratum/constitution.md"
  printf '{}\n' > "$1/.claude/settings.json"
  git -C "$1" add -A
  git -C "$1" commit -qm init
}
onlylocal() {
  local d
  d=$(rowsof "$1" git-rules permissions | cut -f5)
  [ "$(state "$1" git-rules permissions)" = new ] && contains "$d" "only local: " && contains "$d" "$2"
}

ugrepo "$tmp/ug1"
git -C "$tmp/ug1" worktree add -q -b ug1-wt "$tmp/ug1-wt"
audit "$tmp/ug1"
check "UG1 no rules: main git-rules row is new" [ "$(state "$tmp/ug1" git-rules permissions)" = new ]
check "UG1 no rules: main says 81 rules missing" [ "$(rowsof "$tmp/ug1" git-rules permissions | cut -f5)" = "81 rules missing" ]
check "UG1 no rules: linked worktree git-rules row is new" [ "$(state "$tmp/ug1-wt" git-rules permissions)" = new ]
check "UG1 no rules: linked worktree says 81 rules missing" [ "$(rowsof "$tmp/ug1-wt" git-rules permissions | cut -f5)" = "81 rules missing" ]
srules add "$tmp/ug1" local >/dev/null
audit "$tmp/ug1"
check "UG1 all rules: main git-rules row is current" [ "$(state "$tmp/ug1" git-rules permissions)" = current ]
check "UG1 all rules: linked worktree git-rules row is current" [ "$(state "$tmp/ug1-wt" git-rules permissions)" = current ]
printf '{"env": {}}\n' > "$tmp/ug1/.claude/settings.json"
audit "$tmp/ug1"
check "UG1 all rules and an open change: main git-rules row is current" [ "$(state "$tmp/ug1" git-rules permissions)" = current ]
check "UG1 all rules and an open change: the row says only local" contains "$(rowsof "$tmp/ug1" git-rules permissions | cut -f5)" "only local: .claude/settings.json has uncommitted changes"

ugrepo "$tmp/ug2"
git -C "$tmp/ug2" worktree add -q -b ug2-wt "$tmp/ug2-wt"
printf '{"reset_hard": "ask"}\n' > "$tmp/ug2/.stratum/git-guard.json"
audit "$tmp/ug2"
check "UG2 reset_hard ask: one git-old row" [ "$(kindrows "$tmp/ug2" git-old | wc -l)" = 1 ]
check "UG2 reset_hard ask: main row is outdated with the pair" [ "$(rowsof "$tmp/ug2" git-old .stratum/git-guard.json | cut -f4,5)" = "$(printf 'outdated\treset_hard=ask')" ]
check "UG2 reset_hard ask: linked worktree has no git-old row" [ -z "$(kindrows "$tmp/ug2-wt" git-old)" ]
printf '{"push": "auto"}\n' > "$tmp/ug2/.stratum/git-guard.json"
audit "$tmp/ug2"
check "UG2 push auto: no git-old row" [ -z "$(kindrows "$tmp/ug2" git-old)" ]

ugrepo "$tmp/ug3d"
git -C "$tmp/ug3d" checkout -q --detach
audit "$tmp/ug3d"
check "UG3 detached HEAD: git-rules row stays new, with only local and the reason" onlylocal "$tmp/ug3d" "detached HEAD"
ugrepo "$tmp/ug3u"
printf '{"env": {}}\n' > "$tmp/ug3u/.claude/settings.json"
audit "$tmp/ug3u"
check "UG3 uncommitted project settings: git-rules row stays new, with only local and the reason" onlylocal "$tmp/ug3u" "uncommitted"
mkdir "$tmp/alone"
cp "$script" "$tmp/alone/"
script="$tmp/alone/st-update.sh" audit "$tmp/ug3u"
check "UG3 show fails: git-rules row is invalid, with only local and the reason" grep -q "invalid.st-rules.py show failed: .*No such file or directory, only local: .claude/settings.json has uncommitted changes" <(rowsof "$tmp/ug3u" git-rules permissions)
ugrepo "$tmp/ug3g"
printf '{"reset_hard": "deny",}\n' > "$tmp/ug3g/.stratum/git-guard.json"
audit "$tmp/ug3g"
check "UG3 bad guard file: git-rules row is invalid and names the file" [ "$(rowsof "$tmp/ug3g" git-rules permissions | cut -f4,5)" = "$(printf 'invalid\tst-rules.py show failed: .stratum/git-guard.json is not a JSON object or cannot be read')" ]
ugrepo "$tmp/ug3n"
git -C "$tmp/ug3n" rm -q .claude/settings.json
git -C "$tmp/ug3n" commit -qm "fixture: no project settings"
git -C "$tmp/ug3n" config status.showUntrackedFiles no
mkdir -p "$tmp/ug3n/.claude"
printf '{"env": {}}\n' > "$tmp/ug3n/.claude/settings.json"
audit "$tmp/ug3n"
check "UG3 untracked project settings with showUntrackedFiles no: git-rules row stays new, with only local and the reason" onlylocal "$tmp/ug3n" ".claude/settings.json has uncommitted changes"
ugrepo "$tmp/ug3j"
printf '{bad\n' > "$tmp/ug3j/.claude/settings.json"
git -C "$tmp/ug3j" commit -qam "fixture: project settings that is not JSON"
audit "$tmp/ug3j"
check "UG3 project settings not JSON: git-rules row stays new, with only local and the reason" onlylocal "$tmp/ug3j" "not a JSON object"
git init -q -b main "$tmp/ug3i"
mkdir -p "$tmp/ug3i/.stratum"
printf '# Constitution\n' > "$tmp/ug3i/.stratum/constitution.md"
printf '.claude/\n' > "$tmp/ug3i/.gitignore"
git -C "$tmp/ug3i" add .gitignore .stratum/constitution.md
git -C "$tmp/ug3i" commit -qm "fixture: .claude is ignored"
audit "$tmp/ug3i"
check "UG3 ignored project settings: git-rules row stays new, with only local and the reason" onlylocal "$tmp/ug3i" ".claude/settings.json is ignored by git"
ugrepo "$tmp/ug3l"
mkdir "$tmp/ug3l/config"
git -C "$tmp/ug3l" mv .claude/settings.json config/claude.json
mkdir -p "$tmp/ug3l/.claude"
ln -s ../config/claude.json "$tmp/ug3l/.claude/settings.json"
git -C "$tmp/ug3l" add .claude/settings.json
git -C "$tmp/ug3l" commit -qm "fixture: project settings is a link"
audit "$tmp/ug3l"
check "UG3 project settings is a link: git-rules row stays new, with only local and the reason" onlylocal "$tmp/ug3l" ".claude/settings.json is a link"
ugrepo "$tmp/ug3f"
git -C "$tmp/ug3f" mv .claude config
ln -s config "$tmp/ug3f/.claude"
git -C "$tmp/ug3f" add .claude
git -C "$tmp/ug3f" commit -qm "fixture: .claude is a link"
audit "$tmp/ug3f"
check "UG3 .claude folder is a link: git-rules row stays new, with only local and the reason" onlylocal "$tmp/ug3f" ".claude/settings.json is a link"

check "UG4 items lists the git-rules kind" [ -n "$(bash "$script" items | awk -F'\t' '$1 == "git-rules"')" ]
check "UG4 items lists the git-old kind" [ -n "$(bash "$script" items | awk -F'\t' '$1 == "git-old"')" ]

ugrepo "$tmp/ug5"
printf '{"reset_hard": "ask"}\n' > "$tmp/ug5/.stratum/git-guard.json"
before=$(snap)
audit "$tmp/ug5"
after=$(snap)
check "UG5 audit exits 0" [ "$rc" = 0 ]
check "UG5 audit changes no file" [ "$before" = "$after" ]

ugrepo "$tmp/ug6"
git -C "$tmp/ug6" worktree add -q -b ug6-wt "$tmp/ug6-wt"
printf '{"reset_hard": "ask", "clean": "deny", "force_push": "deny"}\n' > "$tmp/ug6/.stratum/git-guard.json"
srules add "$tmp/ug6" project keep >/dev/null
srules add "$tmp/ug6-wt" project keep >/dev/null
git -C "$tmp/ug6" commit -qam "fixture: rules in the project file"
git -C "$tmp/ug6-wt" commit -qam "fixture: rules in the project file"
printf '{"commit": "auto"}\n' > "$tmp/ug6/.stratum/git-guard.json"
audit "$tmp/ug6"
check "UG6 after keep: main git-rules row is current" [ "$(state "$tmp/ug6" git-rules permissions)" = current ]
check "UG6 after keep: linked worktree git-rules row is current" [ "$(state "$tmp/ug6-wt" git-rules permissions)" = current ]
check "UG6 after keep: no git-rules or git-old row is not current" [ -z "$(awk -F'\t' '($2 == "git-rules" || $2 == "git-old") && $4 != "current"' <<<"$rows")" ]
check "UG6 second keep: main prints same" [ "$(srules add "$tmp/ug6" project keep)" = "same .claude/settings.json" ]
check "UG6 second keep: linked worktree prints same" [ "$(srules add "$tmp/ug6-wt" project keep)" = "same .claude/settings.json" ]

exit "$fail"
