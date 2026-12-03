#!/usr/bin/env bash
set -u
[ "$(locale charmap 2>/dev/null)" = UTF-8 ] || export LC_ALL=C.UTF-8
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

mkdir -p "$tmp/bin" "$tmp/home/proj/.stratum" "$tmp/home/.claude"
cat > "$tmp/bin/bunx" <<'SH'
#!/usr/bin/env bash
cat >/dev/null
cp "${2#--config=}" "$(dirname "$0")/../seen-config.json"
printf '\e[0m\e[48;2;25;23;36m\e[38;2;235;188;186m ✱ Opus 5.5 \e[0m\e[48;2;38;35;58m\e[38;2;25;23;36m\e[48;2;38;35;58m\e[38;2;196;167;231m ~/Desktop/stratum \e[0m\e[48;2;31;29;46m\e[38;2;38;35;58m\e[48;2;31;29;46m\e[38;2;156;207;216m ⎇ main ● \e[0m\e[48;2;82;79;103m\e[38;2;31;29;46m\e[48;2;82;79;103m\e[38;2;224;222;244m ⧖ 12m \e[0m\e[38;2;82;79;103m\e[0m\n'
SH
chmod +x "$tmp/bin/bunx"
echo '{"pluginConfigs":{"stratum@stratum":{"options":{"commit":"deny"}}}}' > "$tmp/home/.claude/settings.json"
env -i PATH="$PATH" HOME="$tmp/home" CLAUDE_PROJECT_DIR="$tmp/home/proj" node -e 'require(process.argv[1]).setMode("full")' "$root/hooks/ponytail/ponytail-runtime.js"
pf=$(ls "$tmp/home/.claude/ponytail-modes"/*)
rm "$tmp/home/.claude/.ponytail-active"
input="{\"workspace\":{\"current_dir\":\"$tmp/home/proj\"}}"

run() { printf '%s' "$input" | PATH="$tmp/bin:$PATH" HOME="$tmp/home" CLAUDE_CONFIG_DIR= COLUMNS="$1" bash "$root/statusline/st-statusline.sh"; }
plain() { sed $'s/\e\\[[0-9;]*m//g'; }
cols() { python3 -c 'import sys; print(len(sys.stdin.read().rstrip("\n")))'; }

wide=$(run 200 | plain)
l1=$(sed -n 1p <<<"$wide"); l2=$(sed -n 2p <<<"$wide")
check "wide: two lines" '[ "$(wc -l <<<"$wide")" = 2 ]'
check "line 1: Stratum, path, time left; branch right" '[[ "$l1" == " 󰌨 Stratum "*" ~/proj "*"⧖ 12m "*" ⎇ main ● " ]]'
check "line 2: model, ponytail left; commit right" '[[ "$l2" == " ✱ Opus 5.5 "*" Ponytail "*" commit: deny " ]] && ! grep -qE "Ponytail (off|lite|ultra)" <<<"$l2"'
check "width 100: right side ends at the edge" '[ "$(run 100 | plain | head -1 | cols)" = 92 ] && [ "$(run 100 | plain | sed -n 2p | cols)" = 92 ]'
check "width 48: path shortened to folder name, time kept" 'out=$(run 48 | plain); grep -q " proj " <<<"$out" && ! grep -q "~/proj" <<<"$out" && grep -q "12m" <<<"$out"'
check "ponytail off: level shown" 'echo full > "$tmp/home/.claude/.ponytail-active"; echo off > "$pf"; out=$(run 200 | plain); echo full > "$pf"; rm "$tmp/home/.claude/.ponytail-active"; grep -q "Ponytail off" <<<"$out"'
runi() { printf '%s' "$2" | PATH="$tmp/bin:$PATH" HOME="$tmp/home" CLAUDE_CONFIG_DIR= COLUMNS="$1" bash "$root/statusline/st-statusline.sh"; }
ws="\"workspace\":{\"current_dir\":\"$tmp/home/proj\"}"
check "thinking level in the model segment" '[[ "$(runi 200 "{$ws,\"effort\":{\"level\":\"xhigh\"},\"thinking\":{\"enabled\":true}}" | plain | sed -n 2p)" == " ✱ Opus 5.5 xhigh "*" Ponytail "* ]]'
check "thinking off" 'runi 200 "{$ws,\"effort\":{\"level\":\"high\"},\"thinking\":{\"enabled\":false}}" | plain | grep -q " ✱ Opus 5.5 off "'
check "no thinking data: model alone" 'grep -q " ✱ Opus 5.5 " <<<"$wide" && ! grep -qE "Opus 5.5 (off|on|high)" <<<"$wide"'
check "no SR-OPUS-5" '! grep -q "SR" <<<"$wide"'
runp() { printf '%s' "$1" | HOME="$tmp/home" CLAUDE_CONFIG_DIR= bash "$tmp/home/.claude/ponytail-statusline.sh"; }
cp "$root/hooks/ponytail/ponytail-statusline.sh" "$tmp/home/.claude/"
check "per-project ponytail mode beats the shared flag" 'echo lite > "$pf"; echo ultra > "$tmp/home/.claude/.ponytail-active"; out=$(run 200 | plain); echo full > "$pf"; rm "$tmp/home/.claude/.ponytail-active"; sed -n 2p <<<"$out" | grep -q "Ponytail lite"'
check "ponytail-statusline.sh copy shows the per-project mode" 'echo lite > "$pf"; echo ultra > "$tmp/home/.claude/.ponytail-active"; out=$(runp "{\"workspace\":{\"project_dir\":\"$tmp/home/proj\"}}" | plain); echo full > "$pf"; rm "$tmp/home/.claude/.ponytail-active"; [ "$out" = "[PONYTAIL:LITE]" ]'
check "ponytail-statusline.sh: no per-project file, no badge" 'echo ultra > "$tmp/home/.claude/.ponytail-active"; out=$(runp "{\"workspace\":{\"project_dir\":\"$tmp/home/other\"}}"); rc=$?; rm "$tmp/home/.claude/.ponytail-active"; [ -z "$out" ] && [ "$rc" = 0 ]'
check "Stratum: no per-project file, shared flag ignored" 'echo ultra > "$tmp/home/.claude/.ponytail-active"; out=$(runi 200 "{\"workspace\":{\"current_dir\":\"$tmp/home/other\"}}" | plain); rm "$tmp/home/.claude/.ponytail-active"; sed -n 2p <<<"$out" | grep -q "Ponytail off"'
check "no project dir: both scripts show the shared flag" 'echo ultra > "$tmp/home/.claude/.ponytail-active"; out=$(runi 200 "{}" | plain); c=$(runp "{}" | plain); rm "$tmp/home/.claude/.ponytail-active"; sed -n 2p <<<"$out" | grep -q "Ponytail ultra" && [ "$c" = "[PONYTAIL:ULTRA]" ]'
env -i PATH="$PATH" HOME="$tmp/home" CLAUDE_PROJECT_DIR="$tmp/home/proj/sub" node -e 'require(process.argv[1]).setMode("ultra")' "$root/hooks/ponytail/ponytail-runtime.js"
env -i PATH="$PATH" HOME="$tmp/home" CLAUDE_PROJECT_DIR="$tmp/home/proj" node -e 'require(process.argv[1]).setMode("lite")' "$root/hooks/ponytail/ponytail-runtime.js"
echo off > "$tmp/home/.claude/.ponytail-active"
check "session moved into a subdir: key is project_dir" 'j="{\"workspace\":{\"project_dir\":\"$tmp/home/proj\",\"current_dir\":\"$tmp/home/proj/sub\"}}"; out=$(runi 200 "$j" | plain); c=$(runp "$j" | plain); s=$(runi 200 "{\"workspace\":{\"project_dir\":\"$tmp/home/proj/sub\",\"current_dir\":\"$tmp/home/proj/sub\"}}" | plain); sed -n 2p <<<"$out" | grep -q "Ponytail lite" && [ "$c" = "[PONYTAIL:LITE]" ] && sed -n 2p <<<"$s" | grep -q "Ponytail ultra"'
env -i PATH="$PATH" HOME="$tmp/home" CLAUDE_PROJECT_DIR="$tmp/home/tr/" node -e 'require(process.argv[1]).setMode("lite")' "$root/hooks/ponytail/ponytail-runtime.js"
echo ultra > "$tmp/home/.claude/.ponytail-active"
check "key matches the writer for a trailing slash" 'j="{\"workspace\":{\"project_dir\":\"$tmp/home/tr/\"}}"; out=$(runi 200 "$j" | plain); c=$(runp "$j" | plain); sed -n 2p <<<"$out" | grep -q "Ponytail lite" && [ "$c" = "[PONYTAIL:LITE]" ]'
rm -r "$tmp/home/.claude/ponytail-modes"
env -i PATH="$PATH" HOME="$tmp/home" CLAUDE_PROJECT_DIR="$tmp/home/proj" node -e 'require(process.argv[1]).setMode("full")' "$root/hooks/ponytail/ponytail-runtime.js"
rm "$tmp/home/.claude/.ponytail-active" "$tmp/home/.claude/ponytail-statusline.sh"
for w in 40 30 20; do
  out=$(run $w | plain)
  check "width $w: every line fits" '[ "$(while read -r l; do cols <<<"$l"; done <<<"$out" | sort -n | tail -1)" -lt '$w' ]'
  check "width $w: branch and commit mode kept" 'grep -q "main" <<<"$out" && grep -q "deny" <<<"$out"'
done
check "width 40: time dropped first" '! grep -q "12m" <<<"$(run 40 | plain)" && grep -q "Stratum" <<<"$(run 40 | plain)"'
check "width 37: label becomes the logo only" 'out=$(run 37 | plain | head -1); grep -q "󰌨" <<<"$out" && ! grep -q "Stratum" <<<"$out"'
echo '{"commit":"auto"}' > "$tmp/home/proj/.stratum/git-guard.json"
check "repo git-guard.json beats the global option" 'run 200 | plain | grep -q "commit: auto"'
echo '{"commit":"maybe"}' > "$tmp/home/proj/.stratum/git-guard.json"
check "repo git-guard.json bad value: global option kept" 'run 200 | plain | grep -q "commit: deny"'
rm "$tmp/home/proj/.stratum/git-guard.json"
mkdir -p "$tmp/nobunx"
for c in bash python3 cat stty cut dirname ps tr; do ln -s "$(command -v $c)" "$tmp/nobunx/$c"; done
nob=$(printf '%s' "$input" | PATH="$tmp/nobunx" HOME="$tmp/home" CLAUDE_CONFIG_DIR= COLUMNS=80 "$tmp/nobunx/bash" "$root/statusline/st-statusline.sh" | plain)
check "no bunx: own segments only" 'grep -q "Stratum" <<<"$nob" && grep -q " ~/proj " <<<"$nob" && grep -q "Ponytail" <<<"$nob" && grep -q "commit: deny" <<<"$nob" && ! grep -q "Opus" <<<"$nob"'
mkdir -p "$tmp/slow"
for c in bunx git; do printf '#!/usr/bin/env bash\nsleep 10\n' > "$tmp/slow/$c"; chmod +x "$tmp/slow/$c"; done
runslow() { printf '%s' "$input" | PATH="$tmp/slow:$PATH" HOME="$tmp/home" CLAUDE_CONFIG_DIR= COLUMNS=200 bash "$root/statusline/st-statusline.sh"; }
s=$SECONDS; slowout=$(runslow | plain); slowsecs=$((SECONDS-s))
check "slow bunx and git: own segments still print" 'grep -q "Stratum" <<<"$slowout" && grep -q " ~/proj " <<<"$slowout"'
check "slow bunx and git: statusline prints within 6 s" '[ "$slowsecs" -lt 6 ]'
mkdir -p "$tmp/hang"
printf '#!/usr/bin/env bash\nsleep 30.0173 &\nwait\n' > "$tmp/hang/bunx"; chmod +x "$tmp/hang/bunx"
printf '%s' "$input" | PATH="$tmp/hang:$PATH" HOME="$tmp/home" CLAUDE_CONFIG_DIR= COLUMNS=200 bash "$root/statusline/st-statusline.sh" >/dev/null
check "slow bunx: its children are killed on timeout" '! pgrep -f "^sleep 30.0173" >/dev/null'

ctx() { printf '{%s,"context_window":{"total_input_tokens":%s,"context_window_size":1000000,"used_percentage":%s}}' "$ws" "$1" "$2"; }
wfile="$tmp/home/proj/.stratum/weather.json"
printf '{"compactAt":800000,"growth":50000}' > "$wfile"
w3=$(runi 120 "$(ctx 600000 60)" | plain | sed -n 3p)
check "weather: bar and tokens left, turns right" '[[ "$w3" == "☂ Showers ━━━━━━━━━━━━──────── 600k/1M "*" about 4 turns left" ]] && [ "$(cols <<<"$w3")" = 112 ]'
check "weather: no percent" '! grep -q "%" <<<"$w3"'
check "weather: narrow drops the bar first" '[[ "$(runi 50 "$(ctx 600000 60)" | plain | sed -n 3p)" == "☂ Showers 600k/1M "*" about 4 turns left" ]]'
check "weather: very narrow drops the turns" '[ "$(runi 30 "$(ctx 600000 60)" | plain | sed -n 3p)" = "☂ Showers 600k/1M" ]'
check "weather: past threshold says compact now" 'runi 120 "$(ctx 850000 85)" | plain | sed -n 3p | grep -q "☇ Storm.*compact now$"'
printf '{"growth":100000}' > "$wfile"
check "weather: no threshold, turns to a full window" 'runi 120 "$(ctx 600000 60)" | plain | sed -n 3p | grep -q "about 4 turns left$"'
rm "$wfile"
check "weather: no file, no turns" '[ "$(runi 120 "$(ctx 100000 10)" | plain | sed -n 3p)" = "☀ Clear ━━────────────────── 100k/1M" ]'
check "weather: past 90% is Compact soon" 'runi 120 "$(ctx 950000 95)" | plain | sed -n 3p | grep -q "↯ Compact soon"'
check "weather: token counts round without .0" 'runi 120 "$(ctx 335956 34)" | plain | sed -n 3p | grep -q " 336k/1M" && runi 120 "$(ctx 1500 0)" | plain | sed -n 3p | grep -q " 1.5k/1M"'
check "weather: no context in input, no line 3" '[ "$(run 120 | wc -l)" = 2 ]'

rgb() { python3 -c 'import sys; h=sys.argv[1].lstrip("#"); print(";".join(str(int(h[i:i+2],16)) for i in (0,2,4)))' "$1"; }
check "default: rose-pine commit-deny color" 'run 200 | grep -qF "38;2;$(rgb eb6f92)m commit: deny"'
echo '{"theme":"nord"}' > "$tmp/home/proj/.stratum/powerline.json"
check "project theme nord: commit-deny color" 'run 200 | grep -qF "38;2;$(rgb bf616a)m commit: deny"'
check "project config merged over plugin config" 'python3 -c "import json,sys; c=json.load(open(sys.argv[1])); assert c[\"theme\"]==\"nord\" and c[\"display\"][\"colorCompatibility\"]==\"truecolor\" and c[\"display\"][\"lines\"][0][\"segments\"][\"model\"][\"enabled\"]" "$tmp/seen-config.json"'
echo '{"theme":"custom","colors":{"custom":{"git":{"bg":"#112233","fg":"#ffffff"},"commit":{"deny":"#abcdef"}}}}' > "$tmp/home/proj/.stratum/powerline.json"
check "custom: own key used" 'run 200 | grep -qF "38;2;$(rgb abcdef)m commit: deny"'
check "custom: git bg used for commit" 'run 200 | grep -qF "48;2;$(rgb 112233)m"$'"'"'\e'"'"'"[38;2;$(rgb abcdef)m commit: deny"'
check "custom: missing keys filled from rose-pine" 'python3 -c "import json,sys; c=json.load(open(sys.argv[1]))[\"colors\"][\"custom\"]; assert c[\"git\"][\"bg\"]==\"#112233\" and c[\"model\"][\"bg\"]==\"#191724\"" "$tmp/seen-config.json"'
echo '{"logo":""}' > "$tmp/home/proj/.stratum/powerline.json"
check "logo empty: plain Stratum label" '[[ "$(run 100 | plain | head -1)" == " Stratum "* ]]'
echo '{"weather":false}' > "$tmp/home/proj/.stratum/powerline.json"
check "weather false: no line 3, not passed on" '[ "$(runi 120 "$(ctx 600000 60)" | wc -l)" = 2 ] && ! grep -q weather "$tmp/seen-config.json"'
echo '{"reserve":2}' > "$tmp/home/proj/.stratum/powerline.json"
check "reserve 2: right side ends 2 from the edge" '[ "$(run 100 | plain | head -1 | cols)" = 98 ]'
for pair in "arrow:\ue0b0" "rounded:\ue0b6" "slanted:\ue0bc" "flat:│" "bogus:\ue0b0"; do
  echo "{\"shape\":\"${pair%%:*}\"}" > "$tmp/home/proj/.stratum/powerline.json"
  glyph=$(printf "${pair#*:}")
  check "shape ${pair%%:*}: draws its glyph" 'out=$(run 100); grep -qF "$glyph" <<<"$out" && [ "$(wc -l <<<"$out")" = 2 ]'
done
echo '{"shape":"flat"}' > "$tmp/home/proj/.stratum/powerline.json"
check "shape flat: no backgrounds" '! run 100 | grep -qF "[48;2;"'
mkdir -p "$tmp/home/proj/sub"
check "session started in a subfolder: project settings found" '! runi 100 "{\"workspace\":{\"current_dir\":\"$tmp/home/proj/sub\",\"project_dir\":\"$tmp/home/proj/sub\"}}" | grep -qF "[48;2;"'
check "cd into a subfolder: project settings kept" '! runi 100 "{\"workspace\":{\"current_dir\":\"$tmp/home/proj/sub\",\"project_dir\":\"$tmp/home/proj\"}}" | grep -qF "[48;2;"'
echo '{"shape":"blocks"}' > "$tmp/home/proj/.stratum/powerline.json"
check "shape blocks: no shaped edges" 'out=$(run 100); ! grep -qP "[\x{e0b0}-\x{e0bc}]" <<<"$out" && grep -qF "[48;2;" <<<"$out"'
rm "$tmp/home/proj/.stratum/powerline.json"
echo '{"theme":"nord",}' > "$tmp/home/proj/.stratum/powerline.json"
check "broken powerline.json: statusline still prints" 'out=$(run 200 | plain); grep -q "Stratum" <<<"$out" && grep -q "commit:" <<<"$out"'
rm "$tmp/home/proj/.stratum/powerline.json"
run 200 >/dev/null; cp "$tmp/seen-config.json" "$tmp/seen-base.json"; rm "$tmp/seen-config.json"
echo '[]' > "$tmp/home/proj/.stratum/powerline.json"
check "powerline.json is a list: defaults used" 'out=$(run 200); rc=$?; [ "$rc" = 0 ] && plain <<<"$out" | sed -n 1p | grep -q Stratum && cmp -s "$tmp/seen-base.json" "$tmp/seen-config.json"'
rm "$tmp/home/proj/.stratum/powerline.json"
ad="$tmp/home/proj/.stratum/autonomous"
sid() { printf '{%s,"session_id":"%s"}' "$ws" "$1"; }
noseg() { o=$(runi 200 "$1"); rc=$?; l=$(plain <<<"$o" | sed -n 2p); [ "$rc" = 0 ] && [ -n "$l" ] && ! grep -q autonomous <<<"$l"; }
mkdir -p "$ad"; : > "$ad/S1"
check "autonomous: own entry: line 2 has the segment" 'runi 200 "$(sid S1)" | plain | sed -n 2p | grep -q " autonomous "'
check "autonomous: segment after ponytail" 'runi 200 "$(sid S1)" | plain | sed -n 2p | grep -q "Ponytail.* autonomous "'
check "autonomous: contextWarning background" 'runi 200 "$(sid S1)" | grep -qP "\x1b\[48;2;$(rgb f6c177)m\x1b\[38;2;[\d;]+m autonomous "'
rm "$ad/S1"; : > "$ad/S2"
check "autonomous: only another session's entry: no segment" 'noseg "$(sid S1)"'
rm -r "$ad"
check "autonomous: no folder: no segment" 'noseg "$(sid S1)"'
mkdir -p "$ad"
check "autonomous: empty folder and no session id: no segment" 'noseg "{$ws}"'
rm -r "$ad"
g() { git -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@"; }
g init -q "$tmp/repo"
g -C "$tmp/repo" commit -q --allow-empty -m init
g -C "$tmp/repo" worktree add -q "$tmp/wt" -b wt
g -C "$tmp/repo" worktree add -q "$tmp/wt2" -b wt2
ma="$tmp/repo/.stratum/autonomous"
mkdir -p "$ma" "$tmp/wt/.stratum/autonomous"
wtws="\"workspace\":{\"current_dir\":\"$tmp/wt\"},\"cwd\":\"$tmp/wt\""
wt2ws="\"workspace\":{\"current_dir\":\"$tmp/wt2\"},\"cwd\":\"$tmp/wt2\""
: > "$ma/S2"; : > "$tmp/wt/.stratum/autonomous/S1"
check "autonomous: linked worktree's own folder is ignored, main checkout's S2 decides" 'noseg "{$wtws,\"session_id\":\"S1\"}"'
rm "$ma/S2"; : > "$ma/S1"; rm -r "$tmp/wt/.stratum/autonomous"
check "autonomous: linked worktree, main checkout's S1 entry shows the segment" 'runi 200 "{$wtws,\"session_id\":\"S1\"}" | plain | sed -n 2p | grep -q " autonomous "'
: > "$ma/S2"
check "autonomous: two worktrees, S1 shows the segment" 'runi 200 "{$wtws,\"session_id\":\"S1\"}" | plain | sed -n 2p | grep -q " autonomous "'
check "autonomous: two worktrees, S2 shows the segment" 'runi 200 "{$wt2ws,\"session_id\":\"S2\"}" | plain | sed -n 2p | grep -q " autonomous "'
check "autonomous: session with no entry: no segment" 'noseg "{$wtws,\"session_id\":\"S3\"}"'
rm -r "$ma"; echo S1 > "$ma"
check "autonomous: old single file holding S1: no segment" 'noseg "{$wtws,\"session_id\":\"S1\"}"'
rm "$ma"; mkdir -p "$tmp/real"; : > "$tmp/real/S1"; ln -s "$tmp/real" "$ma"
check "autonomous: folder is a symlink: no segment" 'noseg "{$wtws,\"session_id\":\"S1\"}"'
rm "$ma"; mkdir -p "$ma"; echo x > "$tmp/target"; ln -s "$tmp/target" "$ma/S1"
check "autonomous: entry is a symlink: no segment" 'noseg "{$wtws,\"session_id\":\"S1\"}"'
rm "$ma/S1"; : > "$ma/S2"; echo x > "$tmp/repo/.stratum/x"
check "autonomous: session id ../x: no segment" 'noseg "{$wtws,\"session_id\":\"../x\"}"'

exit $fail
