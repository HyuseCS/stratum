#!/usr/bin/env bash
# shellcheck disable=SC2088
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/scripts/st-worker.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)
unset "${!GIT_@}" "${!CLAUDE_PLUGIN_OPTION_@}"
export CLAUDE_CONFIG_DIR="$tmp/cfg" CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS=1
fail=0
q=
check() { if eval "$2"; then [ -n "$q" ] || echo "ok   $1"; else [ -n "$q" ] || echo "FAIL $1"; fail=1; fi; }

mkdir -p "$tmp/bin"
cat > "$tmp/bin/herdr" <<'EOF'
#!/usr/bin/env bash
T=$STUB_T
X=$(cat "$T/x")
if [ $# -eq 0 ]; then echo BARE >> "$T/calls"; exit 99; fi
( IFS=$'\t'; printf '%s\n' "$*" >> "$T/calls" )
M=; if [ "$1" = --machine ]; then M=$2; shift 2; fi
if [ "$1 $2" = "agent prompt" ] && [ -e "$T/pane.prompt" ]; then mv "$T/pane.prompt" "$T/pane.txt"; fi
printf '%s\n' "$1 $2" >> "$T/order"
if [ -n "${STUB_BEAT:-}" ]; then
  printf '%s %s\n' "$1 $2" "$(stat -c %Y "$STUB_BEAT" 2>/dev/null || echo missing)" >> "$T/beatlog"
  [ ! -e "$STUB_BEAT" ] || touch -d @1000000000 "$STUB_BEAT"
fi
p=; for a in "$@"; do [ "$p" != --cwd ] || [[ $a != \~* ]] || [ "$1 $2" = "worktree list" ] || { printf '{"error":{"code":"stub_tilde","message":"stub --cwd %s"}}\n' "$a" >&2; exit 1; }; p=$a; done
if [ "$1 $2" = "agent start" ] && [ -n "${STUB_BUSY:-}" ]; then
  b=$(cat "$T/n_busy" 2>/dev/null || echo 0); b=$((b+1)); echo $b > "$T/n_busy"
  if [ $b -le "$STUB_BUSY" ]; then printf '{"error":{"code":"agent_pane_busy","message":"stub busy"}}\n' >&2; exit 1; fi
fi
if [ "${STUB_FAIL:-}" = "$1 $2" ] || { [ "${STUB_FAIL_UNTIL:-}" = "$1 $2" ] && [[ " $* " == *" --until "* ]]; }; then
  printf '{"error":{"code":"%s","message":"stub refused"}}\n' "${STUB_FAIL_CODE:-stub}" >&2
  exit 1
fi
upd() { jq -c "${@:2}" "$T/$1" > "$T/$1.new" && mv "$T/$1.new" "$T/$1"; }
if [ -e "$T/closed" ] && [ "${STUB_LIST_JUNK:-}" = "$1 $2" ]; then printf '%s\n' "$STUB_JUNK_BODY"; exit 0; fi
case "$1 $2" in
"worktree list")
  f=.; [ -z "${STUB_NO_MAIN_WS:-}" ] || f='map(if .is_linked_worktree == false then del(.open_workspace_id) else . end)'
  jq -c "{result:{worktrees:($f)}}" "$T/wt.json" ;;
"workspace create")
  c= l=
  while [ $# -gt 0 ]; do case "$1" in --cwd) c=$2 ;; --label) l=$2 ;; esac; shift; done
  w=stubNewWS$RANDOM$RANDOM; t=$w:t1; rp=$w:p1
  upd ws.json --arg w "$w" --arg l "$l" '. + [{workspace_id:$w,label:$l}]'
  upd tabs.json --arg w "$w" --arg t "$t" '. + [{tab_id:$t,label:"1",workspace_id:$w}]'
  upd panes.json --arg w "$w" --arg t "$t" --arg p "$rp" --arg c "$c" '. + [{pane_id:$p,tab_id:$t,workspace_id:$w,cwd:$c}]'
  jq -nc --arg w "$w" --arg t "$t" --arg p "$rp" --arg c "$c" '{result:{type:"workspace_created",workspace:{workspace_id:$w},tab:{tab_id:$t,workspace_id:$w},root_pane:{pane_id:$p,cwd:$c}}} | if $ENV.STUB_CREATE_NOTAB then del(.result.tab) else . end' | tee "$T/tc.json" ;;
"machine list")
  case "${STUB_ML:-}" in fail) exit 1 ;; junk) echo 'not json'; exit 0 ;; esac
  printf '%s\n' '[{"id":"stubid0001","label":"laptop","target":"u@stubhost","session":"default","enabled":true,"selected":false}]' ;;
"workspace list")
  if [ -n "${STUB_DOWN:-}" ] && [ -n "$M" ]; then echo 'Error: stub machine down' >&2; exit 1; fi
  [ -z "${STUB_WSLIST_JUNK:-}" ] || { echo '{}'; exit 0; }
  jq -c '{result:{workspaces:.}}' "$T/ws.json" ;;
"workspace close")
  : > "$T/closed"
  upd ws.json --arg w "$3" 'map(select(.workspace_id!=$w))'
  [ -n "${STUB_KEEP_TAB:-}" ] || upd tabs.json --arg w "$3" 'map(select(.workspace_id!=$w))'
  [ -n "${STUB_KEEP_TAB:-}" ] || upd panes.json --arg w "$3" 'map(select(.workspace_id!=$w))'
  [ -n "${STUB_KEEP_AGENT:-}" ] || upd agents.json --arg w "$3" 'map(select(.workspace_id!=$w))'
  jq -nc --arg w "$3" '{result:{type:"workspace_closed",workspace_id:$w}}' ;;
"agent start")
  n=$3
  while [ $# -gt 0 ]; do
    case "$1" in --pane) pn=$2 ;; esac
    shift
  done
  upd agents.json --arg n "$n" --arg p "$pn" --slurpfile c "$T/tc.json" '. + [{name:$n,pane_id:$p,workspace_id:$c[0].result.tab.workspace_id,agent_status:"working"}]'
  jq -nc --arg n "$n" '{result:{type:"agent_started",agent:{name:$n},argv:[]}}' ;;
"agent get")
  n=$(cat "$T/n_get" 2>/dev/null || echo 0); n=$((n+1)); echo $n > "$T/n_get"
  [ -z "${STUB_NO_STATUS:-}" ] || { jq -nc --arg n "$3" '{result:{agent:{name:$n}}}'; exit 0; }
  s=$(sed -n "${n}p" "$T/states"); [ -n "$s" ] || s=$(tail -n1 "$T/states")
  jq -nc --arg s "$s" --arg n "$3" --slurpfile c "$T/tc.json" '{result:{agent:{agent_status:$s,name:$n,pane_id:$c[0].result.root_pane.pane_id,workspace_id:$c[0].result.tab.workspace_id}}}' ;;
"agent list")
  [ -z "${STUB_AGLIST_JUNK:-}" ] || { echo '{}'; exit 0; }
  jq -c '{result:{agents:.}}' "$T/agents.json" ;;
"agent rename")
  upd agents.json --arg t "$3" --arg n "$4" 'map(if .pane_id == $t or .name == $t then .name = (if $n == "--clear" then null else $n end) else . end)'
  echo '{"result":{}}' ;;
"tab create")
  w= c= l=
  while [ $# -gt 0 ]; do case "$1" in --workspace) w=$2 ;; --cwd) c=$2 ;; --label) l=$2 ;; esac; shift; done
  t=$w:t$RANDOM$RANDOM; rp=$w:p$RANDOM$RANDOM
  printf 'tab\t%s\t%s\n' "$t" "$rp" >> "$T/made"
  upd tabs.json --arg w "$w" --arg t "$t" --arg l "$l" '. + [{tab_id:$t,label:$l,workspace_id:$w}]'
  upd panes.json --arg w "$w" --arg t "$t" --arg p "$rp" --arg c "$c" '. + [{pane_id:$p,tab_id:$t,workspace_id:$w,cwd:$c}]'
  jq -nc --arg w "$w" --arg t "$t" --arg l "$l" --arg p "$rp" --arg c "$c" '{result:{type:"tab_created",tab:{tab_id:$t,workspace_id:$w,label:$l},root_pane:{pane_id:$p,cwd:$c}}}' | tee "$T/tc.json" ;;
"tab rename")
  upd tabs.json --arg t "$3" --arg l "$4" 'map(if .tab_id == $t then .label = $l else . end)'
  echo '{"result":{}}' ;;
"tab list")
  w=; while [ $# -gt 0 ]; do case "$1" in --workspace) w=$2 ;; esac; shift; done
  [ -z "${STUB_TABWS_JUNK:-}" ] || [ -z "$w" ] || { echo '{}'; exit 0; }
  [ -z "${STUB_TABWS_EMPTY:-}" ] || [ -z "$w" ] || { echo '{"result":{"tabs":[]}}'; exit 0; }
  jq -c --arg w "$w" '{result:{tabs:(if $w == "" then . else map(select(.workspace_id == $w)) end)}}' "$T/tabs.json" ;;
"tab close")
  : > "$T/closed"
  ws=$(jq -r --arg t "$3" '.[] | select(.tab_id == $t) | .workspace_id' "$T/tabs.json")
  [ -n "${STUB_KEEP_AGENT:-}" ] || upd agents.json --arg t "$3" --slurpfile pn "$T/panes.json" 'map(select(.pane_id as $p | [$pn[0][] | select(.tab_id == $t) | .pane_id] | index($p) | not))'
  upd panes.json --arg t "$3" 'map(select(.tab_id != $t))'
  upd tabs.json --arg t "$3" 'map(select(.tab_id != $t))'
  [ -z "${STUB_TABCLOSE_WS:-}" ] || [ "$(jq --arg w "$ws" '[.[] | select(.workspace_id == $w)] | length' "$T/tabs.json")" != 0 ] || upd ws.json --arg w "$ws" 'map(select(.workspace_id != $w))'
  jq -nc --arg t "$3" '{result:{type:"tab_closed",tab_id:$t}}' ;;
"pane list")
  w=; while [ $# -gt 0 ]; do case "$1" in --workspace) w=$2 ;; esac; shift; done
  jq -c --arg w "$w" '{result:{panes:map(select(.workspace_id == $w))}}' "$T/panes.json" ;;
"pane split")
  p=stubP$RANDOM$RANDOM
  printf 'pane\t%s\n' "$p" >> "$T/made"
  jq -nc --arg p "$p" '{result:{type:"pane_created",pane:{pane_id:$p}}}' ;;
"agent read")
  [ -z "${STUB_READ_OK:-}" ] || { n=$(( $(cat "$T/n_rd" 2>/dev/null || echo 0) + 1 )); echo $n > "$T/n_rd"; [ "$n" -le "$STUB_READ_OK" ] || exit 1; }
  if [ -e "$T/swap.after" ]; then n=$(( $(cat "$T/n_read" 2>/dev/null || echo 0) + 1 )); echo $n > "$T/n_read"; [ "$n" -le "$(cat "$T/swap.at")" ] || mv "$T/swap.after" "$T/pane.txt"; fi
  [ -z "${STUB_NOT_IDLE:-}" ] || [ "$5" != recent-unwrapped ] || { [ "$STUB_NOT_IDLE" = swap ] && { [ ! -e "$T/swap.at" ] || [ -e "$T/swap.after" ]; }; } || { [ -z "${STUB_NOT_IDLE_OUT:-}" ] || echo 'STUB PARTIAL'; printf '{"error":{"code":"agent_not_idle","message":"cannot read 40 lines while %s is blocked: use --source visible"}}\n' "$3" >&2; exit 1; }
  f=$T/pane.$3.txt; [ -e "$f" ] || f=$T/pane.txt
  if [ "$5" = visible ]; then cat "$f" 2>/dev/null || printf 'STUB PANE %s\n' "$X"
  elif [ -e "$f" ]; then tail -n "$7" "$f"; else printf 'STUB PANE %s\n' "$X"; fi ;;
"agent send-keys")
  [ ! -e "$T/keys.after" ] || mv "$T/keys.after" "$T/pane.txt"
  echo '{"result":{}}' ;;
"pane send-keys")
  [ ! -e "$T/pane.after" ] || [ "${*: -1}" != enter ] || mv "$T/pane.after" "$T/pane.txt"
  echo '{"result":{}}' ;;
"agent wait")
  if [[ " $* " == *" --until "* ]] && [ -e "$T/resume_result" ]; then
    printf 'RESULT FILE %s\n' "$X" > "$(jq -r .result.root_pane.cwd "$T/tc.json")/result.md"
  fi
  echo '{"result":{}}' ;;
*) echo '{"result":{}}' ;;
esac
EOF
cat > "$tmp/bin/ssh" <<'EOF'
#!/usr/bin/env bash
T=$STUB_T
n=$(cat "$T/n_ssh" 2>/dev/null || echo 0); n=$((n+1)); echo $n > "$T/n_ssh"
( IFS=$'\t'; printf '%s\n' "$*" >> "$T/ssh" )
printf 'ssh\n' >> "$T/order"
if [ -n "${STUB_SSH_RC:-}" ] && [[ "$*" == *"${STUB_SSH_ON:-}"* ]]; then [ -n "${STUB_SSH_QUIET:-}" ] || echo 'ssh: stub failure' >&2; exit "$STUB_SSH_RC"; fi
while [ $# -gt 0 ] && [ "$1" != -- ]; do shift; done
shift 2
c="$*"
[ -z "${STUB_SSH_EXEC:-}" ] || exec bash -c "$c"
case "$c" in
*st-pr-wait*) exit 1 ;;
*"worktree add -q -b "*) set -- $c; while [ "$1" != -b ]; do shift; done; jq -c --arg p "$3" --arg b "$2" '. + [{path:$p,branch:$b,is_linked_worktree:true}]' "$T/wt.json" > "$T/wt.new" && mv "$T/wt.new" "$T/wt.json" ;;
"cd "*" && pwd") d=${c#cd }; d=${d% && pwd}; printf '%s\n' "${d/#\~//stubhome}" ;;
*"cat > "*) cat > "$T/ssh_in.$n" ;;
*"cat -- "*result.md) printf 'RESULT FILE %s\n' "$(cat "$T/x")" ;;
"test -f "*) [ -e "$T/ssh_has_result" ] ;;
*"head -n 1 -- "*".stratum/worker") [ -e "$T/rmarker" ] && cat "$T/rmarker" ;;
*"cat -- "*".stratum/git-guard.json") if [ -e "$T/rguard" ]; then cat "$T/rguard"; else p=${c##*cat -- }; jq -c --arg p "${p%/.stratum/git-guard.json}" 'first(.[] | select(.path == $p)) | {commit:"auto",branch}' "$T/wt.json"; fi ;;
esac
EOF
cat > "$tmp/bin/git" <<'EOF'
#!/usr/bin/env bash
T=$STUB_T
if [ "$1" = fetch ]; then ( IFS=$'\t'; printf 'ENV=%s\t%s\n' "${GIT_SSH_COMMAND:-}" "$*" >> "$T/gitlog" ); exit 0; fi
if [ "${STUB_GIT_FAIL:-}" = list ] && [ "$3" = worktree ] && [ "$4" = list ]; then echo 'fatal: stub list refused' >&2; exit 128; fi
if [ "${STUB_GIT_FAIL:-}" = lstree ] && [ "$2" = ls-tree ]; then echo 'fatal: stub ls-tree refused' >&2; exit 128; fi
if [ "$1" = -C ] && [ "$3" = worktree ] && [ "$4" = add ] && [ "$5" = -q ] && [ "$6" = -b ]; then
  ( IFS=$'\t'; printf '%s\n' "$*" >> "$T/gitlog" )
  printf 'worktree add\n' >> "$T/order"
  case ${STUB_GIT_FAIL:-} in add) echo 'fatal: stub git refused' >&2; exit 128 ;; add255) echo 'fatal: stub git refused 255' >&2; exit 255 ;; esac
  p=$8 b=$7
  case "$p" in "$T"/*) ;; *) echo "stub git: path outside the test dir: $p" >&2; exit 97 ;; esac
  ! "$STUB_REAL_GIT" -C "$2" rev-parse -q --verify "refs/heads/$b" >/dev/null 2>&1 || { echo "fatal: a branch named '$b' already exists" >&2; exit 255; }
  [ ! -e "$p" ] || { echo "fatal: '$p' already exists" >&2; exit 128; }
  case "${STUB_WT_LINK:-}" in
    stratum) mkdir -p "$p" && ln -s "$T/outside-dir" "$p/.stratum" ;;
    brief) mkdir -p "$p/.stratum" && ln -s "$T/outside.txt" "$p/brief.md" ;;
    guard) mkdir -p "$p/.stratum" && ln -s "$T/outside.json" "$p/.stratum/git-guard.json" ;;
    result) mkdir -p "$p/.stratum" && ln -s "$T/outside.txt" "$p/result.md" ;;
    resultfile) mkdir -p "$p/.stratum" && printf 'TRACKED RESULT\n' > "$p/result.md" ;;
    brieffile) mkdir -p "$p/.stratum" && printf 'TRACKED BRIEF\n' > "$p/brief.md" ;;
    marker) mkdir -p "$p/.stratum" && ln -s "$T/outside.txt" "$p/.stratum/worker" ;;
    markerfile) mkdir -p "$p/.stratum" && printf 'TRACKED MARKER\n' > "$p/.stratum/worker" ;;
    models) mkdir -p "$p/.stratum" && ln -s "$T/outside.json" "$p/.stratum/models.json" ;;
    modelsfile) mkdir -p "$p/.stratum" && printf 'TRACKED MODELS\n' > "$p/.stratum/models.json" ;;
    *) mkdir -p "$p/.stratum" ;;
  esac
  jq -c --arg p "$p" --arg b "$b" '. + [{path:$p,branch:$b,is_linked_worktree:true}]' "$T/wt.json" > "$T/wt.new" && mv "$T/wt.new" "$T/wt.json"
  exit 0
fi
if [ "$1" = -C ] && [ "$3" = worktree ] && [ "$4" = remove ]; then
  ( IFS=$'\t'; printf '%s\n' "$*" >> "$T/gitlog" )
  [ "${STUB_GIT_FAIL:-}" != remove ] || { echo 'fatal: stub remove refused' >&2; exit 1; }
  case "$5" in "$T"/*) rm -rf "$5" ;; *) echo "stub git: path outside the test dir: $5" >&2; exit 97 ;; esac
  exit 0
fi
if [ "$1 $2" = "remote get-url" ]; then
  [ "$*" = "remote get-url --push --all origin" ] || { echo "stub git: unexpected $*" >&2; exit 3; }
  [ -z "${STUB_NO_ORIGIN:-}" ] || { echo "error: No such remote 'origin'" >&2; exit 2; }
  printf 'https://stub.example/a.git\nssh://git@stub.example%s.git\n' "$PWD"
  exit 0
fi
if [ "$1" = -C ] && [ "$3" = branch ] && [ "$4" = -D ]; then
  ( IFS=$'\t'; printf '%s\n' "$*" >> "$T/gitlog" )
  exit 0
fi
exec "$STUB_REAL_GIT" "$@"
EOF
cat > "$tmp/bin/sleep" <<'EOF'
#!/usr/bin/env bash
( IFS=$'\t'; printf 'sleep\t%s\n' "$*" >> "$STUB_T/calls" )
EOF
cat > "$tmp/bin/timeout" <<'EOF'
#!/usr/bin/env bash
( IFS=$'\t'; printf '%s\n' "$*" > "$STUB_T/timeout_args" )
if [ "$1" = -k ]; then shift 2; fi
shift
exec "$@"
EOF
cat > "$tmp/bin/date" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = +%s ] && [ $# = 1 ] && [ -n "${ST_FAKE_NOW:-}" ]; then echo "$ST_FAKE_NOW"; exit 0; fi
exec "$STUB_REAL_DATE" "$@"
EOF
chmod +x "$tmp/bin/herdr" "$tmp/bin/ssh" "$tmp/bin/git" "$tmp/bin/sleep" "$tmp/bin/timeout" "$tmp/bin/date"
STUB_REAL_GIT=$(command -v git)
STUB_REAL_DATE=$(command -v date)
export STUB_T="$tmp" STUB_REAL_GIT STUB_REAL_DATE
sc="$tmp/stubcheck"; mkdir -p "$sc"; : > "$sc/x"; for f in ws tabs panes; do echo '[]' > "$sc/$f.json"; done
STUB_T=$sc "$tmp/bin/herdr" workspace create --cwd /x --label L --no-focus > /dev/null
STUB_T=$sc "$tmp/bin/herdr" tab rename "$(jq -r .result.tab.tab_id "$sc/tc.json" 2>/dev/null)" worker-z > /dev/null
check "STUB workspace create writes tc.json with root_pane.cwd /x, tab rename sets worker-z on a tab in the new workspace" '[ "$(jq -r .result.root_pane.cwd "$sc/tc.json" 2>/dev/null)" = /x ] && jq -e --slurpfile c "$sc/tc.json" "any(.[]; .label == \"worker-z\" and .workspace_id == \$c[0].result.workspace.workspace_id)" "$sc/tabs.json" > /dev/null'

cat > "$tmp/bin/claude" <<'EOF'
#!/usr/bin/env bash
T=$STUB_T
printf '%s\n' "$@" > "$T/claude_args"
bp=$(sed -E 's/.*[;:] read (.*) first and follow it\.?$/\1/' <<<"$2")
printf '%s\n' "$bp" > "$T/brief.path"
printf '%s\n' "$PWD" > "$T/claude_pwd"
cp "$bp" "$T/brief.copy" 2>/dev/null
turns=$((RANDOM % 20 + 1)); cost="0.0$RANDOM"
printf '%s\n%s\n' "$turns" "$cost" > "$T/claude_nums"
case "${STUB_CLAUDE:-}" in
slow) exit 124 ;;
killed) exit 137 ;;
commitslow) git -c user.name=t -c user.email=t@t commit -q --allow-empty -m worker; exit 124 ;;
errturns) jq -nc --argjson n "$turns" --argjson c "$cost" --arg r "ERRTURNS $(cat "$T/x")" '{type:"result",subtype:"error_max_turns",is_error:true,num_turns:$n,total_cost_usd:$c,session_id:"stubsession",result:$r}'; exit 1 ;;
commit) git -c user.name=t -c user.email=t@t commit -q --allow-empty -m worker ;;
commitjunk) git -c user.name=t -c user.email=t@t commit -q --allow-empty -m worker; echo 'not json at all'; exit 0 ;;
junk) echo 'not json at all'; exit 0 ;;
esac
jq -nc --argjson n "$turns" --argjson c "$cost" --arg r "HEADLESS $(cat "$T/x")" '{type:"result",subtype:"success",is_error:false,num_turns:$n,total_cost_usd:$c,session_id:"stubsession",result:$r}'
[ "${STUB_CLAUDE:-}" != okfail ] || exit 1
EOF
chmod +x "$tmp/bin/claude"
cat > "$tmp/bin/gh" <<'EOF2'
#!/usr/bin/env bash
( IFS=$'\t'; printf '%s\n' "$*" >> "$STUB_T/gh_calls" )
if [ -n "${STUB_GH_FAIL:-}" ]; then echo 'gh: stub failure' >&2; exit 1; fi
if [ -n "${STUB_PR_OPEN:-}" ]; then echo 1; else echo 0; fi
EOF2
chmod +x "$tmp/bin/gh"
for b in herdr ssh git sleep timeout claude gh; do
  found=$(PATH="$tmp/bin:$PATH" command -v $b)
  if [ "$found" != "$tmp/bin/$b" ]; then echo "FAIL stub $b is first on PATH: found $found"; exit 1; fi
done

repo="$tmp/repo"
mkdir -p "$repo/.stratum"
git -C "$repo" init -q
printf '{}\n' > "$repo/.stratum/state.json"
mkdir -p "$repo/src" "$repo/tests"; : > "$repo/src/keep"; : > "$repo/tests/keep"
git -C "$repo" add .stratum/state.json src/keep tests/keep
printf '.stratum/models.json\n' >> "$repo/.git/info/exclude"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m first
git -C "$repo" remote add origin https://github.com/stub/stub.git
sha=$(git -C "$repo" rev-parse HEAD)

task="$tmp/task.md"
roster="$tmp/roster"
rules="$tmp/rules"
testcmd='bash tests/test_demo.sh'
lane=st-build
printf 'worker-t004\tlocal\trepo-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$roster"
printf '%s\n' \
  '1. Commit each finished unit yourself, exact paths only. Never commit brief.md, result.md, an .env file, a secret, a key, graphify-out/, .stratum/handoff.md, .stratum/git-guard.json, .stratum/worker or .stratum/approve/, and never write in .stratum/approve/.' \
  "2. Before you build on a teammate's work, merge its branch: \`git log <branch>\`, \`git merge <branch>\`. A teammate on another machine shares no commits with you: send it messages only, and do not build on its work." \
  '3. Ask a teammate by name: on your machine, SendMessage to its name; on another machine, `herdr --machine <label> agent prompt <name> "<text>"`, with `<label>` from `herdr machine list` on your machine.' \
  '4. Never merge into the base branch and never push. Merging a teammate'"'"'s branch into your own (rule 2) is fine. When your task says to run /stratum:st-pr, run it: it pushes your branch, opens the PR, and pushes its own fixes to your branch. Those are the only pushes allowed. The orchestrator reviews every branch and is the only one who merges into the base. Run each push as a Bash command of its own, with nothing before or after it.' \
  '5. Commit from the worktree root with `git add <path> <path> && git commit -m '"'"'<subject>'"'"' -m '"'"'<body>'"'"'`. Use no `cd`, no `git -C`, no pipe, no shell variable, no `$(...)`, no heredoc and no `-F` file: the orchestrator approves only this form. The message follows `agents/st-git.md` step 6 in the Stratum plugin, with no `Co-Authored-By`. Run `git status --short` first: if a file outside this commit is already staged, end the command with ` -- <path> <path>`, the same paths, so that file stays out. Only to finish a merge of rule 2, leave that end out: git refuses it there. For a deleted or renamed file, or a path with special characters, follow `skills/st/commit.md` in the plugin. After the commit, check its files with `git log -1 --name-status`.' > "$rules"
P="/goal Condition, judged only on what this conversation shows after this /goal was set: \`$testcmd\` exits 0, the change is committed on branch repo-t004, result.md is written, and each task of the newest round of brief.md is done or is named on the Open line of result.md as given to the orchestrator by brief.md. The newest round runs from the first line of brief.md to the next line that starts with \`## Round \` or \`# Brief:\`, or to the end of the file; tasks of earlier rounds do not count. Start step, not part of the condition: read brief.md in this folder first and follow it."
sargs=(T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$roster")

reset() { : > "$tmp/calls"; : > "$tmp/gh_calls"; }
states() { rm -f "$tmp/n_get"; printf '%s\n' "$@" > "$tmp/states"; }
fresh() {
  rm -rf "$tmp"/repo-worker-* "$tmp"/rrepo-worker-* "$tmp"/repo-t00* "$tmp"/repo-9* "$tmp"/repo-autonomous_sessions "$tmp"/repo-fix_* "$tmp"/repo-real_* "$tmp"/repo-abc* "$tmp"/parasat-* "$tmp"/myrepo-* "$tmp"/rrepo-t00* "$tmp/rmarker" "$tmp/rguard" "$tmp"/n_* "$tmp/closed" "$tmp/resume_result" "$tmp/tc.json" "$tmp/s2" "$tmp/pane.txt" "$tmp/pane.after" "$tmp/keys.after" "$tmp/pane.prompt" "$tmp"/pane.worker-*.txt "$tmp/swap.after" "$tmp/swap.at" "$tmp/made" "$tmp/order"
  printf 'x%s\n' "$RANDOM$RANDOM" > "$tmp/x"
  printf 'TASK BODY %s\nOwns: `src/a.py`.\n' "$(cat "$tmp/x")" > "$task"
  jq -nc '[{workspace_id:"w1P",label:"orchestrator"},{workspace_id:"stubDecoyWS",label:"notaworker"},{workspace_id:"stubMainWS",label:"main"}]' > "$tmp/ws.json"
  jq -nc '[{tab_id:"w1P:t1",label:"orchestrator",workspace_id:"w1P"},{tab_id:"stubDecoyWS:t1",label:"notaworker",workspace_id:"stubDecoyWS"},{tab_id:"stubMainWS:t1",label:"main",workspace_id:"stubMainWS"}]' > "$tmp/tabs.json"
  jq -nc '[{path:"/stub/decoy",branch:"notaworker",open_workspace_id:"stubDecoyWS"},{path:"~/proj",branch:"main",is_linked_worktree:false,open_workspace_id:"stubMainWS"}]' > "$tmp/wt.json"
  echo '[]' > "$tmp/agents.json"
  echo '[]' > "$tmp/panes.json"
  states working
  reset
  : > "$tmp/gitlog"
}
run() {
  out=$(cd "${RUNDIR:-$repo}" && PATH="$tmp/bin:$PATH" HERDR_ENV="${HENV-1}" HERDR_PANE_ID=w1P:p1 HERDR_TAB_ID=w1P:t1 HERDR_WORKSPACE_ID="${HWS-w1P}" env ${NOENV:+-u HERDR_ENV} -u CLAUDE_PROJECT_DIR "$@" 2>&1); rc=$?
}
mk() { fresh; run bash "$script" start "${sargs[@]}"; reset; }
nroster="$tmp/nroster"
nrun() { local b=$1; shift; printf 'worker-t004\tlocal\t%s\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' "$b" > "$nroster"; run bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$nroster" "$@"; }
wsid() { jq -r .result.tab.workspace_id "$tmp/tc.json"; }
tabid() { jq -r .result.tab.tab_id "$tmp/tc.json"; }
pane() { jq -r .result.root_pane.pane_id "$tmp/tc.json"; }
wt() { jq -r .result.root_pane.cwd "$tmp/tc.json"; }
rnd() { cat "$tmp/x"; }
cnt() { grep -cP "$1" "$tmp/calls"; }
hasline() { grep -qxF "$(printf "$@")" <<<"$out"; }
hascall() { grep -qxF "$(printf "$@")" "$tmp/calls"; }
shash() { awk -F'\t' '$1=="screen"{print $2; exit}' <<<"$out"; }
ghascall() { grep -qxF -- "$(printf -- "$@")" "$tmp/gitlog"; }
lazypane() { awk -F'\t' '$1=="pane"{print $2; exit}' "$tmp/made" 2>/dev/null; }
addtab() { jq -c --arg t "$1" --arg l "$2" --arg w "$3" '. + [{tab_id:$t,label:$l,workspace_id:$w}]' "$tmp/tabs.json" > "$tmp/tabs.new" && mv "$tmp/tabs.new" "$tmp/tabs.json"; }
addagent() { jq -c --arg n "$1" --arg p "$2" --arg t "$3" --arg w "$4" '. + [{name:$n,pane_id:$p,tab_id:$t,workspace_id:$w,agent_status:"idle"}]' "$tmp/agents.json" > "$tmp/agents.new" && mv "$tmp/agents.new" "$tmp/agents.json"; }
never() {
  ! grep -qx BARE "$tmp/calls" && ! grep -qP '(^|\t)w1P:(t1|p1)(\t|$)' "$tmp/calls" &&
  awk -F'\t' '{ for (i = 1; i <= NF; i++) if ($i ~ /w1P/) { ok = ($i ~ /^w1P:[tp][0-9]+$/ && $i != "w1P:t1" && $i != "w1P:p1") || ($i == "w1P" && $(i - 1) == "--workspace" && (($1 == "tab" && ($2 == "create" || $2 == "list")) || ($1 == "pane" && $2 == "list"))); if (!ok) bad = 1 } } END { exit bad }' "$tmp/calls" &&
  ! grep -qP '^workspace\tclose\t.*w1P' "$tmp/calls" &&
  ! grep -qP '(^|\t)(--current|--session|--remote|--trust-repository|--group|--machine)(\t|$)' "$tmp/calls" &&
  ! grep -qP '^(pane\tclose|worktree\tremove|server\t|machine\t(reconnect|add|remove|enable|disable)(\t|$))' "$tmp/calls" &&
  [ "$(cnt '^tab\tclose\t')" = "$1" ] && [ "$(cnt '^agent\tprompt\t')" = "$2" ] && [ "$(cnt '^workspace\tclose\t')" = "${3:-0}" ]
}
nopane() { ! grep -q 'STUB PANE' <<<"$out"; }
fwo() { [ "$(grep -P '^(tab\tlist|pane\tlist|worktree\tlist|agent\tprompt)(\t|$)' "${1:-$tmp/calls}" | cut -f1-2)" = "$(printf 'tab\tlist\npane\tlist\nworktree\tlist\nagent\tprompt')" ]; }
nb=$'\xc2\xa0'
rule=$(printf '─%.0s' {1..40})
unsentpane() { printf '%s\n' '' "$rule" "❯$nb$P" "$rule" '  [PONYTAIL]' '  ⏵⏵ auto mode on (shift+tab to cycle)'; }
sentpane() { printf '%s\n' "❯$nb$P" '● Working on it.' "$rule" "❯$nb" "$rule" '  ⏵⏵ auto mode on (shift+tab to cycle)'; }
dialogpane() { printf '%s\n' ' ☐ Worker folder' '│ Which folder holds the brief.md?' '❯ 1. Newest brief.md folder (Recommended)' '     I pick the newest one.' '  2. I will type the path' '  3. Type something.' "$rule" '  4. Chat about this' 'Enter to select · ↑/↓ to navigate · Esc to cancel'; }
qhash() { awk '{ print } /Enter to select/ { exit }' "$1" | tail -n 15 | sha256sum | cut -c1-12; }
mqhash() { awk '{ print } /↑\/↓ to navigate( · ←\/→ to switch)? · enter to select · esc to cancel/ { exit }' "$1" | tail -n 15 | sha256sum | cut -c1-12; }
paneshown() { grep -qxF 'pane text:' <<<"$out" && grep -qxF "STUB PANE $(rnd)" <<<"$out"; }

prej() {
  local ph=$2
  check "$1 exit 1" '[ $rc = 1 ]'
  check "$1 one line, the phrase" '[ "$(printf "%s\n" "$out" | grep -c .)" = 1 ] && [ "$out" = "$ph" ]'
  check "$1 no herdr call" '[ ! -s "$tmp/calls" ]'
}

s1() {
  fresh; run bash "$1" start "${sargs[@]}"
  local b pr sd; b="$(wt)/brief.md"; pr=$(cd "$(dirname "$1")/.." && pwd); sd=$(dirname "$1")
  check "S1 exit 0" '[ $rc = 0 ]'
  check "S1 one git worktree add from the main checkout, base is HEAD" '[ "$(grep -c . "$tmp/gitlog")" = 1 ] && ghascall "-C\t%s\tworktree\tadd\t-q\t-b\trepo-t004\t%s\t%s" "$repo" "$tmp/repo-t004" "$sha"'
  check "S1 one workspace create, one rename, no tab create, one split, lazygit, no Dev Servers or VM" '[ "$(cnt "^workspace\tcreate\t")" = 1 ] && hascall "workspace\tcreate\t--cwd\t%s\t--label\torchestrator / T004\t--no-focus" "$tmp/repo-t004" && [ "$(cnt "^tab\trename\t")" = 1 ] && hascall "tab\trename\t%s\tworker-t004" "$(tabid)" && [ "$(cnt "^tab\tcreate\t")" = 0 ] && [ "$(cnt "^pane\tsplit\t")" = 1 ] && hascall "pane\tsplit\t%s\t--direction\tright\t--cwd\t%s\t--no-focus" "$(pane)" "$(wt)" && hascall "pane\trun\t%s\tlazygit" "$(lazypane)" && ! grep -qP "Dev Servers|\tVM(\t|\$)" "$tmp/calls"'
  check "S1 brief has the task text" 'grep -qxF "TASK BODY $(rnd)" "$b"'
  check "S1 brief heading, test, lane, branch, machine, result path" 'grep -qxF "# Brief: worker-t004" "$b" && grep -qxF -- "- Test command: \`$testcmd\`" "$b" && grep -qxF -- "- Lane: $lane. If it names a skill, start it with the Skill tool. Run only task T004; skip every other task, ticked or not." "$b" && grep -qxF -- "- Branch: repo-t004" "$b" && grep -qxF -- "- Your machine: local. \`local\` is the orchestrator'"'"'s machine." "$b" && grep -qxF -- "- Result file: $(wt)/result.md" "$b"'
  check "S1 brief holds the whole B1 line" 'grep -qxF -- "- Test lock: if your task is marked [lock], run its test command as \`bash <plugin root>/scripts/st-lock.sh -- bash -c '\''<test command>'\''\`, with the plugin root of the Stratum plugin, as a Bash call with timeout 600000 ms. Never write a wait loop of your own. On \`lock: waited ... ran nothing\` (exit 75), run the same command again, at most 2 more times. A lock timeout is not a try. After the third timeout, stop and report the line." "$b"'
  check "S1 brief names the plugin root" 'grep -qxF -- "- Plugin root: $pr" "$b"'
  check "S1 brief order: Model, then Plugin root, then Your machine" 'mo=$(grep -n "^- Model: " "$b" | cut -d: -f1) && po=$(grep -n "^- Plugin root: " "$b" | cut -d: -f1) && yo=$(grep -n "^- Your machine: " "$b" | cut -d: -f1) && [ "$mo" -lt "$po" ] && [ "$po" -lt "$yo" ]'
  check "S1 brief has every roster row" 'grep -qxF "| worker-t004 | local | repo-t004 | T004 |" "$b" && grep -qxF "| worker-t005 | local | worker-t005 | T005 |" "$b"'
  check "S1 brief has the five team rules" '[ "$(grep -cxFf "$rules" "$b")" = 5 ]'
  check "S1 brief rule 1 is the whole B2 line" 'grep -qxF -- "1. Commit each finished unit yourself, exact paths only. Never commit brief.md, result.md, an .env file, a secret, a key, graphify-out/, .stratum/handoff.md, .stratum/git-guard.json, .stratum/worker or .stratum/approve/, and never write in .stratum/approve/." "$b"'
  check "S1 brief has the advisor block only when st-advisor.sh is next to the script" '[ -f "$b" ] && if [ -f "$sd/st-advisor.sh" ]; then grep -qxF "## Advisor" "$b"; else ! grep -q "^## Advisor" "$b"; fi'
  check "S1 git-guard.json in the worktree is auto with the worker branch" '[ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"repo-t004\"}")" ] && [ "$(grep -c . "$(wt)/.stratum/git-guard.json")" = 1 ]'
  check "S1 repo has no git-guard.json and is unchanged" '[ ! -e "$repo/.stratum/git-guard.json" ] && [ -z "$(git -C "$repo" status --porcelain)" ]'
  check "S1 one agent start, args after -- are exactly the permission mode and name" '[ "$(cnt "^agent\tstart\t")" = 1 ] && hascall "agent\tstart\tworker-t004\t--kind\tclaude\t--pane\t%s\t--timeout\t120000\t--\t--permission-mode\tauto\t-n\tworker-t004" "$(pane)"'
  check "S1 one agent prompt with P" 'hascall "agent\tprompt\tworker-t004\t%s\t--wait\t--until\tworking\t--until\tblocked\t--timeout\t30000" "$P"'
  check "S1 worker line, ids from the stub log" 'hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)"'
  check "S1 state line" 'hasline "state\tworking\tworker-t004\t%s" "$(pane)"'
  check "S1 never-list, one prompt, no close, no pane text" 'never 0 1 && nopane'
}
s1 "$script"

fresh
printf '{"force_push":"deny","branch":"main"}\n' > "$repo/.stratum/git-guard.json"
run bash "$script" start "${sargs[@]}"
check "S1b exit 0" '[ $rc = 0 ]'
check "S1b worker git-guard.json merges the repo file with commit auto and overwrites its branch with the worker branch" '[ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n "{force_push:\"deny\",commit:\"auto\",branch:\"repo-t004\"}")" ] && [ "$(grep -c . "$(wt)/.stratum/git-guard.json")" = 1 ]'
check "S1b repo git-guard.json is unchanged" '[ "$(cat "$repo/.stratum/git-guard.json")" = "{\"force_push\":\"deny\",\"branch\":\"main\"}" ]'
rm -f "$repo/.stratum/git-guard.json"

fresh
: > "$repo/.stratum/git-guard.json"
run bash "$script" start "${sargs[@]}"
check "S1c exit 0" '[ $rc = 0 ]'
check "S1c empty repo git-guard.json gives a worker guard file of exactly commit auto and the worker branch" '[ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"repo-t004\"}")" ]'
rm -f "$repo/.stratum/git-guard.json"

fresh
mkdir "$tmp/s2"
cp "$script" "$tmp/s2/st-worker.sh" 2>/dev/null
: > "$tmp/s2/st-advisor.sh"
run bash "$tmp/s2/st-worker.sh" start "${sargs[@]}"
check "S2 exit 0" '[ $rc = 0 ]'
check "S2 brief has the advisor block" 'grep -qxF "## Advisor" "$(wt)/brief.md" && grep -qxF "The Codex advisor is installed (\`scripts/st-advisor.sh\` in the Stratum plugin). At each advisor point your lane names, run it and follow its verdict." "$(wt)/brief.md"'
check "S2 never-list" 'never 0 1'

fresh
STUB_FAIL="agent start" STUB_FAIL_CODE=agent_not_ready run bash "$script" start "${sargs[@]}"
check "S3 exit 4" '[ $rc = 4 ]'
check "S3 worker line with ids" 'hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)"'
check "S3 state blocked, pane text, the stub pane text" 'hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && paneshown'
check "S3 pane read call, no agent prompt" 'hascall "agent\tread\tworker-t004\t--source\trecent-unwrapped\t--lines\t40" && never 0 0'
reset
run bash "$script" goal T004 --test "$testcmd"
check "S3 goal exit 0" '[ $rc = 0 ]'
check "S3 goal sends exactly one agent prompt with P" 'hascall "agent\tprompt\tworker-t004\t%s\t--wait\t--until\tworking\t--until\tblocked\t--timeout\t30000" "$P" && never 0 1'
check "S3 goal finds the worker first: tab list, pane list, worktree list, then agent prompt" 'fwo'

fresh
STUB_GIT_FAIL=add run bash "$script" start "${sargs[@]}"
check "S4 exit 1" '[ $rc = 1 ]'
check "S4 stopped line with the git message" 'grep -q "^stopped: .*stub git refused" <<<"$out"'
check "S4 worker line has - ids" 'hasline "worker\tworker-t004\tlocal\t-\t-\t-\t-"'
check "S4 no workspace create, no undo, no agent start, no prompt" '[ "$(cnt "^workspace\tcreate\t")" = 0 ] && [ "$(cnt "^agent\tstart\t")" = 0 ] && ! grep -qP "worktree\tremove|branch\t-D" "$tmp/gitlog" && never 0 0'

fresh; mkdir "$tmp/repo-t004"
run bash "$script" start "${sargs[@]}"
check "S4b folder exists: exit 1, the already-exists stop line, worker line with -, no git worktree add, no workspace create" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: %s already exists" "$tmp/repo-t004" && hasline "worker\tworker-t004\tlocal\t-\t-\t-\t-" && [ ! -s "$tmp/gitlog" ] && [ "$(cnt "^workspace\tcreate\t")" = 0 ] && never 0 0'

fresh
STUB_FAIL="agent prompt" STUB_FAIL_CODE=agent_prompt_stalled run bash "$script" start "${sargs[@]}"
check "S5 exit 1" '[ $rc = 1 ]'
check "S5 stopped line" 'grep -q "^stopped: .*stub refused" <<<"$out"'
check "S5 worker line with ids" 'hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)"'
check "S5 one prompt only, nothing closed" 'never 0 1'

fresh; unsentpane > "$tmp/pane.txt"; sentpane > "$tmp/pane.after"
STUB_FAIL="agent prompt" STUB_FAIL_CODE=agent_prompt_stalled run bash "$script" start "${sargs[@]}"
check "S5b stalled prompt in the box: one Enter, no second paste, exit 0, state working" '[ $rc = 0 ] && [ "$(cnt "^pane\tsend-keys\t$(pane)\tenter$")" = 1 ] && [ "$(cnt "^agent\tsend-keys\t[^\t]*\tenter$")" = 0 ] && never 0 1 && hasline "state\tworking\tworker-t004\t%s" "$(pane)"'
fresh; unsentpane > "$tmp/pane.txt"
STUB_FAIL="agent prompt" STUB_FAIL_CODE=agent_prompt_stalled run bash "$script" start "${sargs[@]}"
check "S5c prompt still in the box after the Enter: exit 7, worker line, state unsent, pane text" '[ $rc = 7 ] && [ "$(cnt "^pane\tsend-keys\t$(pane)\tenter$")" = 1 ] && [ "$(cnt "^agent\tsend-keys\t[^\t]*\tenter$")" = 0 ] && never 0 1 && hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)" && hasline "state\tunsent\tworker-t004\t%s" "$(pane)" && grep -qxF "pane text:" <<<"$out"'

fresh
addtab "stubDecoyWS:t9" worker-t004 stubDecoyWS
run bash "$script" start "${sargs[@]}"
check "S6 exit 1" '[ $rc = 1 ]'
check "S6 one line, already exists" '[ "$out" = "A worker worker-t004 already exists." ]'
check "S6 only tab list calls, no git worktree add" '[ "$(cnt "^tab\tlist(\t|\$)")" -ge 1 ] && [ "$(cnt "^tab\tlist(\t|\$)")" = "$(grep -c . "$tmp/calls")" ] && [ ! -s "$tmp/gitlog" ] && never 0 0'

fresh
STUB_FAIL="agent prompt" STUB_FAIL_CODE=agent_blocked run bash "$script" start "${sargs[@]}"
check "S7 exit 4" '[ $rc = 4 ]'
check "S7 worker line with ids" 'hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)"'
check "S7 state blocked, pane text, the stub pane text" 'hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && paneshown'
check "S7 one prompt only, nothing closed" 'never 0 1'
reset
run bash "$script" goal T004 --test "$testcmd"
check "S7 goal exit 0, exactly one prompt" '[ $rc = 0 ] && never 0 1'
check "S7 goal finds the worker first: tab list, pane list, worktree list, then agent prompt" 'fwo'

fresh; states idle
run bash "$script" start "${sargs[@]}"
check "S8 exit 0" '[ $rc = 0 ]'
check "S8 agent get idle prints state working, no idle" 'hasline "state\tworking\tworker-t004\t%s" "$(pane)" && ! grep -q idle <<<"$out"'

fresh
git -C "$repo" worktree add -q "$tmp/repo-feat" -b feat
git -C "$tmp/repo-feat" -c user.name=t -c user.email=t@t commit -q --allow-empty -m feat
featsha=$(git -C "$tmp/repo-feat" rev-parse HEAD)
printf '{"force_push":"deny"}\n' > "$tmp/repo-feat/.stratum/git-guard.json"
repo="$tmp/repo-feat" run bash "$script" start "${sargs[@]}"
check "S10 exit 0" '[ $rc = 0 ]'
check "S10 git worktree add from the main checkout, base is the linked worktree HEAD" '[ "$featsha" != "$sha" ] && [ "$(grep -c . "$tmp/gitlog")" = 1 ] && ghascall "-C\t%s\tworktree\tadd\t-q\t-b\trepo-t004\t%s\t%s" "$repo" "$tmp/repo-t004" "$featsha"'
check "S10 guard file read from the linked worktree" '[ ! -e "$repo/.stratum/git-guard.json" ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n "{force_push:\"deny\",commit:\"auto\",branch:\"repo-t004\"}")" ]'
check "S10 never-list, one prompt" 'never 0 1'
git -C "$repo" worktree remove --force "$tmp/repo-feat"
git -C "$repo" branch -q -D feat

startcall() { printf 'agent\tstart\tworker-t004\t--kind\tclaude\t--pane\t%s\t--timeout\t120000\t--\t--permission-mode\tauto\t-n\tworker-t004' "$(pane)"; }
busylog() { local i; for ((i = 1; i <= $1; i++)); do printf '%s\nsleep\t1\n' "$(startcall)"; done; startcall; }
fresh
STUB_BUSY=3 run bash "$script" start "${sargs[@]}"
check "S11 exit 0" '[ $rc = 0 ]'
check "S11 four agent start calls with the same argv, a sleep 1 after each busy one" '[ "$(grep -P "^(agent\tstart|sleep)\t" "$tmp/calls")" = "$(busylog 3)" ]'
check "S11 then one agent prompt" '[ "$(grep -P "^(agent\tstart|sleep|agent\tprompt)\t" "$tmp/calls" | tail -1 | cut -f1,2)" = "$(printf "agent\tprompt")" ] && never 0 1'
check "S11 worker and state lines" 'hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)" && hasline "state\tworking\tworker-t004\t%s" "$(pane)"'

fresh
STUB_FAIL="agent start" STUB_FAIL_CODE=agent_pane_busy run bash "$script" start "${sargs[@]}"
check "S11b exit 1" '[ $rc = 1 ]'
check "S11b exactly 10 agent start calls, 9 sleep 1" '[ "$(cnt "^agent\tstart\t")" = 10 ] && [ "$(cnt "^sleep\t1\$")" = 9 ] && [ "$(grep -P "^(agent\tstart|sleep)\t" "$tmp/calls")" = "$(busylog 9)" ]'
check "S11b stopped line with the stub agent_pane_busy line" 'grep -qxF "stopped: {\"error\":{\"code\":\"agent_pane_busy\",\"message\":\"stub refused\"}}" <<<"$out"'
check "S11b worker line with ids" 'hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)"'
check "S11b no agent prompt, nothing closed" 'never 0 0'

mkdir -p "$tmp/outside-dir"
printf 'OUTSIDE TXT\n' > "$tmp/outside.txt"
printf '{"outside":true}\n' > "$tmp/outside.json"
printf 'KEEP\n' > "$tmp/outside-dir/keep"
snap() { ls -A "$tmp/outside-dir"; cat "$tmp/outside.txt" "$tmp/outside.json" "$tmp/outside-dir/keep"; }
before=$(snap)
for k in brief:brief.md stratum:.stratum guard:.stratum/git-guard.json result:result.md models:.stratum/models.json; do
  fresh
  STUB_WT_LINK=${k%%:*} run bash "$script" start "${sargs[@]}"
  check "S12 ${k%%:*} exit 1" '[ $rc = 1 ]'
  check "S12 ${k%%:*} one stopped line naming the symlink" '[ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: %s is a symlink" "$(wt)/${k#*:}"'
  check "S12 ${k%%:*} worker line with ids" 'hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)"'
  check "S12 ${k%%:*} no agent start, no prompt" '[ "$(cnt "^agent\tstart\t")" = 0 ] && never 0 0'
  check "S12 ${k%%:*} outside targets unchanged" '[ "$(snap)" = "$before" ]'
done

for k in brieffile:brief.md:BRIEF resultfile:result.md:RESULT; do
  fresh
  STUB_WT_LINK=${k%%:*} run bash "$script" start "${sargs[@]}"
  f=${k#*:}; f=${f%%:*}
  check "S12b ${k%%:*} exit 1" '[ $rc = 1 ]'
  check "S12b ${k%%:*} one stopped line: already exists" '[ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: %s already exists" "$(wt)/$f"'
  check "S12b ${k%%:*} no agent start, no prompt" '[ "$(cnt "^agent\tstart\t")" = 0 ] && never 0 0'
  check "S12b ${k%%:*} tracked file unchanged" '[ "$(cat "$(wt)/$f")" = "TRACKED ${k##*:}" ]'
done

s13() {
  fresh; STUB_FAIL="workspace create" run bash "$1" start "${sargs[@]}"
  check "S13 exit 1" '[ $rc = 1 ]'
  check "S13 git log in order: worktree add, worktree remove, branch -D" '[ "$(grep -c . "$tmp/gitlog")" = 3 ] && [ "$(sed -n 1p "$tmp/gitlog" | cut -f4)" = add ] && [ "$(sed -n 2p "$tmp/gitlog" | cut -f4)" = remove ] && [ "$(sed -n 3p "$tmp/gitlog" | cut -f4)" = -D ] && ghascall "-C\t%s\tworktree\tremove\t%s" "$repo" "$tmp/repo-t004" && ghascall "-C\t%s\tbranch\t-D\trepo-t004" "$repo"'
  check "S13 folder gone" '[ ! -e "$tmp/repo-t004" ]'
  check "S13 one stopped line with the stub message" '[ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && grep -q "^stopped: .*stub refused" <<<"$out"'
  check "S13 worker line has - in fields 4 to 7" 'hasline "worker\tworker-t004\tlocal\t-\t-\t-\t-"'
  check "S13 no pane split, no agent start" '[ "$(cnt "^pane\tsplit\t")" = 0 ] && [ "$(cnt "^agent\tstart\t")" = 0 ]'
  run bash "$1" start "${sargs[@]}"
  check "S13 a second start with no failure exits 0 (D33)" '[ $rc = 0 ]'
}
s13 "$script"

fresh; STUB_FAIL="workspace create" STUB_GIT_FAIL=remove run bash "$script" start "${sargs[@]}"
check "S13b exit 1" '[ $rc = 1 ]'
check "S13b one stopped line: the stub message, then the left path and branch" '[ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && grep -qF "stub refused\"}}; left $tmp/repo-t004 and branch repo-t004" <<<"$out"'
check "S13b worker line keeps the branch and the path" 'hasline "worker\tworker-t004\tlocal\t-\t-\trepo-t004\t%s" "$tmp/repo-t004"'

fresh; STUB_FAIL="tab rename" run bash "$script" start "${sargs[@]}"
check "S13c exit 1" '[ $rc = 1 ]'
check "S13c one workspace close of the new workspace" '[ "$(cnt "^workspace\tclose\t")" = 1 ] && hascall "workspace\tclose\t%s" "$(wsid)"'
check "S13c git log in order: worktree add, worktree remove, branch -D" '[ "$(grep -c . "$tmp/gitlog")" = 3 ] && [ "$(sed -n 1p "$tmp/gitlog" | cut -f4)" = add ] && [ "$(sed -n 2p "$tmp/gitlog" | cut -f4)" = remove ] && [ "$(sed -n 3p "$tmp/gitlog" | cut -f4)" = -D ]'
check "S13c one stopped line with the stub message" '[ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && grep -q "^stopped: .*stub refused" <<<"$out"'
check "S13c worker line has - in fields 4 to 7" 'hasline "worker\tworker-t004\tlocal\t-\t-\t-\t-"'
check "S13c the new workspace is gone from ws.json" 'w=$(wsid) && [ -n "$w" ] && jq -e --arg w "$w" "all(.[]; .workspace_id != \$w)" "$tmp/ws.json" >/dev/null'

fresh; STUB_CREATE_NOTAB=1 run bash "$script" start "${sargs[@]}"
check "S13d exit 1" '[ $rc = 1 ]'
check "S13d git log in order: worktree add, worktree remove, branch -D" '[ "$(grep -c . "$tmp/gitlog")" = 3 ] && [ "$(sed -n 1p "$tmp/gitlog" | cut -f4)" = add ] && ghascall "-C\t%s\tworktree\tremove\t%s" "$repo" "$tmp/repo-t004" && ghascall "-C\t%s\tbranch\t-D\trepo-t004" "$repo"'
check "S13d one workspace close of the new workspace" '[ "$(cnt "^workspace\tclose\t")" = 1 ] && hascall "workspace\tclose\t%s" "$(jq -r .result.workspace.workspace_id "$tmp/tc.json")"'
check "S13d one stopped line naming the missing tab id" '[ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: no .result.tab.tab_id in the herdr answer"'
check "S13d worker line has - in fields 4 to 7" 'hasline "worker\tworker-t004\tlocal\t-\t-\t-\t-"'

fresh; printf '# **Autonomous** `sessions`\nbody\n' > "$task"; nrun repo-autonomous_sessions
check "WS1 heading marks, stars and backticks are removed from the label" 'hascall "workspace\tcreate\t--cwd\t%s\t--label\torchestrator / T004: Autonomous sessions\t--no-focus" "$tmp/repo-autonomous_sessions"'

l40=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMN
l30=${l40:0:30}
fresh; printf '# %s\nbody\n' "$l40" > "$task"; nrun "repo-${l30,,}"
check "WS2 a 40 letter heading is cut to 30 characters" 'hascall "workspace\tcreate\t--cwd\t%s\t--label\torchestrator / T004: %s\t--no-focus" "$tmp/repo-${l30,,}" "$l30"'


fresh; printf '# abcdefghijklmnopqrstuvwxyzABC€ rest\nbody\n' > "$task"; LC_ALL=C nrun repo-abcdefghijklmnopqrstuvwxyzabc_
check "WS8 a heading whose 30th character is € keeps the whole € in a POSIX locale" 'hascall "workspace\tcreate\t--cwd\t%s\t--label\torchestrator / T004: abcdefghijklmnopqrstuvwxyzABC€\t--no-focus" "$tmp/repo-abcdefghijklmnopqrstuvwxyzabc_" && grep -P "^workspace\tcreate\t" "$tmp/calls" | cut -f6 | iconv -f UTF-8 -t UTF-8 >/dev/null'

fresh; printf 'intro\n\n# Real Title\nmore\n' > "$task"; nrun repo-real_title
check "WS3 the first heading is used, not the first line" 'hascall "workspace\tcreate\t--cwd\t%s\t--label\torchestrator / T004: Real Title\t--no-focus" "$tmp/repo-real_title"'

fresh; HWS=wNone run bash "$script" start "${sargs[@]}"
check "WS4 no workspace with that id: label falls back to the repo basename" 'hascall "workspace\tcreate\t--cwd\t%s\t--label\trepo / T004\t--no-focus" "$tmp/repo-t004"'

fresh; jq -c 'map(select(.workspace_id == "w1P"))' "$tmp/tabs.json" > "$tmp/w1p.before"; run bash "$script" start "${sargs[@]}"
check "WS5 the orchestrator workspace keeps its tabs and no herdr call names it" '[ "$(jq -c "map(select(.workspace_id == \"w1P\"))" "$tmp/tabs.json")" = "$(cat "$tmp/w1p.before")" ] && ! grep -q w1P "$tmp/calls"'

fresh; jq -c 'map(if .workspace_id == "w1P" then .label = "" else . end)' "$tmp/ws.json" > "$tmp/ws.new" && mv "$tmp/ws.new" "$tmp/ws.json"; run bash "$script" start "${sargs[@]}"
check "WS6 an empty orchestrator label falls back to the repo basename" 'hascall "workspace\tcreate\t--cwd\t%s\t--label\trepo / T004\t--no-focus" "$tmp/repo-t004"'

fresh; jq -c '. + [{workspace_id:"stubLeftWS",label:"orchestrator / T004"}]' "$tmp/ws.json" > "$tmp/ws.new" && mv "$tmp/ws.new" "$tmp/ws.json"; run bash "$script" start "${sargs[@]}"
check "WS7 a leftover workspace with the same label is not touched: exit 0, one workspace create, no call names it" '[ $rc = 0 ] && [ "$(cnt "^workspace\tcreate\t")" = 1 ] && ! grep -q stubLeftWS "$tmp/calls" && jq -e "any(.[]; .workspace_id == \"stubLeftWS\")" "$tmp/ws.json" >/dev/null'

fresh; run bash "$script" start 'bad id' --task "$task" --test "$testcmd" --lane "$lane" --roster "$roster"
prej P1 "Task id must be letters, digits or dash, start with a letter or digit, and be at most 25 characters."
fresh; run bash "$script" start T004 --task "$tmp/nofile" --test "$testcmd" --lane "$lane" --roster "$roster"
prej P2 "Task file not found or empty: $tmp/nofile"
: > "$tmp/empty"
fresh; run bash "$script" start T004 --task "$tmp/empty" --test "$testcmd" --lane "$lane" --roster "$roster"
prej P2b "Task file not found or empty: $tmp/empty"
fresh; run bash "$script" start T004 --task "$task" --test 'foo (bar)' --lane "$lane" --roster "$roster"
prej P3 "Test command must be one line with no ( or )."
fresh; run bash "$script" start T004 --task "$task" --test "$testcmd" --lane $'a\nb' --roster "$roster"
prej P4 "Lane must be one line."
printf 'worker-t004\tlocal\tworker-t004\tT004\nbroken\tline\n' > "$tmp/roster_bad"
fresh; run bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$tmp/roster_bad"
prej P5 "Roster line 2 must be: name, machine, branch, task, split by TAB."
printf 'worker-t004\tlocal\t\tworker-t004\tT004\n' > "$tmp/roster_empty"
fresh; run bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$tmp/roster_empty"
prej P5c "Roster line 1 must be: name, machine, branch, task, split by TAB."
printf 'worker-t004\tlocal\trepo-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n\n' > "$tmp/roster_blank"
fresh; run bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$tmp/roster_blank"
check "P5d roster with a trailing blank line starts, two roster rows" '[ $rc = 0 ] && [ "$(grep -c "^| worker-" "$(wt)/brief.md")" = 2 ]'
printf 'worker-t009\tlocal\tworker-t009\tT009\n' > "$tmp/roster_none"
fresh; run bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$tmp/roster_none"
prej P5b "Roster has no line for worker-t004."
longtest=$(head -c 4100 /dev/zero | tr '\0' x)
fresh; run bash "$script" start T004 --task "$task" --test "$longtest" --lane "$lane" --roster "$roster"
prej P6 "The /goal prompt is over 4000 characters."
n=$((4000 - ${#P} + ${#testcmd}))
t4000=$(head -c "$n" /dev/zero | tr '\0' x)
fresh; run bash "$script" start T004 --task "$task" --test "$t4000" --lane "$lane" --roster "$roster"
check "P6b a /goal prompt of exactly 4000 characters starts" '[ $rc = 0 ]'
fresh; run bash "$script" start T004 --task "$task" --test "${t4000}x" --lane "$lane" --roster "$roster"
prej P6c "The /goal prompt is over 4000 characters."
fresh; HENV=0 run bash "$script" start "${sargs[@]}"
prej P7 "Not inside a herdr pane. Run it from a herdr pane, or name a --machine."
fresh; HWS= run bash "$script" start "${sargs[@]}"
prej P7b "Not inside a herdr pane. Run it from a herdr pane, or name a --machine."

mk; states done
printf 'RESULT FILE %s\n' "$(rnd)" > "$(wt)/result.md"
run bash "$script" wait T004
check "W1 exit 0" '[ $rc = 0 ]'
check "W1 state finished" 'hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
check "W1 finds the worker by tab label, pane list, worktree list" 'hascall "tab\tlist" && hascall "pane\tlist\t--workspace\t%s" "$(wsid)" && hascall "worktree\tlist\t--cwd\t%s" "$(wt)" && [ "$(cnt "^agent\twait\tworker-t004\t--timeout\t")" = 1 ]'
check "W1 never-list, no prompt, no pane text" 'never 0 0 && nopane'

mk; states working
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "W2 exit 3" '[ $rc = 3 ]'
check "W2 state working with the pane" 'hasline "state\tworking\tworker-t004\t%s" "$(pane)"'
check "W2 never-list" 'never 0 0'

mk; states idle done; : > "$tmp/resume_result"
run bash "$script" wait T004
check "W3 exit 0" '[ $rc = 0 ]'
check "W3 state finished" 'hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
check "W3 two waits without --until, one resume check with it" '[ "$(grep -P "^agent\twait\t" "$tmp/calls" | grep -vc -- "--until")" = 2 ] && [ "$(grep -P "^agent\twait\t" "$tmp/calls" | grep -c -- "--until")" = 1 ]'
check "W3 never-list" 'never 0 0'

mk; states idle
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "W4 exit 5" '[ $rc = 5 ]'
check "W4 state stopped, pane text, the stub pane text" 'hasline "state\tstopped\tworker-t004\t%s" "$(pane)" && paneshown'
check "W4 never-list" 'never 0 0'

mk; states blocked
run bash "$script" wait T004
check "W5 exit 4" '[ $rc = 4 ]'
check "W5 state blocked with the worker name, pane text" 'hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && paneshown'
check "W5 never-list" 'never 0 0'

mk; states idle; unsentpane > "$tmp/pane.txt"
run bash "$script" wait T004
check "W7 idle with the /goal prompt in the box: exit 7, state unsent, pane text, no key sent" '[ $rc = 7 ] && hasline "state\tunsent\tworker-t004\t%s" "$(pane)" && grep -qxF "pane text:" <<<"$out" && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ] && never 0 0'
mk; states done; dialogpane > "$tmp/pane.txt"; printf 'RESULT FILE %s\n' "$(rnd)" > "$(wt)/result.md"
run bash "$script" wait T004
check "W8 done with an open question and a result file: exit 4, state blocked, not finished" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && ! grep -q "^state	finished" <<<"$out"'
mk; states idle; sentpane > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "W9 a sent /goal in the history and an empty box is not unsent: exit 5, state stopped" '[ $rc = 5 ] && hasline "state\tstopped\tworker-t004\t%s" "$(pane)"'
mk; unsentpane > "$tmp/pane.txt"
run bash "$script" goal T004 --test "$testcmd"
check "GO1 goal with the prompt still in the box: exit 1, the resend line, no prompt" '[ $rc = 1 ] && [ "$out" = "The /goal prompt is still in the input box of worker-t004. Run resend." ] && never 0 0'
mk; sentpane > "$tmp/pane.txt"; unsentpane > "$tmp/pane.prompt"; sentpane > "$tmp/pane.after"
STUB_FAIL="agent prompt" STUB_FAIL_CODE=agent_prompt_stalled run bash "$script" goal T004 --test "$testcmd"
check "GO2 goal with a stalled prompt in the box: exit 0, one pane Enter with the real pane id" '[ $rc = 0 ] && hascall "pane\tsend-keys\t%s\tenter" "$(pane)" && [ "$(cnt "^pane\tsend-keys\t")" = 1 ]'
mk; states idle working; unsentpane > "$tmp/pane.txt"; sentpane > "$tmp/pane.after"
run bash "$script" resend T004
check "RS1 resend: one Enter, no paste, exit 0, state working" '[ $rc = 0 ] && [ "$(cnt "^pane\tsend-keys\t$(pane)\tenter$")" = 1 ] && [ "$(cnt "^agent\tsend-keys\t[^\t]*\tenter$")" = 0 ] && [ "$(cnt "^pane\tsend-text\t")" = 0 ] && never 0 0 && hasline "state\tworking\tworker-t004\t%s" "$(pane)"'
mk; states idle; sentpane > "$tmp/pane.txt"
run bash "$script" resend T004
check "RS2 resend with an empty box: exit 1, the line, no key sent" '[ $rc = 1 ] && [ "$out" = "No unsent prompt in worker-t004: idle" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states idle; unsentpane > "$tmp/pane.txt"
run bash "$script" resend T004
check "RS3 resend and the prompt stays: exit 7, state unsent" '[ $rc = 7 ] && [ "$(cnt "^pane\tsend-keys\t$(pane)\tenter$")" = 1 ] && [ "$(cnt "^agent\tsend-keys\t[^\t]*\tenter$")" = 0 ] && hasline "state\tunsent\tworker-t004\t%s" "$(pane)"'

fresh; states idle
STUB_WT_LINK=resultfile run bash "$script" start "${sargs[@]}"
check "W6 start with a pre-existing result.md stops: exit 1, already exists" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: %s/result.md already exists" "$(wt)"'
check "W6 no agent start, no wait, no finished state, the file is not read" '[ "$(cnt "^agent\t(start|wait)\t")" = 0 ] && ! grep -q "^state" <<<"$out" && ! grep -q "TRACKED RESULT" <<<"$out" && never 0 0'

g1() {
  mk
  printf 'RESULT FILE %s\n' "$(rnd)" > "$(wt)/result.md"
  run bash "$1" result T004
  check "G1 exit 0" '[ $rc = 0 ]'
  check "G1 result line and the file text" 'hasline "result\tworker-t004\t%s/result.md" "$(wt)" && grep -qxF "RESULT FILE $(rnd)" <<<"$out"'
  check "G1 the pane is not printed and not read" 'nopane && [ "$(cnt "^agent\tread\t")" = 0 ]'
  check "G1 never-list" 'never 0 0'
}
g1 "$script"

mk
run bash "$script" result T004
check "G2 exit 1" '[ $rc = 1 ]'
check "G2 no result file line, pane text, the stub pane text" 'grep -qxF "no result file: $(wt)/result.md" <<<"$out" && paneshown'
check "G2 never-list" 'never 0 0'

mk; states done
check "C1b guard file present before close" '[ -e "$(wt)/.stratum/git-guard.json" ]'
run bash "$script" close T004
check "C1b guard file gone after close" '[ ! -e "$(wt)/.stratum/git-guard.json" ]'
check "C1 exit 0" '[ $rc = 0 ]'
check "C1 one workspace close of the worker's workspace, zero tab close" 'hascall "workspace\tclose\t%s" "$(wsid)" && never 0 0 1'
check "C1 closed and folder lines" 'hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)"'
check "C1 one gh call: pr list --head worker-t004 --state open" '[ "$(cat "$tmp/gh_calls")" = "$(printf "pr\tlist\t--head\trepo-t004\t--state\topen\t--json\tnumber\t-q\tlength")" ]'

mk; states working
run bash "$script" close T004
check "C2 exit 1" '[ $rc = 1 ]'
check "C2 the refuse line, no closed line, no workspace close" '[ "$out" = "Worker worker-t004 is working. Close refused." ] && ! grep -q "^closed" <<<"$out" && never 0 0'
check "C2 refused close keeps git-guard.json" '[ -e "$(wt)/.stratum/git-guard.json" ]'

mk; states done
STUB_KEEP_AGENT=1 run bash "$script" close T004
check "C3 exit 1" '[ $rc = 1 ]'
check "C3 close left agent line" 'grep -qxF "close left agent worker-t004" <<<"$out"'
check "C3 one workspace close of the worker's workspace, zero tab close" 'hascall "workspace\tclose\t%s" "$(wsid)" && never 0 0 1'

mk; states done
STUB_FAIL="workspace close" run bash "$script" close T004
check "C3c workspace close call fails: exit 1, guard file and marker stay" '[ $rc = 1 ] && [ -e "$(wt)/.stratum/git-guard.json" ] && [ -e "$(wt)/.stratum/worker" ]'
run bash "$script" close T004
check "C3c retry after the failed close call: exit 0, closed line" '[ $rc = 0 ] && hasline "closed\tworker-t004"'

mk; states done; chmod 555 "$(wt)/.stratum"
run bash "$script" close T004
chmod 755 "$(wt)/.stratum"
check "A1a removal of .stratum files fails: exit 1, cannot-remove line, guard file and marker stay" '[ $rc = 1 ] && grep -q "cannot remove .stratum/" <<<"$out" && [ -e "$(wt)/.stratum/git-guard.json" ] && [ -e "$(wt)/.stratum/worker" ]'
reset
STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found run bash "$script" close T004
check "A1a retry after the tab is gone finds the worker by its marker: exit 0, closed and folder lines, files gone, only cleanup: zero tab close, zero workspace close, zero prompt" '[ $rc = 0 ] && hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)" && [ ! -e "$(wt)/.stratum/git-guard.json" ] && [ ! -e "$(wt)/.stratum/worker" ] && never 0 0'

mk; states done
STUB_KEEP_TAB=1 run bash "$script" close T004
check "A1b tab survives the close: exit 1, close left tab line, guard file and marker stay" '[ $rc = 1 ] && grep -qxF "close left tab worker-t004" <<<"$out" && [ -e "$(wt)/.stratum/git-guard.json" ] && [ -e "$(wt)/.stratum/worker" ]'
STUB_T=$tmp "$tmp/bin/herdr" tab close "$(tabid)" > /dev/null
reset
STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found run bash "$script" close T004
check "A1b retry after the tab is closed by hand finds the worker by its marker: exit 0, closed and folder lines, files gone, only cleanup: zero tab close, zero workspace close, zero prompt" '[ $rc = 0 ] && hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)" && [ ! -e "$(wt)/.stratum/git-guard.json" ] && [ ! -e "$(wt)/.stratum/worker" ] && never 0 0'

mk; states done; mkdir -p "$(wt)/.stratum/approve"; : > "$(wt)/.stratum/approve/stuck"; chmod 555 "$(wt)/.stratum/approve"
run bash "$script" close T004
chmod 755 "$(wt)/.stratum/approve"
check "A1c approve folder cannot be removed: exit 1, cannot-remove line, guard file and marker stay" '[ $rc = 1 ] && grep -q "cannot remove .stratum/" <<<"$out" && [ -e "$(wt)/.stratum/git-guard.json" ] && [ -e "$(wt)/.stratum/worker" ]'
reset
STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found run bash "$script" close T004
check "A1c retry after the permissions are back: exit 0, closed line, guard file, approve folder and marker gone, zero tab close, zero workspace close" '[ $rc = 0 ] && hasline "closed\tworker-t004" && [ ! -e "$(wt)/.stratum/git-guard.json" ] && [ ! -e "$(wt)/.stratum/approve" ] && [ ! -e "$(wt)/.stratum/worker" ] && never 0 0'

fresh
run bash "$script" close T004
check "C4 exit 1" '[ $rc = 1 ]'
check "C4 no worker line, no workspace close" 'grep -qxF "No worker worker-t004 on local." <<<"$out" && never 0 0'

mk; states done
STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found run bash "$script" close T004
check "C5 exit 0" '[ $rc = 0 ]'
check "C5 one workspace close of the worker's workspace, zero tab close" 'hascall "workspace\tclose\t%s" "$(wsid)" && never 0 0 1'
check "C5 closed and folder lines" 'hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)"'

mk; states done
STUB_FAIL="agent get" STUB_FAIL_CODE=timeout run bash "$script" close T004
check "C6 exit 1" '[ $rc = 1 ]'
check "C6 the cannot-read refuse line, no closed line, no workspace close" '[ "$out" = "Worker worker-t004: cannot read worker state. Close refused." ] && ! grep -q "^closed" <<<"$out" && never 0 0'

mk; states done
STUB_NO_STATUS=1 run bash "$script" close T004
check "C7 exit 1" '[ $rc = 1 ]'
check "C7 the cannot-read refuse line, no closed line, no workspace close" '[ "$out" = "Worker worker-t004: cannot read worker state. Close refused." ] && ! grep -q "^closed" <<<"$out" && never 0 0'

for k in agent:'{}' agent:'not json' tab:'{}' tab:'not json'; do
  mk; states done
  STUB_LIST_JUNK="${k%%:*} list" STUB_JUNK_BODY="${k#*:}" run bash "$script" close T004
  check "C8 ${k%%:*} list answers ${k#*:} after the close: exit 1" '[ $rc = 1 ]'
  check "C8 ${k%%:*} list answers ${k#*:} after the close: one cannot-read line" '[ "$out" = "close left ${k%%:*} worker-t004: cannot read the list" ]'
  check "C8 ${k%%:*} list answers ${k#*:} after the close: one workspace close, zero tab close" 'hascall "workspace\tclose\t%s" "$(wsid)" && never 0 0 1'
done

mk; states done
STUB_PR_OPEN=1 run bash "$script" close T004
check "C9 exit 1" '[ $rc = 1 ]'
check "C9 the open-PR refuse line, no closed line, no workspace close" '[ "$out" = "Worker worker-t004 has an open PR. Close refused." ] && ! grep -q "^closed" <<<"$out" && never 0 0'
check "C9 refused close keeps git-guard.json" '[ -e "$(wt)/.stratum/git-guard.json" ]'

mk; states done
STUB_GH_FAIL=1 run bash "$script" close T004
check "C10 exit 1" '[ $rc = 1 ]'
check "C10 the cannot-read-PRs refuse line, no closed line, no workspace close" '[ "$out" = "Worker worker-t004: cannot read its PRs. Close refused." ] && ! grep -q "^closed" <<<"$out" && never 0 0'

mk; states done
git -C "$repo" remote set-url origin https://gitlab.com/stub/stub.git
STUB_GH_FAIL=1 run bash "$script" close T004
git -C "$repo" remote set-url origin https://github.com/stub/stub.git
check "C11 no GitHub remote: exit 0" '[ $rc = 0 ]'
check "C11 no GitHub remote: closed and folder lines, one workspace close, zero tab close" 'hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)" && hascall "workspace\tclose\t%s" "$(wsid)" && never 0 0 1'
check "C11 no GitHub remote: no gh call" '[ ! -s "$tmp/gh_calls" ]'

mk; states done
mkdir "$tmp/guard-target"; echo '{"branch":"repo-t004"}' > "$tmp/guard-target/git-guard.json"; printf 't004\n' > "$tmp/guard-target/worker"
rm -rf "$(wt)/.stratum"; ln -s "$tmp/guard-target" "$(wt)/.stratum"
run bash "$script" close T004
check "C12 exit 1" '[ $rc = 1 ]'
check "C12 the symlink refuse line, no closed line, no workspace close" '[ "$out" = "Worker worker-t004: .stratum is a symlink. Close refused." ] && ! grep -q "^closed" <<<"$out" && never 0 0'
check "C12 the symlink target keeps git-guard.json" '[ -e "$tmp/guard-target/git-guard.json" ]'

mk; states done
addtab "$(wsid):t9" worker-t005 "$(wsid)"
run bash "$script" close T004
check "C13 exit 0" '[ $rc = 0 ]'
check "C13 one tab close, on worker-t004's tab, zero workspace close" 'hascall "tab\tclose\t%s" "$(tabid)" && [ "$(cnt "^tab\tclose\t")" = 1 ] && never 1 0'
check "C13 worker-t005 is still in tab list, the workspace is not closed" 'jq -e "any(.[]; .label == \"worker-t005\")" "$tmp/tabs.json" >/dev/null && ! hascall "workspace\tclose\t%s" "$(wsid)"'

fresh
addtab "w1P:t7" worker-t004 w1P
addtab "stubDecoyWS:t7" worker-t004 stubDecoyWS
run bash "$script" close T004
check "C16 exit 1, the more-than-one line, no tab close" '[ $rc = 1 ] && [ "$out" = "More than one tab is labelled worker-t004." ] && never 0 0'

mk; states done
w=$(wsid)
addtab "$w:t8" Codex "$w"
addagent st-codex-worker-t004 "$w:p8" "$w:t8" "$w"
run bash "$script" close T004
check "CW1 exit 0" '[ $rc = 0 ]'
check "CW1 one workspace close of the worker's workspace, zero tab close" 'hascall "workspace\tclose\t%s" "$w" && never 0 0 1'
check "CW1 the workspace, both tabs and the Codex agent are gone" '! jq -e --arg w "$w" "any(.[]; .workspace_id == \$w)" "$tmp/ws.json" >/dev/null && ! jq -e --arg w "$w" "any(.[]; .workspace_id == \$w)" "$tmp/tabs.json" >/dev/null && ! jq -e "any(.[]; .name == \"st-codex-worker-t004\")" "$tmp/agents.json" >/dev/null'
check "CW1 closed and folder lines, the folder still exists" 'hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)" && [ -d "$(wt)" ]'

mk; states done
t=$(tabid); w=$(wsid)
jq -c --arg t "$t" 'map(if .tab_id == $t then .workspace_id = "w1P" else . end)' "$tmp/tabs.json" > "$tmp/tabs.new" && mv "$tmp/tabs.new" "$tmp/tabs.json"
jq -c --arg t "$t" 'map(if .tab_id == $t then .workspace_id = "w1P" else . end)' "$tmp/panes.json" > "$tmp/panes.new" && mv "$tmp/panes.new" "$tmp/panes.json"
jq -c 'map(if .name == "worker-t004" then .workspace_id = "w1P" else . end)' "$tmp/agents.json" > "$tmp/agents.new" && mv "$tmp/agents.new" "$tmp/agents.json"
HWS=wOther run bash "$script" close T004
check "CW2 old layout exit 0" '[ $rc = 0 ]'
check "CW2 old layout: one tab close on the worker tab, zero workspace close" 'hascall "tab\tclose\t%s" "$t" && never 1 0'
check "CW2 old layout: w1P and its orchestrator tab stay" 'jq -e "any(.[]; .workspace_id == \"w1P\")" "$tmp/ws.json" >/dev/null && jq -e "any(.[]; .label == \"orchestrator\")" "$tmp/tabs.json" >/dev/null'

cw3() {
  mk; states done
  HWS=$(wsid) run bash "$1" close T004
  check "CW3 exit 0" '[ $rc = 0 ]'
  check "CW3 the worker's workspace is the caller's workspace: one tab close, zero workspace close" 'hascall "tab\tclose\t%s" "$(tabid)" && never 1 0'
}
cw3 "$script"

mk; states done
HWS= run bash "$script" close T004
check "CW5 local close with no caller workspace id: exit 0" '[ $rc = 0 ]'
check "CW5 local close with no caller workspace id: one tab close, zero workspace close" 'hascall "tab\tclose\t%s" "$(tabid)" && never 1 0'

mk; states done
STUB_TABWS_JUNK=1 run bash "$script" close T004
check "CW6 tab list --workspace answers {}: exit 1, the stopped line" '[ $rc = 1 ] && [ "$out" = "stopped: no .result.tabs in the herdr answer" ]'
check "CW6 tab list --workspace answers {}: zero tab close, zero workspace close" 'never 0 0'

mk; states done
STUB_TABWS_EMPTY=1 run bash "$script" close T004
check "CW7 tab list --workspace answers no tabs: exit 0, one tab close, zero workspace close" '[ $rc = 0 ] && hascall "tab\tclose\t%s" "$(tabid)" && never 1 0'

mk; states done
w=$(wsid)
addtab "$w:t8" Codex "$w"
addagent st-codex-worker-t004 "$w:p8" "$w:t8" "$w"
addtab "$w:t9" Codex "$w"
addagent st-codex-stratum "$w:p9" "$w:t9" "$w"
run bash "$script" close T004
check "CW8 two Codex tabs: exit 0, one tab close on the worker tab, zero workspace close" '[ $rc = 0 ] && hascall "tab\tclose\t%s" "$(tabid)" && never 1 0'
check "CW8 two Codex tabs: both Codex tabs stay" 'jq -e --arg w "$w" "[.[] | select(.workspace_id == \$w and .label == \"Codex\")] | length == 2" "$tmp/tabs.json" >/dev/null'

mk; states done
w=$(wsid)
addtab "$w:t8" Codex "$w"
addagent st-codex-stratum "$w:p8" "$w:t8" "$w"
run bash "$script" close T004
check "CW9 foreign Codex tab: exit 0, one tab close on the worker tab, zero workspace close" '[ $rc = 0 ] && hascall "tab\tclose\t%s" "$(tabid)" && never 1 0'
check "CW9 foreign Codex tab and its agent stay" 'jq -e --arg w "$w" "any(.[]; .tab_id == (\$w + \":t8\"))" "$tmp/tabs.json" >/dev/null && jq -e "any(.[]; .name == \"st-codex-stratum\")" "$tmp/agents.json" >/dev/null'

mk; states done
STUB_AGLIST_JUNK=1 run bash "$script" close T004
check "CW10 agent list answers {}: exit 1, the stopped line" '[ $rc = 1 ] && [ "$out" = "stopped: no .result.agents in the herdr answer" ]'
check "CW10 agent list answers {}: zero tab close, zero workspace close" 'never 0 0'

fresh
x=$(rnd)
jq -nc --arg x "$x" '[{tab_id:("stubA"+$x+":t1"),label:"worker-t004",workspace_id:("stubA"+$x)},{tab_id:("stubB"+$x+":t1"),label:"worker-t005",workspace_id:("stubB"+$x)},{tab_id:("stubC"+$x+":t1"),label:"notaworker",workspace_id:("stubC"+$x)}]' > "$tmp/tabs.json"
jq -nc --arg x "$x" '[{pane_id:("stubA"+$x+":p1"),tab_id:("stubA"+$x+":t1"),workspace_id:("stubA"+$x),cwd:("/stub/a"+$x)},{pane_id:("stubB"+$x+":p1"),tab_id:("stubB"+$x+":t1"),workspace_id:("stubB"+$x),cwd:("/stub/b"+$x)},{pane_id:("stubC"+$x+":p1"),tab_id:("stubC"+$x+":t1"),workspace_id:("stubC"+$x),cwd:("/stub/c"+$x)}]' > "$tmp/panes.json"
jq -nc --arg x "$x" '[{path:("/stub/a"+$x),branch:"worker-t004"},{path:("/stub/b"+$x),branch:"worker-t005"},{path:("/stub/c"+$x),branch:"notaworker"}]' > "$tmp/wt.json"
jq -nc --arg x "$x" '[{name:"worker-t004",pane_id:("stubA"+$x+":p1"),workspace_id:("stubA"+$x),agent_status:"blocked"},{name:"other-agent",pane_id:("stubC"+$x+":p1"),workspace_id:("stubC"+$x),agent_status:"idle"}]' > "$tmp/agents.json"
jq -c --arg x "$x" '. + [{workspace_id:("stubA"+$x),label:"orchestrator / T004: x"}]' "$tmp/ws.json" > "$tmp/ws.new" && mv "$tmp/ws.new" "$tmp/ws.json"
run bash "$script" list
check "L1 exit 0" '[ $rc = 0 ]'
check "L1 two found lines, states from the stub" '[ "$(grep -cP "^found\t" <<<"$out")" = 2 ] && hasline "found\tworker-t004\tlocal\tstubA%s:t1\tstubA%s:p1\tblocked\t/stub/a%s\torchestrator / T004: x\tworker-t004" "$x" "$x" "$x" && hasline "found\tworker-t005\tlocal\tstubB%s:t1\t-\tgone\t/stub/b%s\t-\tworker-t005" "$x" "$x"'
check "L1 the other workspace is absent" '! grep -q notaworker <<<"$out" && ! grep -q "stubC" <<<"$out"'
check "L1 never-list, no prompt, no close" 'never 0 0'
jq '.[0].agent_status = "idle"' "$tmp/agents.json" > "$tmp/a.new" && mv "$tmp/a.new" "$tmp/agents.json"
unsentpane > "$tmp/pane.txt"; run bash "$script" list
check "L2 idle worker with the prompt in the box shows unsent" '[ $rc = 0 ] && hasline "found\tworker-t004\tlocal\tstubA%s:t1\tstubA%s:p1\tunsent\t/stub/a%s\torchestrator / T004: x\tworker-t004" "$x" "$x" "$x"'
dialogpane > "$tmp/pane.txt"; run bash "$script" list
check "L2 idle worker with an open question shows blocked" '[ $rc = 0 ] && hasline "found\tworker-t004\tlocal\tstubA%s:t1\tstubA%s:p1\tblocked\t/stub/a%s\torchestrator / T004: x\tworker-t004" "$x" "$x" "$x"'

jq -c --arg x "$x" --arg l $'orch\tx' 'map(if .workspace_id == ("stubA"+$x) then .label = $l else . end)' "$tmp/ws.json" > "$tmp/ws.new" && mv "$tmp/ws.new" "$tmp/ws.json"
run bash "$script" list
check "L3 a TAB in the workspace label is printed as a space, the worker line keeps 9 fields" '[ $rc = 0 ] && hasline "found\tworker-t004\tlocal\tstubA%s:t1\tstubA%s:p1\tblocked\t/stub/a%s\torch x\tworker-t004" "$x" "$x" "$x" && [ "$(grep -P "^found\tworker-t004\t" <<<"$out" | awk -F"\t" "{print NF}")" = 9 ]'

STUB_WSLIST_JUNK=1 run bash "$script" list
check "L4 workspace list answers {}: exit 1, the stopped line" '[ $rc = 1 ] && [ "$out" = "stopped: no .result.workspaces in the herdr answer" ]'

jq -c --arg x "$x" 'map(if .workspace_id == ("stubA"+$x) then .label = "" else . end)' "$tmp/ws.json" > "$tmp/ws.new" && mv "$tmp/ws.new" "$tmp/ws.json"
run bash "$script" list
check "L5 an empty workspace label prints -" '[ $rc = 0 ] && hasline "found\tworker-t004\tlocal\tstubA%s:t1\tstubA%s:p1\tblocked\t/stub/a%s\t-\tworker-t004" "$x" "$x" "$x"'

sendlog() { grep -P '^(agent\t(get|send-keys|wait)|pane\tsend-(text|keys))\t' "$tmp/calls"; }
a1() {
  mk; states blocked working
  run bash "$1" answer T004 --keys 1
  check "A1 exit 0" '[ $rc = 0 ]'
  check "A1 agent get, one send-keys, agent wait until working, agent get, in order" '[ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t1\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004")" ]'
  check "A1 state line after the answer" 'hasline "state\tworking\tworker-t004\t%s" "$(pane)"'
  check "A1 never-list, no prompt" 'never 0 0'
}
a2() {
  mk; states working
  run bash "$1" answer T004 --text yes
  check "A2 exit 1" '[ $rc = 1 ]'
  check "A2 the not blocked line" '[ "$out" = "not blocked: working" ]'
  check "A2 one agent get, no send-keys, no send-text" '[ "$(cnt "^agent\tget\t")" = 1 ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ] && [ "$(cnt "^pane\tsend-text\t")" = 0 ] && never 0 0'
}
a3() {
  mk; states blocked blocked
  STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$1" answer T004 --text "use main"
  check "A3 exit 4" '[ $rc = 4 ]'
  check "A3 agent get, send-text, send-keys enter, agent wait until working, agent get, in order" '[ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\npane\tsend-text\t%s\tuse main\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ]'
  check "A3 state blocked line" 'hasline "state\tblocked\tworker-t004\t%s" "$(pane)"'
  check "A3 never-list, no prompt" 'never 0 0'
}
a1 "$script"
a2 "$script"
a3 "$script"
mk; states done working; dialogpane > "$tmp/pane.txt"
run bash "$script" answer T004 --text "use main"
check "AQ1 open question while done: --text picks Type something, types and sends, in one call" '[ $rc = 0 ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ]'
check "AQ1b --text waits sleep 1 after the send-text and before the Enter" '[ "$(grep -P "^(pane\tsend-(text|keys)|sleep)\t" "$tmp/calls")" = "$(printf "pane\tsend-text\t%s\tuse main\nsleep\t1\npane\tsend-keys\t%s\tenter" "$(pane)" "$(pane)")" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 2
check "AQ2 open question while done: --keys sends the key" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
mtfoot='↑/↓ to navigate · ←/→ to switch · enter to select · esc to cancel'
mtpane() {
  cat <<'EOF'
───────────────────────────────────────────────────────────────────────────────
  Ask  Shared rule   Headless   Submit

  │ P2 (lock retry): Codex says skills/st/SKILL.md (the shared verify rule,
  │ used by the Quick lane too) still says 'Send back any FAIL', so a lock
  │ timeout in Quick goes back to st-build. That file is not in the agreed
  │ file list. What do I do?
  ❯ 1. Add 1 line to st/SKILL.md (Recommended)
       One exception line in the shared verify rule: a FAIL test exited 75
       with a 'lock: waited' line is re-run, not sent back. Covers Full, Fast
       and Quick in one place. One more file, one more pin.
    2. Keep the agreed file list
       The rule stays only in st-build and st-fast skills. The Quick lane
       keeps today's behavior. I name the gap on the Open line of result.md.
    3. Type something else

  ↑/↓ to navigate · ←/→ to switch · enter to select · esc to cancel
─────────────────────────────────────────────────────────────────── worker-p2 ─
EOF
}
mtpane2() { printf '%s\n' '←  ☒ Folder  ☐ Branch  ✔ Submit  →' '' 'Which branch do you want?' '' '❯ 1. main' '  2. develop' '  3. Type something else' "$rule" '  4. Chat about this' '' "$mtfoot"; }
mtlook() { mtpane | sed 's/^    3\. Type something else$/&\n    4. Type something/'; }
mtdone() { printf 'RESULT FILE %s\n' "$(rnd)" > "$(wt)/result.md"; }
mk; states done working; mtpane > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "MT1 multi-tab question while done: --keys sends the key" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
mk; states done; mtpane > "$tmp/pane.txt"; mtdone
run bash "$script" wait T004
check "MT2 multi-tab question, done, result file: exit 4, state blocked, one screen line with the mqhash block hash" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(mqhash "$tmp/pane.txt")" ] && ! grep -q "^state	finished" <<<"$out"'
mk; states done working; mtlook > "$tmp/pane.txt"
run bash "$script" answer T004 --text "x"
check "MT3 --text on Type something else picks 3, not the lookalike 4: types, Enter, exit 0" '[ $rc = 0 ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tx\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ]'
mk; states done; mtpane > "$tmp/pane.txt"; mtdone
mtpane2 > "$tmp/keys.after"
run bash "$script" answer T004 --keys 1
rc1=$rc
run bash "$script" wait T004; h2=$(shash)
check "MT4 tab 2 after the tab-1 key: wait is blocked with the tab-2 hash" '[ $rc1 = 0 ] && [ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && [ "$h2" = "$(mqhash <(mtpane2))" ] && [ "$h2" != "$(mqhash <(mtpane))" ]'
reset
run bash "$script" answer T004 --screen "$h2" --keys 2
check "MT4b answer --screen with the tab-2 hash sends key 2" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
mk; states done working; mtpane | sed 's/3. Type something else$/3. Type something else./' > "$tmp/pane.txt"
run bash "$script" answer T004 --text "x"
check "MT5 --text on 3. Type something else (period) picks 3" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t3" && hascall "pane\tsend-text\t%s\tx" "$(pane)"'
mk; states done; printf '%s\n' 'Done. Ran the tests.' 'Keyboard help · enter to select · esc to cancel' 'Press enter to select the next item in the menu.' > "$tmp/pane.txt"; mtdone
run bash "$script" wait T004
check "MT6 no dialog, done, result file: wait says finished, exit 0, no screen line" '[ $rc = 0 ] && grep -q "^state	finished" <<<"$out" && [ "$(grep -c "^screen" <<<"$out")" = 0 ]'
run bash "$script" answer T004 --keys 1
check "MT6b answer says not blocked: done, sends nothing" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; dialogpane | grep -v 'Type something' > "$tmp/pane.txt"
run bash "$script" answer T004 --text "use main"
check "AQ3 no Type something option: exit 1, the line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The question has no \"Type something.\" option. Answer with --keys." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states done; { printf '%s\n' ' Do you want to proceed?' '❯ 1. Yes' '  2. No'; echo 'Enter to select · Esc to cancel'; } > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ4 permission dialog while done is not a question: exit 1, not blocked, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
reviewpane() { printf '%s\n' ' Review your answers' ' ● Which folder holds the brief.md? → Newest brief.md folder' '' 'Ready to submit your answers?' '' '❯ 1. Submit answers' '  2. Cancel'; }
realreview() { printf '%s\n' '❯ fix the #120 inspect' "$rule" '←  ☒ Fork loads  ☒ Bare RN  ✔ Submit  →' '' 'Review your answers' '' ' │ ● F3 (#120 inspect): 4 of the 5 forks keep their upstream descriptions, so' ' │   do?' '   → Add the line (Recommended)' ' │ ● F13 (#120 inspect): Change D67?' '   → Web files only (Recommended)' '' '❯ 1. Submit answers' '  2. Cancel' '──────── worker-i120 ─'; }
enterreview() { realreview | awk '/F13 /{ print " │ ● F5 (#120 inspect): Should the hint say Enter to select?"; print "   → Yes (Recommended)" } { print }'; }
readyreview() { realreview | awk '/F13 /{ print " │ ● F6 (#120 inspect): Keep the Ready to submit your answers? line?"; print "   → Yes (Recommended)" } { print }'; }
truncreview() { enterreview | sed 1,6d; }
typereview() { realreview | sed 's/→ Add the line (Recommended)/→ 1. Type something./'; }
typeready() { reviewpane | sed 's/→ Newest brief.md folder/→ 1. Type something./'; }
rhash() { sed -n '/^Review your answers$/,/^  2\. Cancel$/p' "$1" | sha256sum | cut -c1-12; }
mk; states done; { reviewpane; printf '%s\n' "$mtfoot"; } > "$tmp/pane.txt"
run bash "$script" wait T004; h7=$(shash); rc7=$rc; n7=$(grep -c "^screen" <<<"$out")
states done working; { reviewpane; printf '%s\n' "$mtfoot"; } > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$h7" --keys 1
check "MT7 Ready screen with the lowercase footer below 2. Cancel: wait exit 4 with one screen line, answer --screen --keys 1 sends key 1" '[ $rc7 = 4 ] && [ "$n7" = 1 ] && [ -n "$h7" ] && [ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
dend='───────────────────────────────────────────────────────────────── worker-mt1 ─'
subtab() { printf '%s\n' '● [Worker] Starting it now.' '' "$rule" '  Ask  Color ✔   Size ✔   Submit' '' '  Color:  Teal' '  Size:   Small' '' '  ❯ 1. Submit answers' '    2. Cancel' '' "  $mtfoot" '' "$dend"; }
onepane() { printf '%s\n' '● [Worker] Asking the fruit question now.' '' "$rule" '  Ask · Fruit' '' '  Which fruit?' '  ❯ 1. Apple' '       Pick Apple.' '    2. Pear' '       Pick Pear.' '    3. Type something else' '' '  ↑/↓ to navigate · enter to select · esc to cancel' "$dend"; }
fieldpane() { onepane | sed -e 's/❯ 1\./  1./' -e "s/^    3\. .*/  ❯ 3. $1/" -e 's/^  ↑.*/  enter to submit · ctrl+g to edit in VS Code · esc to cancel/'; }
subhash() { sed -n '/^  Ask .*Submit$/,/^    2\. Cancel$/p' | sha256sum | cut -c1-12; }
closedline='Text sent, Enter not sent: the question closed.'
noenter() { [ "$(cnt "^pane\tsend-keys\t[^\t]*\tenter$")" = 0 ]; }
mk; states done; subtab > "$tmp/pane.txt"; mtdone
run bash "$script" wait T004; h8=$(shash)
check "MT8 Submit tab with no Ready line, done, result file: exit 4, one screen line, hash = the tab bar through 2. Cancel" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$h8" = "$(subtab | subhash)" ]'
states done working; reset
run bash "$script" answer T004 --screen "$h8" --keys 1
check "MT8b answer --screen --keys 1 on the Submit tab sends key 1" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
mk; states done working; subtab | sed 's/Teal/Red/' > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$h8" --keys 1
check "MT8c Submit tab with a changed answer, the old hash: exit 1, the other-prompt line, nothing sent" '[ -n "$h8" ] && [ $rc = 1 ] && [[ $out == "The pane shows another prompt."* ]] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done working; subtab > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "MT8d Submit tab, --keys 1 with no --screen: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [[ $out == "The pane shows a review screen with no screen hash."* ]] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done working; subtab | sed 's/Teal/3. Type something else/' > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$(subhash < "$tmp/pane.txt")" --text "x"
check "MT8e Submit tab, --screen --text: exit 1, the review-screen line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows the review screen. Answer it with --keys. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
for v in 1,4d 3d '/Color:/i\  Ask  a   Submit' '/Color:/i\❯ hello'; do
  mk; states done; subtab | sed "$v" | { [[ $v != *Ask* ]] && cat || sed "/^  Ask  a/i\\$rule"; } > "$tmp/pane.txt"; mtdone
  run bash "$script" wait T004
  check "MT8f Submit tab changed by sed $v: exit 4, no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
done
mk; states done; onepane > "$tmp/pane.txt"; mtdone
run bash "$script" wait T004; h9=$(shash)
check "MT9 one question, lowercase footer, done, result file: exit 4, one screen line with the mqhash block hash" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$h9" = "$(mqhash <(onepane))" ]'
states done working; reset
run bash "$script" answer T004 --screen "$h9" --keys 2
check "MT9b answer --screen --keys 2 on one question sends key 2" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
for f in 'ctrl+g to edit in VS Code · ' 'ctrl+g to edit in Nvim · ' ''; do
  mk; states done working; onepane > "$tmp/pane.txt"; fieldpane Plum | sed "s/ctrl+g to edit in VS Code · /$f/" > "$tmp/keys.after"
  run bash "$script" answer T004 --text "Plum"
  check "MT10 the text field with footer part '$f' opens after key 3: text and Enter sent, exit 0" '[ $rc = 0 ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tPlum\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ]'
done
fbad() {
  mk; states done working; onepane > "$tmp/pane.txt"; cat > "$tmp/keys.after"
  run bash "$script" answer T004 --text "Plum"
  check "$1: exit 1, the closed line, no Enter" '[ $rc = 1 ] && [ "$out" = "$closedline" ] && noenter'
}
fieldpane 'Type something else' | fbad "MT11 the text field is still empty"
fieldpane Plum | sed 's/3\. Plum/2. Plum/' | fbad "MT11b the text field is on another option"
{ fieldpane Plum; printf '%s\n' ' Do you want to proceed?' '❯ 1. Yes' '  2. No'; } | fbad "MT11c a permission dialog below the text field"
{ fieldpane Plum; printf '%s\n' '❯ '; } | fbad "MT11d an input box below the text field"
printf '%s\n' 'Done.' '❯ 3. Plum' 'Press enter to submit · esc to cancel' | fbad "MT11e prose with enter to submit"
mk; states done working; reviewpane > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ6 review screen while done, --keys 1 with no --screen: exit 1, the no-screen-hash line, nothing sent (QD18 sends it with --screen)" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; printf '%s\n' 'Done. Ran the tests.' 'All green.' > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ7 plain output while done: exit 1, not blocked, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; { printf '%s\n' ' Do you want to proceed?'; reviewpane; } > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ8 permission line above review screen: exit 1, not blocked, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; printf '%s\n' '$ grep -n Ready spec.md' '42: the "Ready to submit your answers?" screen (with "1. Submit answers / 2. Cancel")' '❯ ' > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ9 review phrase as plain text while done: exit 1, not blocked, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done working; realreview > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ10 review screen with the lone Review your answers line while done, --keys 1 with no --screen: exit 1, the no-screen-hash line, nothing sent (QD19 sends it with --screen)" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; printf '%s\n' '42: the Review your answers screen' '❯ 1. Submit answers' '  2. Cancel' > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ11 heading not alone on its line, Submit and Cancel lines below: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; printf '%s\n' '❯ 1. Submit answers' '  2. Cancel' 'Review your answers' 'All set.' > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ12 lone heading with the options only above it: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; { realreview; printf '%s\n' '❯ '; } > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ13 review screen with an input box below it: exit 1, not blocked: done, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done; { printf '%s\n' ' Do you want to proceed?'; realreview; } > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ14 permission line above the review screen while done: exit 1, not blocked: done, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states done working; typeready > "$tmp/pane.txt"
run bash "$script" answer T004 --text "use main"
check "AQ15 Ready review screen with a Type something answer, --text without --screen: exit 1, the review-screen line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows the review screen. Answer it with --keys. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states done; typeready > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004; aqh=$(shash)
states done working; reset
run bash "$script" answer T004 --screen "$aqh" --text "use main"
check "AQ16 Ready review screen, hash from wait, --screen --text: exit 1, the review-screen line, nothing sent" '[ -n "$aqh" ] && [ $rc = 1 ] && [ "$out" = "The pane shows the review screen. Answer it with --keys. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states done working; typereview > "$tmp/pane.txt"
run bash "$script" answer T004 --text "use main"
check "AQ17 review screen with a Type something answer and no Ready line, --text without --screen: exit 1, the review-screen line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows the review screen. Answer it with --keys. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states done working; typereview > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$(rhash "$tmp/pane.txt")" --text "use main"
check "AQ18 review screen with a Type something answer, --screen <hash> --text: exit 1, the review-screen line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows the review screen. Answer it with --keys. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states done; realreview | sed 1,6d > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ19 review screen with no heading in the read lines: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent|pane)\tsend-keys\t")" = 0 ]'
mk; states blocked working; truncreview > "$tmp/pane.txt"
run bash "$script" answer T004 --text "use main"
check "AQ20 blocked worker on a review screen with the heading scrolled out, --text: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked working; truncreview > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ21 blocked worker on a review screen with the heading scrolled out, --keys 1 with no --screen: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states done working; realreview | awk '/F13 /{ for (i = 1; i <= 40; i++) print "   → answer " i } { print }' > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AQ22 the visible read holds the whole review (a question), the 40-line screen read is clipped, --keys 1 with no --screen: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
for a in --keys --text; do
  fresh; reset
  run bash "$script" answer T004 $a -x
  check "A4 $a -x exit 2, the dash line" '[ $rc = 2 ] && [ "$out" = "Answer values must not start with -." ]'
  check "A4 $a -x no herdr call" '[ ! -s "$tmp/calls" ]'
done

nc() {
  local nm=$1 fn=$2
  check "$1 sed changed the script" '[ -f "$script" ] && ! cmp -s "$script" "$tmp/$nm.sh"'
  check "$1 copy parses" 'bash -n "$tmp/$nm.sh"'
  local f=$fail; fail=0; q=1
  local base=0
  "$fn" "$script"; base=$fail; fail=0
  "$fn" "$tmp/$1.sh"
  q=; local red=$fail; fail=$f
  check "$1 real script is green" '[ $base = 0 ]'
  check "$1 goes red" '[ $red = 1 ]'
}
sed -E '/\| %s \| %s \| %s \| %s \|/d' "$script" > "$tmp/NC2.sh" 2>/dev/null
nc NC2 s1
sed -E '/Commit each finished unit yourself/d' "$script" > "$tmp/NC3.sh" 2>/dev/null
nc NC3 s1
sed -E 's/cat( --)? [^|;&)]*result\.md[^|;&)]*/herdr agent read worker-t004 --source recent-unwrapped --lines 40/' "$script" > "$tmp/NC4.sh" 2>/dev/null
nc NC4 g1
sed -E '/>"\$WT\/\.stratum\/git-guard\.json"/d' "$script" > "$tmp/NC7.sh" 2>/dev/null
check "NC7 sed deletes exactly one line" '[ "$(diff "$script" "$tmp/NC7.sh" | grep -c "^<")" = 1 ]'
nc NC7 s1
sed -E '/not blocked: /d' "$script" > "$tmp/NC5.sh" 2>/dev/null
check "NC5 sed deletes exactly one line" '[ "$(diff "$script" "$tmp/NC5.sh" | grep -c "^<")" = 1 ]'
nc NC5 a2

rroster="$tmp/rroster"
printf 'worker-t004\tlaptop\tproj-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$rroster"
rxroster="$tmp/rxroster"
printf 'worker-t004\tlaptop\trrepo-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$rxroster"
rroster5="$tmp/rroster5"
printf 'worker-t004\tlaptop\tproj-t004\tT004\nworker-t005\tlaptop\tproj-t005\tT005\n' > "$rroster5"
rsargs=(T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rroster" --machine laptop --repo '~/proj')
rfresh() { fresh; : > "$tmp/ssh"; : > "$tmp/gitlog"; rm -f "$tmp"/ssh_in.* "$tmp/ssh_has_result"; }
rrun() { HENV=0 run "$@"; }
rmk() { rfresh; rrun bash "$script" start "${rsargs[@]}"; printf 't004\n' > "$tmp/rmarker"; reset; : > "$tmp/ssh"; rm -f "$tmp"/ssh_in.* "$tmp/n_ssh"; }
sshs() { tr '\t' ' ' < "$tmp/ssh"; }
mach() { awk -F'\t' '$0=="machine\tlist\t--json"||$1=="sleep"{next} !($1=="--machine"&&$2=="laptop"){bad=1} END{exit bad}' "$tmp/calls"; }
rcnt() { grep -cP "^--machine\tlaptop\t$1" "$tmp/calls"; }
rcall() { local f=$1; shift; grep -qxF -- "$(printf -- "--machine\tlaptop\t$f" "$@")" "$tmp/calls"; }
rnorm() { sed -E 's/^--machine\tlaptop\t//' "$tmp/calls"; }
rnever() {
  ! grep -qx BARE "$tmp/calls" && ! grep -q w1P "$tmp/calls" && hascall "machine\tlist\t--json" && mach &&
  ! rnorm | grep -qP '(^|\t)(--current|--session|--remote|--trust-repository|--group)(\t|$)' &&
  ! rnorm | grep -qP '^(pane\tclose|worktree\tremove|server\t|machine\t(reconnect|add|remove|enable|disable)(\t|$))' &&
  [ "$(rcnt 'tab\tclose\t')" = "$1" ] && [ "$(rcnt 'agent\tprompt\t')" = "$2" ] && [ "$(rcnt 'workspace\tclose\t')" = "${3:-0}" ]
}
rreadonly() { ! grep -qvP '^(machine\tlist\t--json|--machine\tlaptop\tworkspace\tlist)$' "$tmp/calls"; }
rrej() {
  local n=$1 ph=$2
  rfresh; shift 2
  rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rroster" "$@"
  check "$n exit 1" '[ $rc = 1 ]'
  check "$n one line, the phrase" '[ "$(printf "%s\n" "$out" | grep -c .)" = 1 ] && [ "$out" = "$ph" ]'
  check "$n only machine list and workspace list calls" 'rreadonly'
}

r1() {
  rfresh; rrun bash "$1" start "${rsargs[@]}"
  local in="$tmp/ssh_in.3" g; g=$(printf '%q' '{"commit":"auto","branch":"proj-t004"}')
  check "R1 exit 0" '[ $rc = 0 ]'
  check "R1 machine list, every other call starts --machine laptop, never-list, one prompt" 'rnever 0 1'
  check "R1 one workspace create and one tab rename on the machine, no call names stubMainWS, no worktree list" '[ "$(rcnt "workspace\tcreate\t")" = 1 ] && rcall "workspace\tcreate\t--cwd\t%s\t--label\tproj / T004\t--no-focus" "/stubhome/proj-t004" && [ "$(rcnt "tab\trename\t")" = 1 ] && rcall "tab\trename\t%s\tworker-t004" "$(tabid)" && ! grep -q stubMainWS "$tmp/calls" && ! grep -qP "worktree\tlist" "$tmp/calls"'
  check "R1 first ssh resolves ~/proj, the second is the git worktree add, the third writes the brief, all with BatchMode" '[ "$(grep -c . "$tmp/ssh")" = 3 ] && [ "$(sed -n 1p "$tmp/ssh")" = "$(printf -- "-o\tBatchMode=yes\t--\tu@stubhost\tcd ~/proj && pwd")" ] && [ "$(sed -n 2p "$tmp/ssh")" = "$(printf -- "-o\tBatchMode=yes\t--\tu@stubhost\t[ ! -e /stubhome/proj-t004 ] || { echo \"/stubhome/proj-t004 already exists\" >&2; exit 1; }; git -C /stubhome/proj worktree add -q -b proj-t004 /stubhome/proj-t004 %s || exit 1" "$sha")" ] && grep -qP "^-o\tBatchMode=yes\t--\tu@stubhost\t" "$tmp/ssh"'
  check "R1 brief ssh writes brief.md and git-guard.json under /stubhome/proj-t004, no \\~" 'c=$(sed -n 3p "$tmp/ssh"); grep -qF -- "cat > /stubhome/proj-t004/brief.md" <<<"$c" && grep -qF -- "mkdir -p /stubhome/proj-t004/.stratum" <<<"$c" && grep -qF -- "> /stubhome/proj-t004/.stratum/git-guard.json" <<<"$c" && grep -qF -- "$g" <<<"$c" && ! grep -qF -- "\\~" "$tmp/ssh"'
  check "R1 brief on ssh stdin: heading, task, machine, result path" 'grep -qxF "# Brief: worker-t004" "$in" && grep -qxF "TASK BODY $(rnd)" "$in" && grep -qxF -- "- Your machine: laptop. \`local\` is the orchestrator'"'"'s machine." "$in" && grep -qxF -- "- Result file: /stubhome/proj-t004/result.md" "$in"'
  check "R1 brief on ssh stdin: roster rows and the five rules" 'grep -qxF "| worker-t004 | laptop | proj-t004 | T004 |" "$in" && grep -qxF "| worker-t005 | local | worker-t005 | T005 |" "$in" && [ "$(grep -cxFf "$rules" "$in")" = 5 ]'
  check "R1 brief on ssh stdin: no Plugin root line, no Advisor block" '[ -s "$in" ] && ! grep -q "^- Plugin root:" "$in" && ! grep -q "^## Advisor" "$in"'
  check "R1 agent start argv" 'rcall "agent\tstart\tworker-t004\t--kind\tclaude\t--pane\t%s\t--timeout\t120000\t--\t--permission-mode\tauto\t-n\tworker-t004" "$(pane)"'
  check "R1 agent prompt with P" 'rcall "agent\tprompt\tworker-t004\t%s\t--wait\t--until\tworking\t--until\tblocked\t--timeout\t30000" "${P//repo-t004/proj-t004}"'
  check "R1 worker line names laptop, ids from the stub log" 'hasline "worker\tworker-t004\tlaptop\t%s\t%s\tproj-t004\t%s" "$(tabid)" "$(pane)" "$(wt)"'
}
r1 "$script"

rfresh; mkdir -p "$tmp/r1d"; cp "$script" "$tmp/r1d/st-worker.sh"; : > "$tmp/r1d/st-advisor.sh"
rrun bash "$tmp/r1d/st-worker.sh" start "${rsargs[@]}"
check "R1d st-advisor.sh next to the script, saved machine: exit 0, brief has no Plugin root line, no Advisor block" '[ $rc = 0 ] && [ -s "$tmp/ssh_in.3" ] && ! grep -q "^- Plugin root:" "$tmp/ssh_in.3" && ! grep -q "^## Advisor" "$tmp/ssh_in.3"'
rm -rf "$tmp/r1d"

rfresh; rrun bash "$script" start "${rsargs[@]}"
check "R1b exit 0" '[ $rc = 0 ]'
check "R1b ssh writes brief.md under /stubhome/proj-t004, no \\~" 'sshs | grep -qF -- "cat > /stubhome/proj-t004/brief.md" && ! grep -qF -- "\\~" "$tmp/ssh"'

rfresh; STUB_SSH_RC=255 rrun bash "$script" start "${rsargs[@]}"
check "R1c ssh down on start: exit 1, one stopped line, one worker line" '[ $rc = 1 ] && [ "$(grep -c "^stopped: ssh to u@stubhost failed" <<<"$out")" = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && [ "$(grep -cP "^worker\t" <<<"$out")" = 1 ]'

rmk
git -C "$repo" branch -q proj-t004
bsha=$(git -C "$repo" rev-parse proj-t004)
rrun bash "$script" result T004 --machine laptop
check "R2 exit 0" '[ $rc = 0 ]'
check "R2 one ssh marker read of the linked path, one ssh guard-file read, then one ssh cat of the quoted result path" '[ "$(grep -c . "$tmp/ssh")" = 3 ] && [ "$(grep -c "stratum/worker$" "$tmp/ssh")" = 1 ] && [ "$(grep -c "cat -- /stubhome/proj-t004/.stratum/git-guard.json$" "$tmp/ssh")" = 1 ] && grep -qP "^-o\tBatchMode=yes\t--\tu@stubhost\t" "$tmp/ssh" && sshs | grep -qF -- "cat -- /stubhome/proj-t004/result.md"'
check "R2 result line and the file text" 'hasline "result\tworker-t004\t/stubhome/proj-t004/result.md" && grep -qxF "RESULT FILE $(rnd)" <<<"$out"'
check "R2 one git fetch of target:WT proj-t004:proj-t004 with GIT_SSH_COMMAND BatchMode" '[ "$(grep -c . "$tmp/gitlog")" = 1 ] && grep -qxF "$(printf "ENV=ssh -o BatchMode=yes\tfetch\t--\tu@stubhost:/stubhome/proj-t004\tproj-t004:proj-t004")" "$tmp/gitlog"'
check "R2 fetched line has the branch sha" 'hasline "fetched\tworker-t004\t%s" "$bsha"'
check "R2 the pane is not printed, never-list" 'nopane && rnever 0 0'
git -C "$repo" branch -q -D proj-t004

rmk
STUB_SSH_RC=255 rrun bash "$script" result T004 --machine laptop
check "R2b ssh down on result: exit 1, one stopped line, no result file line, no pane text" '[ $rc = 1 ] && [ "$(grep -c "^stopped: ssh to u@stubhost failed" <<<"$out")" = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && ! grep -q "^no result file" <<<"$out" && nopane && ! grep -qxF "pane text:" <<<"$out"'

rmk; states done; : > "$tmp/ssh_has_result"
rrun bash "$script" wait T004 --machine laptop
check "R3 exit 0" '[ $rc = 0 ]'
check "R3 state finished" 'hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
check "R3 one ssh marker read of the linked path, then the result check is one ssh test -f" '[ "$(grep -c . "$tmp/ssh")" = 2 ] && [ "$(grep -c "stratum/worker$" "$tmp/ssh")" = 1 ] && grep -qP "^-o\tBatchMode=yes\t--\tu@stubhost\t" "$tmp/ssh" && sshs | grep -qF -- "test -f /stubhome/proj-t004/result.md"'
check "R3 never-list" 'rnever 0 0'
rmk; states done
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout rrun bash "$script" wait T004 --machine laptop
check "R3b no result file on the machine: exit 5, state stopped" '[ $rc = 5 ] && hasline "state\tstopped\tworker-t004\t%s" "$(pane)" && sshs | grep -qF -- "test -f /stubhome/proj-t004/result.md"'

rrej R4 "Unknown machine: nosuch. Saved: laptop." --machine nosuch --repo '~/proj'
STUB_DOWN=1 rrej R5 "Machine laptop does not answer: Error: stub machine down" --machine laptop --repo '~/proj'
STUB_ML=fail rrej R6 "herdr machine list failed." --machine laptop --repo '~/proj'
STUB_ML=junk rrej R7 "herdr machine list gave no machine list." --machine laptop --repo '~/proj'

rfresh
rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rroster" --machine laptop
prej R8 "A saved machine needs --repo <path> starting with / or ~."
rfresh
rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rroster" --machine laptop --repo proj
prej R8b "A saved machine needs --repo <path> starting with / or ~."

r9() {
  rfresh; rrun bash "$1" start "${rsargs[@]}"; printf 't004\n' > "$tmp/rmarker"; reset; : > "$tmp/ssh"; rm -f "$tmp"/ssh_in.* "$tmp/n_ssh"
  states done
  rrun bash "$1" close T004 --machine laptop
  check "R9 exit 0" '[ $rc = 0 ]'
  check "R9 one workspace close of the worker's workspace, zero tab close, the main checkout tab stays, --machine rule" 'rcall "workspace\tclose\t%s" "$(wsid)" && rnever 0 0 1 && jq -e "any(.[]; .tab_id == \"stubMainWS:t1\")" "$tmp/tabs.json" >/dev/null'
  check "R9 closed and folder lines" 'hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)"'
  check "R9b ssh rm -f of the quoted git-guard.json path" 'sshs | grep -qF -- "rm -f $(wt)/.stratum/git-guard.json"'
  check "R9c ssh tests .stratum is not a symlink before the rm" 'c=$(sshs); t=${c%%rm -f *}; [ "$t" != "$c" ] && [[ $t == *"[ ! -L $(wt)/.stratum ]"* ]]'
}
r9 "$script"

rmk; states done
rrun bash "$script" close T004 --machine laptop
check "C14 exit 0" '[ $rc = 0 ]'
check "C14 one workspace close of the worker's workspace, zero tab close, no --group" 'rcall "workspace\tclose\t%s" "$(wsid)" && rnever 0 0 1'
check "C14 closed and folder lines" 'hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)"'

rmk; states done
addtab "$(wsid):t9" notes "$(wsid)"
rrun bash "$script" close T004 --machine laptop
check "C15 exit 0, one tab close, zero workspace close, closed and folder lines" '[ $rc = 0 ] && rcall "tab\tclose\t%s" "$(tabid)" && rnever 1 0 && hasline "closed\tworker-t004" && hasline "folder\t%s\tready to remove" "$(wt)"'

rfresh; rrun bash "$script" start T005 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rroster5" --machine laptop --repo '~/proj'
rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rroster5" --machine laptop --repo '~/proj'
printf 't004\n' > "$tmp/rmarker"
reset; states done
rrun bash "$script" close T004 --machine laptop
check "C17 exit 0, one workspace close of worker-t004's workspace, zero tab close" '[ $rc = 0 ] && rcall "workspace\tclose\t%s" "$(wsid)" && rnever 0 0 1'
check "C17 worker-t005 still in tab list" 'jq -e "any(.[]; .label == \"worker-t005\")" "$tmp/tabs.json" >/dev/null'

rmk; states done
HWS=$(wsid) rrun bash "$script" close T004 --machine laptop
check "CW4 --machine close with the caller's workspace id equal to the worker's: exit 0, the workspace is still closed" '[ $rc = 0 ] && rcall "workspace\tclose\t%s" "$(wsid)" && rnever 0 0 1'

rmk; states blocked working
rrun bash "$script" answer T004 --machine laptop --keys 1
check "R10 exit 0" '[ $rc = 0 ]'
check "R10 one agent send-keys, --machine rule" '[ "$(rcnt "agent\tsend-keys\t")" = 1 ] && rcall "agent\tsend-keys\tworker-t004\t1" && rnever 0 0'

rmk; states blocked working
rrun bash "$script" answer T004 --machine laptop --text "use main"
check "R10b exit 0, one pane Enter, no agent send-keys Enter, --machine rule" '[ $rc = 0 ] && rcall "pane\tsend-keys\t%s\tenter" "$(pane)" && [ "$(rcnt "pane\tsend-keys\t")" = 1 ] && [ "$(rcnt "agent\tsend-keys\t[^\t]*\tenter$")" = 0 ] && rnever 0 0'

rmk
rrun bash "$script" goal T004 --machine laptop --test "$testcmd"
check "R11 exit 0" '[ $rc = 0 ]'
check "R11 exactly one agent prompt with P, --machine rule" 'rcall "agent\tprompt\tworker-t004\t%s\t--wait\t--until\tworking\t--until\tblocked\t--timeout\t30000" "${P//repo-t004/proj-t004}" && rnever 0 1'
check "R11 goal finds the worker first: tab list, pane list, worktree list, then agent prompt" 'rnorm > "$tmp/calls.n" && fwo "$tmp/calls.n"'

rfresh
x=$(rnd)
jq -nc --arg x "$x" '[{tab_id:("stubA"+$x+":t1"),label:"worker-t004",workspace_id:("stubA"+$x)},{tab_id:("stubB"+$x+":t1"),label:"worker-t005",workspace_id:("stubB"+$x)},{tab_id:("stubC"+$x+":t1"),label:"notaworker",workspace_id:("stubC"+$x)}]' > "$tmp/tabs.json"
jq -nc --arg x "$x" '[{pane_id:("stubA"+$x+":p1"),tab_id:("stubA"+$x+":t1"),workspace_id:("stubA"+$x),cwd:("/stub/a"+$x)},{pane_id:("stubB"+$x+":p1"),tab_id:("stubB"+$x+":t1"),workspace_id:("stubB"+$x),cwd:("/stub/b"+$x)},{pane_id:("stubC"+$x+":p1"),tab_id:("stubC"+$x+":t1"),workspace_id:("stubC"+$x),cwd:("/stub/c"+$x)}]' > "$tmp/panes.json"
jq -nc --arg x "$x" '[{path:("/stub/a"+$x),branch:"worker-t004"},{path:("/stub/b"+$x),branch:"worker-t005"},{path:("/stub/c"+$x),branch:"notaworker"}]' > "$tmp/wt.json"
jq -nc --arg x "$x" '[{name:"worker-t004",pane_id:("stubA"+$x+":p1"),workspace_id:("stubA"+$x),agent_status:"blocked"}]' > "$tmp/agents.json"
jq -c --arg x "$x" '. + [{workspace_id:("stubA"+$x),label:"orchestrator / T004: x"}]' "$tmp/ws.json" > "$tmp/ws.new" && mv "$tmp/ws.new" "$tmp/ws.json"
rrun bash "$script" list --machine laptop
check "R12 exit 0" '[ $rc = 0 ]'
check "R12 found lines name laptop, the other tab is absent" '[ "$(grep -cP "^found\t" <<<"$out")" = 2 ] && hasline "found\tworker-t004\tlaptop\tstubA%s:t1\tstubA%s:p1\tblocked\t/stub/a%s\torchestrator / T004: x\tworker-t004" "$x" "$x" "$x" && hasline "found\tworker-t005\tlaptop\tstubB%s:t1\t-\tgone\t/stub/b%s\t-\tworker-t005" "$x" "$x" && ! grep -q notaworker <<<"$out"'
check "R12 --machine rule, never-list" 'rnever 0 0'

rfresh; rrun bash "$script" start "${rsargs[@]}"
c=$(sshs | sed -n 3p); pre=${c%%cat > *}
check "R13 exit 0, three ssh calls" '[ $rc = 0 ] && [ "$(grep -c . "$tmp/ssh")" = 3 ]'
check "R13 ssh refuses a .stratum symlink, then a link or any existing brief.md, result.md, git-guard.json, before the cat > write" '[ "$pre" != "$c" ] && [ "${pre#*u@stubhost }" = "[ ! -L /stubhome/proj-t004/.stratum ] || { echo \"/stubhome/proj-t004/.stratum is a symlink\" >&2; exit 3; }; for p in /stubhome/proj-t004/brief.md /stubhome/proj-t004/result.md /stubhome/proj-t004/.stratum/git-guard.json /stubhome/proj-t004/.stratum/worker; do [ ! -L \"\$p\" ] || { echo \"\$p is a symlink\" >&2; exit 3; }; [ ! -e \"\$p\" ] || { echo \"\$p already exists\" >&2; exit 3; }; done && { [ ! -L /stubhome/proj-t004/.stratum/models.json ] || { echo \"/stubhome/proj-t004/.stratum/models.json is a symlink\" >&2; exit 3; }; } && " ]'

rfresh; rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rxroster" --machine laptop --repo "$tmp/rrepo"
check "R14 exit 0, ssh writes brief.md under the sibling of --repo" '[ $rc = 0 ] && sshs | grep -qF -- "cat > $tmp/rrepo-t004/brief.md"'
check "R14 nothing written on this machine: the sibling folder does not exist" '[ ! -e "$tmp/rrepo-t004" ]'

rfresh; STUB_NO_MAIN_WS=1 rrun bash "$script" start "${rsargs[@]}"
check "R15 exit 0" '[ $rc = 0 ]'
check "R15 exactly one workspace create, the worker's, on the machine, no st-workers" '[ "$(rcnt "workspace\tcreate\t")" = 1 ] && rcall "workspace\tcreate\t--cwd\t%s\t--label\tproj / T004\t--no-focus" "/stubhome/proj-t004" && ! grep -q st-workers "$tmp/calls"'
check "R15 no tab create, --machine rule" '[ "$(rcnt "tab\tcreate\t")" = 0 ] && rnever 0 1'

rfresh; x=$(rnd); jq -c --arg x "$x" '. + [{workspace_id:("stubSW"+$x),label:"st-workers"}]' "$tmp/ws.json" > "$tmp/ws.new" && mv "$tmp/ws.new" "$tmp/ws.json"
STUB_NO_MAIN_WS=1 rrun bash "$script" start "${rsargs[@]}"
check "R15b exit 0, one workspace create, no call names stubSW or stubMainWS" '[ $rc = 0 ] && [ "$(rcnt "workspace\tcreate\t")" = 1 ] && ! grep -qE "stubSW|stubMainWS" "$tmp/calls" && rnever 0 1'

rfresh; STUB_NO_MAIN_WS=1 rrun bash "$script" start "${rsargs[@]}"
check "R17 --repo ~/proj on a saved machine: exit 0, workspace create and pane split get absolute --cwd values, no herdr call has a --cwd starting with ~" '[ $rc = 0 ] && rcall "workspace\tcreate\t--cwd\t%s\t--label\tproj / T004\t--no-focus" "/stubhome/proj-t004" && rcall "pane\tsplit\t%s\t--direction\tright\t--cwd\t%s\t--no-focus" "$(pane)" "/stubhome/proj-t004" && ! grep -qP "\t--cwd\t[^/]" "$tmp/calls"'

rfresh; STUB_FAIL="workspace create" rrun bash "$script" start "${rsargs[@]}"
check "R16 exit 1, stopped line with the stub message" '[ $rc = 1 ] && grep -q "^stopped: .*stub refused" <<<"$out"'
check "R16 third ssh is the git undo, no brief write" '[ "$(grep -c . "$tmp/ssh")" = 3 ] && [ "$(sed -n 3p "$tmp/ssh")" = "$(printf -- "-o\tBatchMode=yes\t--\tu@stubhost\tgit -C /stubhome/proj worktree remove /stubhome/proj-t004 && git -C /stubhome/proj branch -D proj-t004 >/dev/null")" ] && ! grep -q "cat > " "$tmp/ssh" && rnever 0 0'

for k in "3::ssh: stub failure" "3:1:exit 3"; do
  rfresh; STUB_SSH_ON="cat >" STUB_SSH_RC=${k%%:*} STUB_SSH_QUIET=$(cut -d: -f2 <<<"$k") rrun bash "$script" start "${rsargs[@]}"
  check "R13b remote write fails (${k#*:*:}): exit 1, one stopped line with WT, machine and the reason" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: cannot write brief.md and .stratum/git-guard.json in /stubhome/proj-t004 on laptop: %s" "${k#*:*:}" && [ "$(cnt "^--machine\tlaptop\tagent\tstart\t")" = 0 ]'
done

h1() {
  fresh; rm -f "$tmp/claude_args" "$tmp/brief.path" "$tmp/brief.copy" "$tmp/claude_nums" "$tmp/timeout_args"
  run bash "$1" headless T004 --task "$task" --test "$testcmd"
  local bp turns cost hp
  bp=$(cat "$tmp/brief.path" 2>/dev/null); turns=$(sed -n 1p "$tmp/claude_nums" 2>/dev/null); cost=$(sed -n 2p "$tmp/claude_nums" 2>/dev/null)
  hp="/goal Condition, judged only on what this conversation shows after this /goal was set: a Bash call of exactly \`$testcmd\` exits 0 and its output ends in a line \`PASS\`, and the change is left uncommitted. Start step, not part of the condition: read $bp first and follow it."
  check "H1 exit 0" '[ $rc = 0 ]'
  check "H1 claude argv is exactly the contract flags, in order" '[ "$(cat "$tmp/claude_args" 2>/dev/null)" = "$(printf "%s\n" -p "$hp" --output-format json --max-turns 30 -n worker-t004 --tools Read,Edit,Write,Glob,Grep,Bash --allowedTools Read Edit Write Glob Grep "Bash($testcmd)" --disallowedTools "Bash(git push:*)" --permission-mode dontAsk --permission-prompts none --strict-mcp-config)" ]'
  check "H1 brief file is outside the repo" '[ -n "$bp" ] && [ "$(dirname "$bp")" != "$repo" ] && [[ "$bp" != "$repo"/* ]] && [[ "$bp" == /* ]]'
  check "H1 brief heading and task text" 'grep -qxF "# Brief: worker-t004 (headless)" "$tmp/brief.copy" && grep -qxF "## Task T004" "$tmp/brief.copy" && grep -qxF "TASK BODY $(rnd)" "$tmp/brief.copy"'
  check "H1 brief facts" 'grep -qxF -- "- Test command: \`$testcmd\`" "$tmp/brief.copy" && grep -qxF -- "- Work in this folder. Leave the change uncommitted: never commit, never push." "$tmp/brief.copy" && grep -qxF -- "- Run the test command exactly as written, as one Bash call." "$tmp/brief.copy" && grep -qxF -- "- You cannot ask questions. If you need a decision, stop and say in your last reply what is missing." "$tmp/brief.copy" && grep -qxF -- "- The goal needs the output of the test command to end in a line \`PASS\`." "$tmp/brief.copy"'
  check "H1 headless line" 'hasline "headless\tworker-t004\tsuccess\t%s\t%s" "$turns" "$cost"'
  check "H1 result: line then the stub result text" '[ "$(grep -xF -A1 "result:" <<<"$out" | tail -n1)" = "HEADLESS $(rnd)" ]'
  check "H1 no herdr call" '[ ! -s "$tmp/calls" ]'
  check "H1 timeout is called with -k 10 540 before claude" 'grep -qP "^-k\t10\t540\tclaude\t" "$tmp/timeout_args" 2>/dev/null'
}
h1 "$script"
check "H5 brief file is gone after the run" 'bp=$(cat "$tmp/brief.path" 2>/dev/null); [ -n "$bp" ] && [ ! -e "$bp" ]'
check "SH9 headless: claude gets --disallowedTools one time, and Bash(git push:*) right after it" '[ "$(grep -xF -A1 -- --disallowedTools "$tmp/claude_args")" = "$(printf "%s\n" --disallowedTools "Bash(git push:*)")" ]'

fresh
old=$(git -C "$repo" rev-parse HEAD)
STUB_CLAUDE=commit run bash "$script" headless T004 --task "$task" --test "$testcmd"
new=$(git -C "$repo" rev-parse HEAD)
check "H2 exit 1, worker committed line" '[ $rc = 1 ] && [ "$new" != "$old" ] && hasline "worker committed: %s -> %s" "$old" "$new"'
git -C "$repo" reset -q --hard "$sha"

fresh
STUB_CLAUDE=commitjunk run bash "$script" headless T004 --task "$task" --test "$testcmd"
new=$(git -C "$repo" rev-parse HEAD)
check "H2b commit and junk output: exit 1, worker committed line wins" '[ $rc = 1 ] && [ "$new" != "$sha" ] && hasline "worker committed: %s -> %s" "$sha" "$new" && ! grep -q "no JSON" <<<"$out"'
git -C "$repo" reset -q --hard "$sha"

fresh
STUB_CLAUDE=commitslow run bash "$script" headless T004 --task "$task" --test "$testcmd"
new=$(git -C "$repo" rev-parse HEAD)
check "H3b commit then timeout: exit 1, worker committed line wins, no timed out line" '[ $rc = 1 ] && [ "$new" != "$sha" ] && hasline "worker committed: %s -> %s" "$sha" "$new" && ! grep -q "timed out" <<<"$out"'
git -C "$repo" reset -q --hard "$sha"

fresh
STUB_CLAUDE=slow run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "H3 exit 1, timed out line" '[ $rc = 1 ] && hasline "timed out after 540 s"'

fresh
STUB_CLAUDE=killed run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "H3c killed (137): exit 1, timed out line" '[ $rc = 1 ] && hasline "timed out after 540 s"'

fresh
STUB_CLAUDE=junk run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "H4 exit 1, no JSON line" '[ $rc = 1 ] && hasline "claude gave no JSON result."'

fresh
STUB_CLAUDE=errturns run bash "$script" headless T004 --task "$task" --test "$testcmd"
turns=$(sed -n 1p "$tmp/claude_nums"); cost=$(sed -n 2p "$tmp/claude_nums")
check "H6 error_max_turns: exit 1, headless line and result text print" '[ $rc = 1 ] && hasline "headless\tworker-t004\terror_max_turns\t%s\t%s" "$turns" "$cost" && [ "$(grep -xF -A1 "result:" <<<"$out" | tail -n1)" = "ERRTURNS $(rnd)" ]'

fresh
STUB_CLAUDE=okfail run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "H11 success JSON but exit 1: exit 1, claude exited line, no headless line" '[ $rc = 1 ] && hasline "claude exited 1" && ! grep -q "^headless" <<<"$out"'

for k in tracked untracked; do
  fresh; rm -f "$tmp/claude_args"
  if [ $k = tracked ]; then printf 'dirty\n' > "$repo/src/keep"; else : > "$repo/stray.txt"; fi
  run bash "$script" headless T004 --task "$task" --test "$testcmd"
  check "H12 $k change: exit 1, one line, no claude call" '[ $rc = 1 ] && [ "$out" = "Working tree is not clean." ] && [ ! -e "$tmp/claude_args" ]'
  : > "$repo/src/keep"; rm -f "$repo/stray.txt"
done
check "H12 repo tree is clean again" '[ -z "$(git -C "$repo" status --porcelain)" ]'

fresh; rm -f "$tmp/claude_args"; printf '{"dirty":1}\n' > "$repo/.stratum/state.json"
run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "H12b only .stratum/state.json changed: exit 0, claude is called, no Working tree line" '[ $rc = 0 ] && [ -e "$tmp/claude_args" ] && ! grep -qxF "Working tree is not clean." <<<"$out"'
printf '{}\n' > "$repo/.stratum/state.json"

fresh; rm -f "$tmp/claude_args"
h13="$tmp/repo-h13"; mkdir -p "$h13/.stratum" "$tmp/xdg"
printf '{}\n' > "$h13/.stratum/state.json"
bash "$root/scripts/st-update.sh" items | awk -F'\t' '$1 == "ignore" { print $2 }' > "$h13/.gitignore"
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp/xdg" git -C "$h13" init -q
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp/xdg" git -C "$h13" add .gitignore .stratum/state.json
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp/xdg" git -C "$h13" -c user.name=t -c user.email=t@t commit -q -m first
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp/xdg" RUNDIR="$h13" run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "H13 control: clean repo, headless exit 0 and claude is called" '[ $rc = 0 ] && [ -e "$tmp/claude_args" ]'
rm -f "$tmp/claude_args"
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp/xdg" CLAUDE_CODE_SESSION_ID=h13-session RUNDIR="$h13" run bash "$script" autonomous-on
check "H13 autonomous-on turns the mode on: exit 0, the on line" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous on\tlocal")" ]'
mkdir -p "$h13/.stratum/advisor" "$h13/.stratum/approve" "$h13/.hallmark" "$h13/.claude" "$h13/apps/a/.claude"
printf 'r\n' > "$h13/.stratum/advisor/r.md"
printf 'x\n' > "$h13/.stratum/approve/x"
printf 'salt\n' > "$h13/.hallmark/salt"
printf '{}\n' > "$h13/.claude/settings.local.json"
printf '{}\n' > "$h13/apps/a/.claude/settings.local.json"
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp/xdg" RUNDIR="$h13" run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "H13 untracked advisor, approve, hallmark and settings files: exit 0, claude is called, no Working tree line" '[ $rc = 0 ] && [ -e "$tmp/claude_args" ] && ! grep -qxF "Working tree is not clean." <<<"$out"'

fresh; rm -f "$tmp/claude_nums"
NOENV=1 run bash "$script" headless T004 --task "$task" --test "$testcmd"
turns=$(sed -n 1p "$tmp/claude_nums" 2>/dev/null); cost=$(sed -n 2p "$tmp/claude_nums" 2>/dev/null)
check "H7 no HERDR_ENV: exit 0, same headless and result lines as H1, no herdr call" '[ $rc = 0 ] && hasline "headless\tworker-t004\tsuccess\t%s\t%s" "$turns" "$cost" && [ "$(grep -xF -A1 "result:" <<<"$out" | tail -n1)" = "HEADLESS $(rnd)" ] && [ ! -s "$tmp/calls" ]'

fresh; rm -f "$tmp/claude_args"
run bash "$script" headless T004 --task "$task" --test "$testcmd" --machine laptop
check "H8 --machine: usage line, exit 2, no herdr call, no claude call" '[ $rc = 2 ] && [[ "$(head -n1 <<<"$out")" == usage:* ]] && [ ! -s "$tmp/calls" ] && [ ! -e "$tmp/claude_args" ]'

fresh; rm -f "$tmp/claude_args" "$tmp/claude_pwd"
mkdir -p "$repo/sub"
RUNDIR="$repo/sub" run bash "$script" headless T004 --task "$task" --test "$testcmd"
bp=$(cat "$tmp/brief.path" 2>/dev/null)
check "H9 from a subfolder: exit 0, brief outside the repo, claude ran in the toplevel" '[ $rc = 0 ] && [ -n "$bp" ] && [[ "$bp" != "$repo"/* ]] && [ "$(cat "$tmp/claude_pwd" 2>/dev/null)" = "$repo" ]'
fresh
STUB_CLAUDE=commit RUNDIR="$repo/sub" run bash "$script" headless T004 --task "$task" --test "$testcmd"
new=$(git -C "$repo" rev-parse HEAD)
check "H9 from a subfolder: HEAD compare sees the worker commit" '[ $rc = 1 ] && [ "$new" != "$sha" ] && hasline "worker committed: %s -> %s" "$sha" "$new"'
git -C "$repo" reset -q --hard "$sha"
rmdir "$repo/sub"

fresh; rm -f "$tmp/claude_args"
run bash "$script" headless T004 --task "$task" --test 'grep -q a *'
check "H10 headless rejects * in the test: one line, exit 1, no claude call" '[ $rc = 1 ] && [ "$out" = "Test command must not contain * for headless." ] && [ ! -e "$tmp/claude_args" ]'
fresh
run bash "$script" start T004 --task "$task" --test 'grep -q a *' --lane "$lane" --roster "$roster"
check "H10 start still accepts * in the test" '! grep -qF "must not contain *" <<<"$out"'

mphrase='Model must be one token of letters, digits, dot, underscore or dash, starting with a letter or digit.'
mfile="$repo/.stratum/models.json"
startargv() { printf 'agent\tstart\tworker-t004\t--kind\tclaude\t--pane\t%s\t--timeout\t120000\t--\t%s' "$(pane)" "$1"; }

fresh; rm -f "$mfile"
run bash "$script" start "${sargs[@]}" --model opus
check "M1 exit 0" '[ $rc = 0 ]'
check "M1 agent start args after -- are exactly the mode, name and model" 'hascall "$(startargv "--permission-mode	auto	-n	worker-t004	--model	opus")"'
check "M1 brief has Model: opus" 'grep -qxF -- "- Model: opus" "$(wt)/brief.md"'

fresh
printf '{"st-worker":{"model":"sonnet","effort":"high"}}\n' > "$mfile"
run bash "$script" start "${sargs[@]}"
check "M2 exit 0" '[ $rc = 0 ]'
check "M2 models.json model reaches the args" 'hascall "$(startargv "--permission-mode	auto	-n	worker-t004	--model	sonnet")"'
check "M2 brief has Model: sonnet" 'grep -qxF -- "- Model: sonnet" "$(wt)/brief.md"'
rm -f "$mfile"

fresh
run bash "$script" start "${sargs[@]}"
check "M3 exit 0" '[ $rc = 0 ]'
check "M3 args after -- have no --model" 'hascall "$(startargv "--permission-mode	auto	-n	worker-t004")"'
check "M3 brief has Model: default" 'grep -qxF -- "- Model: default" "$(wt)/brief.md"'
check "MD2 no models.json in the worktree when the main checkout has none" '[ -f "$(wt)/brief.md" ] && [ ! -e "$(wt)/.stratum/models.json" ]'

fresh
printf '{"st-review":{"model":"opus","effort":"high"}}\n' > "$mfile"
run bash "$script" start "${sargs[@]}"
check "MD1 exit 0" '[ $rc = 0 ]'
check "MD1 the worktree copy is a plain file, not a symlink" '[ -f "$(wt)/.stratum/models.json" ] && [ ! -L "$(wt)/.stratum/models.json" ]'
check "MD1 the worktree copy is the main checkout models.json" 'cmp -s "$mfile" "$(wt)/.stratum/models.json"'
rm -f "$mfile"

fresh
printf '{"st-review":{"model":"opus"}}\n' > "$mfile"
STUB_WT_LINK=modelsfile run bash "$script" start "${sargs[@]}"
check "MD4 exit 0" '[ $rc = 0 ]'
check "MD4 the tracked worktree models.json is kept" '[ "$(cat "$(wt)/.stratum/models.json")" = "TRACKED MODELS" ]'
rm -f "$mfile"

fresh
run bash "$script" start "${sargs[@]}" --model 'a b'
prej "M4 space" "$mphrase"
fresh
run bash "$script" start "${sargs[@]}" --model 'x;y'
prej "M4 semicolon" "$mphrase"
fresh
printf '{"st-worker":{"model":"x;y"}}\n' > "$mfile"
run bash "$script" start "${sargs[@]}"
prej "M4 models.json value" "$mphrase"
rm -f "$mfile"
fresh
printf '{"st-worker":{"model":"--dangerously-skip-permissions"}}\n' > "$mfile"
run bash "$script" start "${sargs[@]}"
prej "M4d start models.json leading dash" "$mphrase"
fresh; rm -f "$tmp/claude_args"
run bash "$script" headless T004 --task "$task" --test "$testcmd"
prej "M4d headless models.json leading dash" "$mphrase"
check "M4d headless no claude call" '[ ! -e "$tmp/claude_args" ]'
rm -f "$mfile"
fresh
run bash "$script" start "${sargs[@]}" --model -x
prej "M4d start --model -x" "$mphrase"
fresh; rm -f "$tmp/claude_args"
run bash "$script" headless T004 --task "$task" --test "$testcmd" --model -x
prej "M4d headless --model -x" "$mphrase"
check "M4d headless --model -x no claude call" '[ ! -e "$tmp/claude_args" ]'

fresh; rm -f "$tmp/claude_args" "$tmp/brief.copy"
run bash "$script" headless T004 --task "$task" --test "$testcmd" --model opus
check "M5 exit 0" '[ $rc = 0 ]'
check "M5 claude argv has --model opus right after -n worker-t004" '[[ "$(tr "\n" " " < "$tmp/claude_args")" == *"-n worker-t004 --model opus "* ]]'
check "M5 headless brief has Model: opus" 'grep -qxF -- "- Model: opus" "$tmp/brief.copy"'

fresh; rm -f "$tmp/claude_args" "$tmp/brief.copy"
printf '{"st-worker":{"model":"haiku"}}\n' > "$mfile"
run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "M6 exit 0" '[ $rc = 0 ]'
check "M6 claude argv has --model haiku right after -n worker-t004" '[[ "$(tr "\n" " " < "$tmp/claude_args")" == *"-n worker-t004 --model haiku "* ]]'
check "M6 headless brief has Model: haiku" 'grep -qxF -- "- Model: haiku" "$tmp/brief.copy"'
rm -f "$mfile"

fresh; rm -f "$tmp/claude_args" "$tmp/brief.copy"
run bash "$script" headless T004 --task "$task" --test "$testcmd"
check "M6 no file: exit 0" '[ $rc = 0 ]'
check "M6 no file: no --model in claude argv" '[ -s "$tmp/claude_args" ] && ! grep -qxF -- --model "$tmp/claude_args"'
check "M6 no file: headless brief has Model: default" 'grep -qxF -- "- Model: default" "$tmp/brief.copy"'

m7() {
  k=$1; fresh; rm -f "$tmp/claude_args"
  [ $k = start ] && a=(start "${sargs[@]}") || a=(headless T004 --task "$task" --test "$testcmd")
  run bash "$script" "${a[@]}" "${@:3}"
  check "M7 $k --model $2: usage line, exit 2, no call" '[ $rc = 2 ] && [[ "$(head -n1 <<<"$out")" == usage:* ]] && [ ! -s "$tmp/calls" ] && { [ $k = start ] || [ ! -e "$tmp/claude_args" ]; }'
}
m7 start 'without a value' --model
m7 start twice --model opus --model sonnet
m7 headless 'without a value' --model
m7 headless twice --model opus --model sonnet
m7 start empty --model ''
m7 headless empty --model ''

sed -E '/--allowedTools/d' "$script" > "$tmp/NC6.sh" 2>/dev/null
check "NC6 sed deletes exactly one line" '[ "$(diff "$script" "$tmp/NC6.sh" | grep -c "^<")" = 1 ]'
nc NC6 h1

sed -E '/H\+=\(--machine/d' "$script" > "$tmp/NC1.sh" 2>/dev/null
check "NC1 sed deletes exactly one line" '[ "$(diff "$script" "$tmp/NC1.sh" | grep -c "^<")" = 1 ]'
nc NC1 r1

sed -E 's/"?\$WS"? != "?\$\{?HERDR_WORKSPACE_ID(:-)?\}?"?/true/' "$script" > "$tmp/NC8.sh" 2>/dev/null
check "NC8 sed changes exactly one line" '[ "$(diff "$script" "$tmp/NC8.sh" | grep -c "^<")" = 1 ]'
nc NC8 cw3

sed -E 's/ worktree remove / worktree noop /; s/ branch -D / branch noop /' "$script" > "$tmp/NC9.sh" 2>/dev/null
nc NC9 s13

rrepo="$tmp/rrepo"
rw="$tmp/rrepo-t004"
rxargs=(T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rxroster" --machine laptop --repo "$rrepo")
lw="$tmp/repo-t004"
sid=sess$RANDOM$RANDOM
rid=1700000000000000001-4242
rec="$tmp/rec"
exp='Bash: {"command":"echo $(touch pwned)","description":"d \u00e9"}'
exp2='Bash: {"command":"echo $(touch pwned) `touch pwned`"}'
aroster="$tmp/aroster"
aoroster="$tmp/aoff"
oargs=(T004 --task "$tmp/task-owns.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous)
printf 'TASK BODY\nOwns: `src/a.py`, `tests/t.sh`.\n' > "$tmp/task-owns.md"
printf 'TASK BODY\n' > "$tmp/task-none.md"
autoset() { mkdir -p "$repo/.stratum/autonomous"; : > "$repo/.stratum/autonomous/$1"; }
autoclr() { rm -rf "$repo/.stratum/autonomous"; }
rautoset() { mkdir -p "$1/.stratum/autonomous"; : > "$1/.stratum/autonomous/$2"; }
apd() { mkdir -p "$lw/.stratum/approve"; }
mkreq() { apd; jq -nc --arg c "$2" '{tool_name:"Bash",tool_input:{command:$c},time:"2026-10-31T00:00:00Z"}' > "$lw/.stratum/approve/$1.req"; }
apx() { mk; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; autoset "$sid"; rm -f "$rec" "$repo/pwned" "$tmp/pwned"; }
ih() { sha256sum <<<"$1" | cut -c1-64; }
apv() { CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$(ih "$(cat)")" --record "$rec"; }
recok() { [ "$(grep -c . "$rec")" = 1 ] && awk -F'\t' -v t="$1" 'NF==5 && $2=="worker-t004" && $3=="tab worker-t004" && $4=="Bash" && index($5,t){f=1} END{exit !f}' "$rec"; }
xsetup() { rm -rf "$rrepo" "$rw" "$tmp/rlink" "$tmp/rtarget"; mkdir -p "$rrepo/.stratum"; }
ax() { rfresh; xsetup; printf 'worker-t004\tlaptop\trrepo-t004\tT004\t%s\nworker-t005\tlocal\tworker-t005\tT005\n' "$rrepo" > "$aroster"; }
axrun() { STUB_SSH_EXEC=1 CLAUDE_CODE_SESSION_ID="$sid" rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$aroster" --machine laptop --repo "$rrepo" --autonomous "$@"; }
wtchk() { check "$1" '[ $rc = 1 ] && [ "$out" = "Run this from the orchestrator'"'"'s checkout, not a worker worktree." ] && [ ! -s "$tmp/calls" ]'; }

fresh; autoclr
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${sargs[@]}" --autonomous
check "B1 no flag file: exit 1, the off line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Autonomous build mode is off for this session." ] && [ ! -s "$tmp/calls" ]'
fresh; autoset other-session
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${sargs[@]}" --autonomous
check "B2 the flag holds another id: exit 1, the off line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Autonomous build mode is off for this session." ] && [ ! -s "$tmp/calls" ]'
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID= run bash "$script" start "${sargs[@]}" --autonomous
check "B3 empty session id: exit 1, the off line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Autonomous build mode is off for this session." ] && [ ! -s "$tmp/calls" ]'
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B4 flag matches: exit 0" '[ $rc = 0 ]'
check "B4 approve folder, session holds the session id" '[ -d "$lw/.stratum/approve" ] && [ "$(cat "$lw/.stratum/approve/session")" = "$sid" ]'
check "B4 owns holds the backticked Owns paths, one per line" '[ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "src/a.py\ntests/t.sh")" ]'
check "TW1 autonomous start: the store holds the test command, one line" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/test")" = "$testcmd" ] && [ "$(wc -l < "$lw/.stratum/approve/test")" = 1 ]'
c7="- Test command rule: in autonomous build mode the orchestrator gets only the test command of the round, the one in the /goal condition, word for word or in the test lock form above, with each \`'\` of the test command written as \`'\\''\` inside the lock form. Run it as it is, as one Bash call: add no \`cd\`, pipe, redirect, \`2>&1\` or \`| tail\`. Any other command waits for the user."
check "TW13 autonomous brief holds the test command rule once" '[ "$(grep -cxF -- "$c7" "$lw/brief.md")" = 1 ]'
fresh; run bash "$script" start "${sargs[@]}"
check "TW13 brief without --autonomous holds the test command rule zero times" '[ $rc = 0 ] && [ -s "$lw/brief.md" ] && [ "$(grep -cxF -- "$c7" "$lw/brief.md")" = 0 ]'
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$task" --test $'a\nb' --lane "$lane" --roster "$roster" --autonomous
check "TW7 start --autonomous with a two-line --test: exit 1, the one-line message, no herdr call, no worktree" '[ $rc = 1 ] && [ "$out" = "Test command must be one line with no ( or )." ] && [ ! -s "$tmp/calls" ] && [ ! -e "$lw" ]'
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-none.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "B5 no Owns line: exit 1, the line, no herdr call" '[ $rc = 1 ] && [ "$out" = "The task has no Owns: paths. Autonomous mode needs them." ] && [ ! -s "$tmp/calls" ]'
for bad in 'src/*.py' 'src/a?.py' 'src/[ab].py' '/abs/a.py' '~/a.py' './src/a.py' 'src/../a.py' '../a.py' 'src//a.py' 'src/./a.py' '' 'src/a b.py' $'src/a\tb.py'; do
  printf 'TASK BODY\nOwns: `%s`.\n' "$bad" > "$tmp/task-bad.md"
  fresh; autoset "$sid"
  CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
  check "B7 Owns $bad: exit 1, the line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Owns path $bad must be repo-relative, with no glob." ] && [ ! -s "$tmp/calls" ]'
done
printf 'TASK BODY\nOwns: `src/`.\n' > "$tmp/task-bad.md"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "B7c Owns folder src/ with a trailing slash: exit 0, owns is src/" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "src/" ]'
printf 'TASK BODY\nOwns: `apps/crm/a.ts`.\n' > "$tmp/task-bad.md"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "B8 Owns folder not in the base commit: exit 0, owns is apps/crm/a.ts" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "apps/crm/a.ts" ]'
fresh; CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster"
check "B8 without --autonomous the Owns list is not checked: exit 0" '[ $rc = 0 ]'
for bad in .git/config src/.stratum/x .claude .githooks/pre-commit .husky/h; do
  printf 'TASK BODY\nOwns: `%s`.\n' "$bad" > "$tmp/task-bad.md"
  fresh; autoset "$sid"
  CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
  check "B9 Owns $bad names a protected folder: exit 1, the line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Owns path $bad names a protected folder." ] && [ ! -s "$tmp/calls" ]'
done
for bad in .Claude/x src/.GIT/x; do
  printf 'TASK BODY\nOwns: `%s`.\n' "$bad" > "$tmp/task-bad.md"
  fresh; autoset "$sid"
  CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
  check "B9u Owns $bad names a protected folder in any letter case: exit 1, the line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Owns path $bad names a protected folder." ] && [ ! -s "$tmp/calls" ]'
done
for okp in .github/x src/.gitkeep; do
  printf 'TASK BODY\nOwns: `%s`.\n' "$okp" > "$tmp/task-bad.md"
  fresh; autoset "$sid"
  CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
  check "B9c Owns $okp is not a protected folder: exit 0, owns is $okp" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$okp" ]'
done
ln -s src "$repo/lnk"
git -C "$repo" add lnk
git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m link
for bad in lnk/a.py lnk/sub/a.py; do
  printf 'TASK BODY\nOwns: `%s`.\n' "$bad" > "$tmp/task-bad.md"
  fresh; autoset "$sid"
  CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
  check "B10 Owns $bad under a symlink folder: exit 1, the line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Owns path $bad: a parent folder is a symlink." ] && [ ! -s "$tmp/calls" ]'
done
mkdir -p "$repo/pk/foo"; ln -s ../../README.md "$repo/pk/foo/README.md"
git -C "$repo" add pk/foo/README.md
git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m sibling
printf 'TASK BODY\nOwns: `pk/foo/new/a.py`.\n' > "$tmp/task-bad.md"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-bad.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "B10c a symlink file next to a parent folder is not a symlink parent: exit 0, owns is pk/foo/new/a.py" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = pk/foo/new/a.py ]'
fresh; autoset "$sid"
STUB_GIT_FAIL=lstree CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B10d the base commit cannot be read: exit 1, the cannot-read-base line only, no herdr call" '[ $rc = 1 ] && [ "$out" = "Owns path src/a.py: cannot read the base commit." ] && [ ! -s "$tmp/calls" ]'
git -C "$repo" reset -q --hard "$sha"
lwp="$tmp/else where \$x-t005"
lwt() { git -C "$repo" worktree add -q "$lwp" -b worker-t005 && { [ $# = 0 ] || { mkdir -p "$lwp/.stratum/approve" && printf '%s\n' "$1" > "$lwp/.stratum/approve/owns"; }; }; }
lwtrm() { git -C "$repo" worktree remove --force "$lwp"; git -C "$repo" branch -q -D worker-t005; }
fresh; autoset "$sid"; lwt src/a.py
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B11 a worktree of worker-t005 owns src/a.py: exit 1, the owned-by line, no workspace, no worker folder" '[ $rc = 1 ] && [ "$out" = "Owns path src/a.py is owned by worker-t005." ] && [ "$(cnt "^workspace\tcreate\t")" = 0 ] && [ ! -e "$lw" ]'
lwtrm
fresh; autoset "$sid"; lwt
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B11c a worktree of worker-t005 with no owns file does not block: exit 0, owns is the task's" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "src/a.py\ntests/t.sh")" ]'
lwtrm
fresh; autoset "$sid"; lwt src/a.py
STUB_GIT_FAIL=list CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B11d the local worktree list fails: exit 1, the cannot-list line, no worker folder" '[ $rc = 1 ] && [ "$out" = "Cannot list the worktrees on local." ] && [ ! -e "$lw" ]'
lwtrm
fresh; autoset "$sid"; mkdir -p "$tmp/worker-t005/.stratum/approve"; printf 'src/a.py\n' > "$tmp/worker-t005/.stratum/approve/owns"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B11b a folder named by the branch is not a worktree: exit 0, owns is the task's" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "src/a.py\ntests/t.sh")" ]'
rm -rf "$tmp/worker-t005"
fresh; autoset "$sid"; lwt src/a.pyx
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B12 a path that starts like an owned path is free: exit 0, owns is the task's" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "src/a.py\ntests/t.sh")" ]'
lwtrm
fresh; autoset "$sid"; git -C "$repo" worktree add -q "$lwp" -b worker-t005x && mkdir -p "$lwp/.stratum/approve" && printf 'src/a.py\n' > "$lwp/.stratum/approve/owns"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "B12b a worktree on branch worker-t005x is not worker-t005: exit 0, owns is the task's" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "src/a.py\ntests/t.sh")" ]'
git -C "$repo" worktree remove --force "$lwp"; git -C "$repo" branch -q -D worker-t005x
fresh; autoset "$sid"; lwt src/a.py
printf 'worker-t004\tlocal\trepo-t004\tT004\nworker-t005\tdesk\tworker-t005\tT005\n' > "$tmp/roster-desk"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-owns.md" --test "$testcmd" --lane "$lane" --roster "$tmp/roster-desk" --autonomous
check "B13 a worker on a third machine is not read: exit 0, owns is the task's" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "src/a.py\ntests/t.sh")" ]'
lwtrm
rwp="$tmp/else where \$y-r5"
bsetup() {
  ax; autoset "$sid"
  git -C "$rrepo" init -q
  git -C "$rrepo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m first
  git -C "$rrepo" worktree add -q "$rwp" -b rrepo-t005
  mkdir -p "$rwp/.stratum/approve"; printf 'src/a.py\n' > "$rwp/.stratum/approve/owns"
  printf 'worker-t004\tlaptop\trrepo-t004\tT004\t%s\nworker-t005\tlaptop\trrepo-t005\tT005\n' "$rrepo" > "$aroster"
}
ax; autoset "$sid"; lwt src/a.py
axrun
check "B14 saved machine, a local worktree of worker-t005 owns src/a.py: exit 1, the owned-by line, no autonomous entry, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "Owns path src/a.py is owned by worker-t005." ] && [ ! -e "$rrepo/.stratum/autonomous" ] && [ ! -e "$rw" ]'
lwtrm
ax; autoset "$sid"; lwt src/a.py
STUB_GIT_FAIL=list axrun
check "B14b saved machine, the local worktree list fails: exit 1, the cannot-list line names local, no autonomous entry, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "Cannot list the worktrees on local." ] && [ ! -e "$rrepo/.stratum/autonomous" ] && [ ! -e "$rw" ]'
lwtrm
if [ "$(id -u)" = 0 ]; then
  echo "ok   B14c the local Owns list of worker-t005 cannot be read (skipped: running as root)"
else
  ax; autoset "$sid"; lwt src/a.py; chmod 000 "$lwp/.stratum/approve/owns"
  axrun
  check "B14c saved machine, the local Owns list of worker-t005 cannot be read: exit 1, the cannot-read line only, no autonomous entry, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "Cannot read the Owns list of worker-t005." ] && [ ! -e "$rrepo/.stratum/autonomous" ] && [ ! -e "$rw" ]'
  chmod 644 "$lwp/.stratum/approve/owns"; lwtrm
fi
bsetup; axrun
check "B15 saved machine, a worktree of worker-t005 on the machine owns src/a.py: exit 1, the owned-by line, no autonomous entry, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "Owns path src/a.py is owned by worker-t005." ] && [ ! -e "$rrepo/.stratum/autonomous" ] && [ ! -e "$rw" ]'
rm -rf "$rwp"
rrepo0=$rrepo rw0=$rw; rrepo="$tmp/sp \$d/rrepo" rw="$tmp/sp \$d/rrepo-t004"
bsetup; axrun
check "B15q saved machine, the repo path holds a space and \$: exit 1, the owned-by line, no autonomous entry, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "Owns path src/a.py is owned by worker-t005." ] && [ ! -e "$rrepo/.stratum/autonomous" ] && [ ! -e "$rw" ]'
rm -rf "$rwp" "$tmp/sp \$d"; rrepo=$rrepo0 rw=$rw0
bsetup; STUB_SSH_RC=3 STUB_SSH_ON=approve/owns axrun
check "B16 saved machine, the Owns list of worker-t005 cannot be read: exit 1, the cannot-read line, no autonomous entry, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "Cannot read the Owns list of worker-t005." ] && [ ! -e "$rrepo/.stratum/autonomous" ] && [ ! -e "$rw" ]'
rm -rf "$rwp"
bsetup; STUB_SSH_RC=3 STUB_SSH_ON='worktree list' axrun
check "B17 saved machine, the worktree list of laptop fails: exit 1, the cannot-list line, no autonomous entry, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "Cannot list the worktrees on laptop." ] && [ ! -e "$rrepo/.stratum/autonomous" ] && [ ! -e "$rw" ]'
rm -rf "$rwp"
urlh() { printf 'https://stub.example/a.git\nssh://git@stub.example%s.git\n' "$1" | sha256sum | cut -c1-64; }
printf '{"push":"auto","force_push":"deny","pane":"wX:p9","url":"%s"}\n' "$(urlh /copied)" > "$repo/.stratum/git-guard.json"
fresh; run bash "$script" start "${sargs[@]}"
check "GJ1 start drops a copied push, pane and url key: exit 0, the worker guard file is exactly force_push deny, commit auto and the branch" '[ $rc = 0 ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n "{force_push:\"deny\",commit:\"auto\",branch:\"repo-t004\"}")" ]'
check "PN3 start drops the pane key wX:p9 copied from the main guard file" '[ $rc = 0 ] && jq -e "has(\"pane\") | not" "$(wt)/.stratum/git-guard.json" >/dev/null'
rm -f "$repo/.stratum/git-guard.json"
fresh; run bash "$script" start "${sargs[@]}"
check "PN2 start without --autonomous: exit 0, the worker guard file has no pane key" '[ $rc = 0 ] && jq -e "has(\"pane\") | not" "$(wt)/.stratum/git-guard.json" >/dev/null'
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}" --push
check "PK1 autonomous start with no main guard file: exit 0, the worker guard file is exactly commit auto, the branch, push auto, the pane and the url digest" '[ $rc = 0 ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n --arg p "$(pane)" --arg u "$(urlh "$(wt)")" "{commit:\"auto\",branch:\"repo-t004\",push:\"auto\",pane:\$p,url:\$u}")" ]'
check "PN1 autonomous start: the pane key is the string root pane id of the made workspace" '[ $rc = 0 ] && [ -n "$(pane)" ] && [ "$(jq -r ".pane | strings" "$(wt)/.stratum/git-guard.json")" = "$(pane)" ]'
check "PU1 autonomous start: url is the sha256 of the exact get-url output of the fake origin, run in the worktree" '[ $rc = 0 ] && [ "$(jq -r ".url | strings" "$(wt)/.stratum/git-guard.json")" = "$(urlh "$(wt)")" ] && [ "$(urlh "$(wt)")" != "$(urlh "$repo")" ]'
printf '{"push":"auto","force_push":"deny","pane":"wX:p9","url":"%s"}\n' "$(urlh /copied)" > "$repo/.stratum/git-guard.json"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}" --push
check "PK2 autonomous start with a main guard file: exit 0, the worker guard file is exactly force_push deny, commit auto, the branch, push auto, the made pane and the url digest, not the copied wX:p9 and url" '[ $rc = 0 ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n --arg p "$(pane)" --arg u "$(urlh "$(wt)")" "{force_push:\"deny\",commit:\"auto\",branch:\"repo-t004\",push:\"auto\",pane:\$p,url:\$u}")" ]'
fresh; autoset "$sid"
STUB_NO_ORIGIN=1 CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}" --push
check "PU2 autonomous start, no origin: exit 0, no url key, the copied url dropped" '[ $rc = 0 ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n --arg p "$(pane)" "{force_push:\"deny\",commit:\"auto\",branch:\"repo-t004\",push:\"auto\",pane:\$p}")" ]'
rm -f "$repo/.stratum/git-guard.json"
: > "$repo/.stratum/git-guard.json"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}" --push
check "PK3 autonomous start with an empty main guard file: exit 0, the worker guard file is exactly commit auto, the branch, push auto, the pane and the url digest" '[ $rc = 0 ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n --arg p "$(pane)" --arg u "$(urlh "$(wt)")" "{commit:\"auto\",branch:\"repo-t004\",push:\"auto\",pane:\$p,url:\$u}")" ]'
rm -f "$repo/.stratum/git-guard.json"
ax; autoset "$sid"
axrun --push
check "PK4 autonomous saved-machine start: exit 0, the worker guard file on the machine is exactly commit auto, the branch, push auto, the pane and the url digest" '[ $rc = 0 ] && [ "$(jq -S -c . "$rw/.stratum/git-guard.json")" = "$(jq -S -c -n --arg p "$(pane)" --arg u "$(urlh "$rw")" "{commit:\"auto\",branch:\"rrepo-t004\",push:\"auto\",pane:\$p,url:\$u}")" ]'
check "TW2 autonomous saved-machine start: the store on the machine holds the test command" '[ $rc = 0 ] && [ "$(cat "$rw/.stratum/approve/test")" = "$testcmd" ]'
check "PU3 autonomous saved-machine start: url is the sha256 of the exact get-url output of the fake origin, run in the worktree on the machine" '[ $rc = 0 ] && [ "$(jq -r ".url | strings" "$rw/.stratum/git-guard.json")" = "$(urlh "$rw")" ]'
ax; autoset "$sid"
STUB_NO_ORIGIN=1 axrun --push
check "PU4 autonomous saved-machine start, no origin: exit 0, no url key" '[ $rc = 0 ] && [ "$(jq -S -c . "$rw/.stratum/git-guard.json")" = "$(jq -S -c -n --arg p "$(pane)" "{commit:\"auto\",branch:\"rrepo-t004\",push:\"auto\",pane:\$p}")" ]'
printf '{"push":"auto","force_push":"deny","pane":"wX:p9","url":"%s"}\n' "$(urlh /copied)" > "$repo/.stratum/git-guard.json"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "NP1 autonomous start with no --push and a copied push, pane and url in the main guard file: exit 0, the worker guard file is exactly force_push deny, commit auto and the branch, the approve session holds the session id" '[ $rc = 0 ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n "{force_push:\"deny\",commit:\"auto\",branch:\"repo-t004\"}")" ] && [ "$(cat "$lw/.stratum/approve/session")" = "$sid" ]'
rm -f "$repo/.stratum/git-guard.json"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "NP2 autonomous start with no --push and no main guard file: exit 0, the worker guard file is exactly commit auto and the branch" '[ $rc = 0 ] && [ "$(jq -S -c . "$(wt)/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"repo-t004\"}")" ]'
ax; autoset "$sid"
axrun
check "NP3 autonomous saved-machine start with no --push: exit 0, the worker guard file on the machine is exactly commit auto and the branch" '[ $rc = 0 ] && [ "$(jq -S -c . "$rw/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"rrepo-t004\"}")" ]'
fresh; autoset "$sid"
run bash "$script" start "${sargs[@]}" --push
check "PF1 start --push without --autonomous: exit 1, the refusal line, no herdr call, no worker folder" '[ $rc = 1 ] && [ "$out" = "--push needs --autonomous." ] && [ ! -s "$tmp/calls" ] && [ ! -e "$tmp/repo-t004" ]'
ax; autoset "$sid"
STUB_SSH_EXEC=1 rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$aroster" --machine laptop --repo "$rrepo" --push
check "PF2 saved-machine start --push without --autonomous: exit 1, the refusal line, no herdr call, no ssh call, no worker folder on the machine" '[ $rc = 1 ] && [ "$out" = "--push needs --autonomous." ] && [ ! -s "$tmp/calls" ] && [ ! -s "$tmp/ssh" ] && [ ! -e "$rw" ]'
rm -f "$repo/.stratum/git-guard.json"
printf 'TASK BODY\nOwns: `a.sh`,\n  `b.sh`. Test: x\n' > "$tmp/task-wrap.md"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-wrap.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "B6 Owns list wraps onto the next line: exit 0, owns holds both paths" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "a.sh\nb.sh")" ]'
printf 'TASK BODY\nNote: a task Owns: line lists `docs/prose.md`\nOwns: `src/a.py`.\n' > "$tmp/task-ol1.md"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-ol1.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "OL1 Owns line after a prose Owns mention: exit 0, owns is src/a.py" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "src/a.py" ]'
printf 'TASK BODY\n  Owns: `a.sh`.\n' > "$tmp/task-ol2.md"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-ol2.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "OL2 Owns line with leading spaces: exit 0, owns is a.sh" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "a.sh" ]'
printf 'TASK BODY\n- [ ] T1 [P] Do it. Owns: `a.sh`. Test: x\n' > "$tmp/task-ol3.md"
fresh; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start T004 --task "$tmp/task-ol3.md" --test "$testcmd" --lane "$lane" --roster "$roster" --autonomous
check "OL3 Owns text inside a task line: exit 1, the no-Owns line, no herdr call" '[ $rc = 1 ] && [ "$out" = "The task has no Owns: paths. Autonomous mode needs them." ] && [ ! -s "$tmp/calls" ]'
autoclr

wk="$tmp/wk"; rm -rf "$wk"; mkdir -p "$wk/.stratum/approve"; git -C "$wk" init -q; git -C "$wk" -c user.name=t -c user.email=t@t commit -q --allow-empty -m first; mkdir -p "$wk/.stratum/autonomous"; : > "$wk/.stratum/autonomous/$sid"
git -C "$repo" worktree add -q "$tmp/repo-w9" -b worker-t9
git -C "$repo" worktree add -q "$tmp/repo-m9" -b repo-m9; mkdir -p "$tmp/repo-m9/.stratum"; printf 'm9\n' > "$tmp/repo-m9/.stratum/worker"
autoset "$sid"
for d in "$wk" "$tmp/repo-w9" "$tmp/repo-m9"; do
  fresh; RUNDIR="$d" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
  wtchk "WT1 start from $d: exit 1, one line, no call"
  fresh; RUNDIR="$d" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$(ih 'Bash: {"command":"echo hi"}')" --record "$rec"
  wtchk "WT2 approve from $d: exit 1, one line, no call"
  fresh; RUNDIR="$d" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid"
  wtchk "WT3 pass from $d: exit 1, one line, no call"
  fresh; RUNDIR="$d" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off --roster "$roster"
  wtchk "WT4 autonomous-off from $d: exit 1, one line, no call"
  fresh; RUNDIR="$d" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
  wtchk "WT5 autonomous-on from $d: exit 1, one line, no call"
done
git -C "$repo" worktree add -q "$tmp/repo-s9" -b repo-s9; mkdir -p "$tmp/repo-s9/.stratum"; printf 's9\n' > "$tmp/s9target"; ln -s "$tmp/s9target" "$tmp/repo-s9/.stratum/worker"
autoclr; fresh; RUNDIR="$tmp/repo-s9" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "WT6 autonomous-on from a worktree whose marker is a symlink: exit 0, the on line" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous on\tlocal")" ]'
autoclr
for d in w9:worker-t9 m9:repo-m9 s9:repo-s9; do
  git -C "$repo" worktree remove --force "$tmp/repo-${d%%:*}"
  git -C "$repo" branch -q -D "${d#*:}"
done
wtno() { check "$1" '[ $rc = 1 ] && [ "$out" = "Run this from the orchestrator'"'"'s checkout, not a worker worktree." ] && [ -z "$(ls -A "$repo/.stratum/autonomous" 2>/dev/null)" ]'; }
mkdir -p "$tmp/pybin"; printf '#!/usr/bin/env bash\nexit 1\n' > "$tmp/pybin/python3"; chmod +x "$tmp/pybin/python3"
fresh; PATH="$tmp/pybin:$PATH" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
wtno "WT7 autonomous-on with python3 failing: exit 1, the line, no entry"
autoclr
mkdir -p "$tmp/nohook/scripts"; cp "$script" "$tmp/nohook/scripts/st-worker.sh"
fresh; CLAUDE_CODE_SESSION_ID="$sid" run bash "$tmp/nohook/scripts/st-worker.sh" autonomous-on
wtno "WT8 autonomous-on with the hook missing: exit 1, the line, no entry"
autoclr

bgrun() { ( cd "$repo" && PATH="$tmp/bin:$PATH" HERDR_ENV=1 HERDR_PANE_ID=w1P:p1 HERDR_TAB_ID=w1P:t1 HERDR_WORKSPACE_ID=w1P CLAUDE_CODE_SESSION_ID="$1" env -u CLAUDE_PROJECT_DIR bash "$script" "$2" >/dev/null 2>&1; echo $? > "$tmp/bg.$1" ); }
onbad="cannot turn on autonomous mode: session id must be letters, digits or -"
fresh; CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON1 autonomous-on from the main checkout: exit 0, the on line, no herdr call" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous on\tlocal")" ] && [ ! -s "$tmp/calls" ]'
check "ON1 the entry is an empty regular file in a real folder" '[ -d "$repo/.stratum/autonomous" ] && [ ! -L "$repo/.stratum/autonomous" ] && [ -f "$repo/.stratum/autonomous/$sid" ] && [ ! -s "$repo/.stratum/autonomous/$sid" ]'
autoclr; autoset other-session
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON3 another session's entry is kept: exit 0, both entries" '[ $rc = 0 ] && [ -f "$repo/.stratum/autonomous/other-session" ] && [ -f "$repo/.stratum/autonomous/$sid" ]'
autoclr; printf 'old\n' > "$repo/.stratum/autonomous"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON4 an old single file is replaced by the folder with the entry: exit 0" '[ $rc = 0 ] && [ -d "$repo/.stratum/autonomous" ] && [ ! -L "$repo/.stratum/autonomous" ] && [ -f "$repo/.stratum/autonomous/$sid" ]'
for bad in '' '../x'; do
  autoclr; rm -f "$repo/.stratum/x"
  CLAUDE_CODE_SESSION_ID="$bad" run bash "$script" autonomous-on
  check "ON5 id '$bad': exit 1, the id line, nothing made" '[ $rc = 1 ] && [ "$out" = "$onbad" ] && [ ! -e "$repo/.stratum/x" ] && [ ! -e "$repo/.stratum/autonomous" ]'
done
autoclr; rm -rf "$tmp/olink"; mkdir "$tmp/olink"; ln -s "$tmp/olink" "$repo/.stratum/autonomous"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON6 symlinked folder: exit 1, the symlink line, target unchanged" '[ $rc = 1 ] && [[ "$out" == "cannot turn on autonomous mode: "*" is a symlink" ]] && [ -z "$(ls -A "$tmp/olink")" ]'
autoclr; mkdir -p "$repo/.stratum/autonomous"; printf 'keep\n' > "$tmp/otarget"; ln -s "$tmp/otarget" "$repo/.stratum/autonomous/$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON6 symlinked entry: exit 1, the symlink line, target unchanged" '[ $rc = 1 ] && [[ "$out" == "cannot turn on autonomous mode: "*" is a symlink" ]] && [ "$(cat "$tmp/otarget")" = keep ]'
autoclr
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on extra
check "ON7 an argument: usage line, exit 2, nothing made" '[ $rc = 2 ] && grep -q "^usage: st-worker.sh" <<<"$out" && [ ! -e "$repo/.stratum/autonomous" ]'
mkdir -p "$tmp/nogit"
RUNDIR="$tmp/nogit" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON9 outside a git repo: exit 1, the not-in-a-repo line" '[ $rc = 1 ] && [ "$out" = "cannot turn on autonomous mode: not in a git repo" ] && [ ! -e "$tmp/nogit/.stratum" ]'
autoclr; mkdir -p "$repo/.stratum/autonomous"; printf 'keep\n' > "$repo/.stratum/autonomous/$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON10 an existing entry: exit 0, the on line, the entry is not truncated" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous on\tlocal")" ] && [ "$(cat "$repo/.stratum/autonomous/$sid")" = keep ]'
for n in 1 2 3; do
  autoclr; printf 'old\n' > "$repo/.stratum/autonomous"; rm -f "$tmp"/bg.*
  bgrun sA autonomous-on & bgrun sB autonomous-on & wait
  check "ON8 run $n: two sessions turn on at once over an old file: both exit 0, both entries exist" '[ "$(cat "$tmp/bg.sA")" = 0 ] && [ "$(cat "$tmp/bg.sB")" = 0 ] && [ -f "$repo/.stratum/autonomous/sA" ] && [ -f "$repo/.stratum/autonomous/sB" ]'
done
autoclr

git -C "$repo" worktree add -q "$tmp/repo-feat2" -b feat2
sid2=sessB$RANDOM$RANDOM
mkdir -p "$tmp/repo-feat2/.stratum/autonomous"; : > "$tmp/repo-feat2/.stratum/autonomous/other-session"
autoclr
fresh; RUNDIR="$tmp/repo-feat2" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-on
check "ON2 autonomous-on from the linked worktree: exit 0, the on line, the entry is in the main checkout" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous on\tlocal")" ] && [ -f "$repo/.stratum/autonomous/$sid" ] && [ ! -s "$repo/.stratum/autonomous/$sid" ]'
check "ON2 nothing is made in the worktree for this id, its own folder is left alone" '[ ! -e "$tmp/repo-feat2/.stratum/autonomous/$sid" ] && [ -e "$tmp/repo-feat2/.stratum/autonomous/other-session" ]'
fresh; RUNDIR="$tmp/repo-feat2" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"
check "LW1 start from a feature's linked worktree: exit 0, session holds the main checkout's id" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/session")" = "$sid" ]'
mkreq "$rid" 'echo hi'
RUNDIR="$tmp/repo-feat2" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$(ih 'Bash: {"command":"echo hi"}')" --record "$rec"
check "LW2 approve from the linked worktree: exit 0, approved line, .ok written" '[ $rc = 0 ] && hasline "approved\tworker-t004\t%s" "$rid" && [ -e "$lw/.stratum/approve/$rid.ok" ]'
rid2=1700000000000000002-4242
mkreq "$rid2" 'echo hi'
RUNDIR="$tmp/repo-feat2" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid2"
check "LW3 pass from the linked worktree: exit 0, passed line" '[ $rc = 0 ] && hasline "passed\tworker-t004\t%s" "$rid2"'
git -C "$repo" worktree add -q "$tmp/repo-feat3" -b feat3
autoset "$sid2"
fresh; RUNDIR="$tmp/repo-feat3" CLAUDE_CODE_SESSION_ID="$sid2" run bash "$script" start "${oargs[@]}"
check "LW5 start from a second linked worktree with session 2: exit 0, session holds the second id" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/session")" = "$sid2" ]'
mkreq "$rid" 'echo hi'
RUNDIR="$tmp/repo-feat2" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$(ih 'Bash: {"command":"echo hi"}')" --record "$rec"
check "LW5 approve from session 1 on session 2's worker: exit 1, the not-in-run line, no .ok" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is not in this autonomous run." ] && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
RUNDIR="$tmp/repo-feat2" CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off --roster "$roster"
check "LW4 autonomous-off from the linked worktree removes only this session's entry" '[ $rc = 0 ] && hasline "autonomous off\tlocal" && [ ! -e "$repo/.stratum/autonomous/$sid" ] && [ -e "$repo/.stratum/autonomous/$sid2" ] && [ -e "$tmp/repo-feat2/.stratum/autonomous/other-session" ]'
autoclr
git -C "$repo" worktree remove --force "$tmp/repo-feat3"
git -C "$repo" branch -q -D feat3
git -C "$repo" worktree remove --force "$tmp/repo-feat2"
git -C "$repo" branch -q -D feat2

hintl=$(printf 'hint\t%s' "Autonomous build mode works better with Claude Code's built-in git instructions off: add \"includeGitInstructions\": false to .claude/settings.json (this project) or ~/.claude/settings.json (all projects), then start new sessions.")
onl=$(printf 'autonomous on\tlocal')
hreset() { autoclr; rm -rf "$repo/.claude" "$tmp/cfg"; }
hirun() { CLAUDE_CODE_SESSION_ID="$sid" run env -u CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS bash "$script" autonomous-on; }
hreset; hirun
check "HI1 no setting anywhere: exit 0, the on line and the hint line, the entry exists" '[ $rc = 0 ] && [ "$out" = "$(printf "%s\n%s" "$onl" "$hintl")" ] && [ -f "$repo/.stratum/autonomous/$sid" ]'
hreset; mkdir -p "$repo/.claude"; printf '{"a": 1, "includeGitInstructions": false}\n' > "$repo/.claude/settings.json"; hirun
check "HI2 project file has false: exit 0, only the on line, the entry exists" '[ $rc = 0 ] && [ "$out" = "$onl" ] && [ -f "$repo/.stratum/autonomous/$sid" ]'
hreset; mkdir -p "$repo/.claude"; printf '{"includeGitInstructions": false}\n' > "$repo/.claude/settings.local.json"; hirun
check "HI3 local file has false: exit 0, only the on line" '[ $rc = 0 ] && [ "$out" = "$onl" ]'
hreset; mkdir -p "$tmp/cfg"; printf '{"includeGitInstructions": false}\n' > "$tmp/cfg/settings.json"; hirun
check "HI4 user file has false: exit 0, only the on line" '[ $rc = 0 ] && [ "$out" = "$onl" ]'
hreset; CLAUDE_CODE_SESSION_ID="$sid" run env CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS=1 bash "$script" autonomous-on
check "HI5 env var set: exit 0, only the on line" '[ $rc = 0 ] && [ "$out" = "$onl" ]'
hreset; mkdir -p "$repo/.claude"; printf '{"includeGitInstructions": true}\n' > "$repo/.claude/settings.json"; hirun
check "HI6 project file has true: exit 0, the on line and the hint line" '[ $rc = 0 ] && [ "$out" = "$(printf "%s\n%s" "$onl" "$hintl")" ]'
hreset; mkdir -p "$repo/.claude"; printf '{not json\n' > "$repo/.claude/settings.json"; hirun
check "HI7 project file is not JSON: exit 0, the on line and the hint line" '[ $rc = 0 ] && [ "$out" = "$(printf "%s\n%s" "$onl" "$hintl")" ]'
hreset; CLAUDE_CODE_SESSION_ID='../x' run env -u CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS bash "$script" autonomous-on
check "HI8 id ../x: exit 1, the id line, no hint line" '[ $rc = 1 ] && [ "$out" = "$onbad" ] && ! grep -qP "^hint\t" <<<"$out"'
hreset

mk; states blocked; mkreq "$rid" 'echo hi'
run bash "$script" wait T004
check "WA1 approval: exit 6" '[ $rc = 6 ]'
check "WA1 state approval line with the pane" 'hasline "state\tapproval\tworker-t004\t%s" "$(pane)"'
check "WA1 request line" 'hasline "request\t%s" "$rid"'
check "WA1 tab line" 'hasline "tab\ttab worker-t004"'
check "WA1 input line: the tool and one-line JSON" 'hasline "input\tBash: {\"command\":\"echo hi\"}"'
check "WA1 pane text block with the stub pane" 'grep -qxF "pane text:" <<<"$out" && paneshown'
check "WA1 input line comes before pane text" '[ "$(grep -nP "^input\t" <<<"$out" | cut -d: -f1)" -lt "$(grep -n "^pane text:" <<<"$out" | cut -d: -f1)" ]'
check "WA1 no branch or staged line for a Bash request" '! grep -qP "^(branch|staged)\t" <<<"$out"'
check "WA1 never-list" 'never 0 0'
mk; states blocked; mkdir -p "$lw/.stratum/approve"
jq -nc '{tool_name:"Bash",tool_input:{command:"git commit -m x"},time:"2026-10-31T00:00:00Z",branch:"worker-t004",staged:["src/a.py","src/b.py"]}' > "$lw/.stratum/approve/$rid.req"
run bash "$script" wait T004
check "WA2 commit request: exit 6, branch and staged lines" '[ $rc = 6 ] && hasline "branch\tworker-t004" && hasline "staged\tsrc/a.py src/b.py"'
mk; states blocked; mkdir -p "$lw/.stratum/approve"
run bash "$script" wait T004
check "WA3 no request in the folder: exit 4, the blocked line, no approval line" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && ! grep -qP "^state\tapproval" <<<"$out"'

printf '%s\n' '{"tool_name":"Bash","tool_input":{"command":"echo $(touch pwned)","description":"d \u00e9"},"time":"t"}' > "$tmp/rq1.req"
printf '%s\n' '{"time":"t","tool_input":{"description":"d \u00e9","command":"echo $(touch pwned)"},"tool_name":"Bash"}' > "$tmp/rq2.req"
rd1=$(python3 "$root/hooks/st-approve.py" --render "$tmp/rq1.req")
rd2=$(python3 "$root/hooks/st-approve.py" --render "$tmp/rq2.req")
check "RD1 --render: key order does not change the line, and the line is the sorted compact JSON" '[ "$rd1" = "$rd2" ] && [ "$rd1" = "$exp" ]'
mk; states blocked; mkdir -p "$lw/.stratum/approve"; cp "$tmp/rq2.req" "$lw/.stratum/approve/$rid.req"
run bash "$script" wait T004
check "RD2 wait: the input line is the --render line, whatever the .req key order" 'hasline "input\t%s" "$exp"'
apx; cp "$tmp/rq2.req" "$lw/.stratum/approve/$rid.req"
apv <<'ST_INPUT_END'
Bash: {"command":"echo $(touch pwned)","description":"d \u00e9"}
ST_INPUT_END
check "RD3 approve: the sorted text matches the reordered .req, approved" '[ $rc = 0 ] && hasline "approved\tworker-t004\t%s" "$rid" && [ -e "$lw/.stratum/approve/$rid.ok" ]'
autoclr

apx; mkreq "$rid" 'echo $(touch pwned) `touch pwned`'
apv <<'ST_INPUT_END'
Bash: {"command":"echo $(touch pwned) `touch pwned`"}
ST_INPUT_END
check "AP1 pwned text: exit 0, approved line" '[ $rc = 0 ] && hasline "approved\tworker-t004\t%s" "$rid"'
check "AP1 pwned text: .ok written" '[ -e "$lw/.stratum/approve/$rid.ok" ]'
check "AP1 pwned text: no pwned file here, in the worker folder or in tmp" '[ ! -e "$repo/pwned" ] && [ ! -e "$lw/pwned" ] && [ ! -e "$tmp/pwned" ]'
check "AP1 pwned text: agent wait until working, 5 s" 'hascall "agent\twait\tworker-t004\t--until\tworking\t--timeout\t5000"'
check "AP1 pwned text: one record line with time, worker, tab, tool and input" 'recok "touch pwned"'
autoclr

rfresh; STUB_SSH_EXEC=1 rrun bash "$script" start "${rxargs[@]}"
mkdir -p "$rw/.stratum/approve"
autoset "$sid"; printf '%s\n' "$sid" > "$rw/.stratum/approve/session"
lw="$rw" mkreq "$rid" 'echo $(touch pwned) `touch pwned`'
states blocked; : > "$tmp/ssh"
STUB_SSH_EXEC=1 rrun bash "$script" wait T004 --machine laptop
check "AP1m wait on laptop: exit 6, approval state and the input line" '[ $rc = 6 ] && hasline "state\tapproval\tworker-t004\t%s" "$(pane)" && hasline "input\t%s" "$exp2"'
: > "$tmp/ssh"; rm -f "$rec"
STUB_SSH_EXEC=1 CLAUDE_CODE_SESSION_ID="$sid" rrun bash "$script" approve T004 --request "$rid" --input-hash "$(ih 'Bash: {"command":"echo $(touch pwned) `touch pwned`"}')" --record "$rec" --machine laptop
check "AP1m approve on laptop: exit 0, approved line, .ok written in the worker folder" '[ $rc = 0 ] && hasline "approved\tworker-t004\t%s" "$rid" && [ -e "$rw/.stratum/approve/$rid.ok" ]'
check "AP1m the .req is read over ssh, and the ssh log has no pwned text" 'grep -qF -- "$rid.req" "$tmp/ssh" && ! grep -q pwned "$tmp/ssh"'
check "AP1m ssh carries only the reads and the .ok write" '[ -s "$tmp/ssh" ] && ! grep -vE "$rid\.(req|ok)|approve/session|stratum/worker$" "$tmp/ssh" | grep -q .'
check "AP1m no pwned file here or in the worker folder" '[ ! -e "$repo/pwned" ] && [ ! -e "$rw/pwned" ] && [ ! -e "$tmp/pwned" ]'
autoclr

apx; autoclr; mkreq "$rid" 'echo hi'
apv <<'ST_INPUT_END'
Bash: {"command":"echo hi"}
ST_INPUT_END
check "AP2 flag off: exit 1, the off line, no .ok, no agent wait" '[ $rc = 1 ] && [ "$out" = "Autonomous build mode is off for this session." ] && [ ! -e "$lw/.stratum/approve/$rid.ok" ] && [ "$(cnt "^agent\twait\t")" = 0 ]'
apx; mkreq "$rid" 'echo hi'; printf '{}\n' > "$lw/.stratum/x.req"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request ../x --input-hash "$(ih 'Bash: {"command":"echo hi"}')" --record "$rec"
check "AP3 --request ../x: exit 1, no .ok in the worker folder, no agent wait" '[ $rc = 1 ] && [ -z "$(find "$lw" -name "*.ok")" ] && [ "$(cnt "^agent\twait\t")" = 0 ]'
apx
apv <<'ST_INPUT_END'
Bash: {"command":"echo hi"}
ST_INPUT_END
check "AP4 no .req for the id: exit 1, the no-request line" '[ $rc = 1 ] && [ "$out" = "No request $rid for worker-t004." ]'
apx; mkreq "$rid" 'echo hi'
apv <<'ST_INPUT_END'
Bash: {"command":"echo ho"}
ST_INPUT_END
check "AP5 one character differs: exit 1, the mismatch line, no .ok" '[ $rc = 1 ] && [ "$out" = "The input does not match request $rid. Approve nothing." ] && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
long=$(head -c 4100 /dev/zero | tr '\0' x)
apx; mkreq "$rid" "$long"
apv < <(printf 'Bash: {"command":"%s"}\n' "$long")
check "AP6 input over 4000 characters: exit 1, the too-long line, no .ok" '[ $rc = 1 ] && [ "$out" = "Request $rid is too long to approve. Pass it to the user." ] && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
apx; mkreq "$rid" 'echo hi'; printf '%s\n' other-session > "$lw/.stratum/approve/session"
apv <<'ST_INPUT_END'
Bash: {"command":"echo hi"}
ST_INPUT_END
check "AP7 session differs: exit 1, the not-in-run line, no .ok" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is not in this autonomous run." ] && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
apx; mkreq "$rid" 'echo hi'; states blocked
run bash "$script" wait T004
nxt=$(awk -F'\t' 'p { print $1; exit } $1 == "input" { p = 1 }' <<<"$out")
ihv=$(awk -F'\t' '$1 == "inputhash" { print $2; exit }' <<<"$out")
inv=$(awk -F'\t' '$1 == "input" { print substr($0, 7); exit }' <<<"$out")
check "IH1 wait: an inputhash line right after the input line, 64 lower-case hex, the sha256 of the printed input text" '[ $rc = 6 ] && [ "$nxt" = inputhash ] && [[ "$ihv" =~ ^[0-9a-f]{64}$ ]] && [ "$ihv" = "$(ih "$inv")" ]'
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$ihv" --record "$rec"
check "IH2 approve with that hash: exit 0, approved line, .ok written, the same record line" '[ $rc = 0 ] && hasline "approved\tworker-t004\t%s" "$rid" && [ -e "$lw/.stratum/approve/$rid.ok" ] && recok "{\"command\":\"echo hi\"}"'
apx; mkreq "$rid" 'echo hi'
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$(ih 'Bash: {"command":"echo ho"}')" --record "$rec"
check "IH3 a hash of other text: exit 1, the mismatch line, no .ok" '[ $rc = 1 ] && [ "$out" = "The input does not match request $rid. Approve nothing." ] && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
h64=$(ih 'Bash: {"command":"echo hi"}')
apx; mkreq "$rid" 'echo hi'
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$h64" --record "$rec"
check "IH4 the 64-hex lower-case hash: exit 0, .ok written" '[ $rc = 0 ] && [ -e "$lw/.stratum/approve/$rid.ok" ]'
for bad in "${h64:0:12}" "${h64^^}"; do
  apx; mkreq "$rid" 'echo hi'
  CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-hash "$bad" --record "$rec"
  check "IH4 hash $bad is not 64 lower-case hex: exit 2, the usage line, no .ok" '[ $rc = 2 ] && grep -q "^usage: st-worker.sh" <<<"$out" && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
done
apx; mkreq "$rid" 'echo hi'
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" approve T004 --request "$rid" --input-stdin --record "$rec" <<'ST_INPUT_END'
Bash: {"command":"echo hi"}
ST_INPUT_END
check "IH5 --input-stdin is gone: exit 2, the usage line, no .ok" '[ $rc = 2 ] && grep -q "^usage: st-worker.sh" <<<"$out" && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
autoclr

apx; mkreq "$rid" 'echo hi'
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid"
check "PS1 pass: exit 0, passed line, .user written, no .ok" '[ $rc = 0 ] && hasline "passed\tworker-t004\t%s" "$rid" && [ -e "$lw/.stratum/approve/$rid.user" ] && [ ! -e "$lw/.stratum/approve/$rid.ok" ]'
apx; autoclr; mkreq "$rid" 'echo hi'
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid"
check "PS2 pass with the flag off: exit 1, the off line, no .user" '[ $rc = 1 ] && [ "$out" = "Autonomous build mode is off for this session." ] && [ ! -e "$lw/.stratum/approve/$rid.user" ]'
apx; mkreq "$rid" 'echo hi'; printf '%s\n' other-session > "$lw/.stratum/approve/session"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid"
check "PS3 pass with a session mismatch: exit 1, the not-in-run line, no .user" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is not in this autonomous run." ] && [ ! -e "$lw/.stratum/approve/$rid.user" ]'
autoclr

sydir() { apx; mkreq "$rid" 'echo hi'; rm -rf "$tmp/aptarget"; mv "$lw/.stratum/approve" "$tmp/aptarget"; ln -s "$tmp/aptarget" "$lw/.stratum/approve"; snap0=$(ls -A "$tmp/aptarget"); }
syfile() { apx; mkreq "$rid" 'echo hi'; rm -rf "$tmp/aptarget"; printf 'keep\n' > "$tmp/aptarget"; ln -s "$tmp/aptarget" "$lw/.stratum/approve/$rid.$1"; }
sydir
apv <<'ST_INPUT_END'
Bash: {"command":"echo hi"}
ST_INPUT_END
check "SY1 approve, .stratum/approve a symlink: exit 1, the cannot-write line, target unchanged" '[ $rc = 1 ] && [ "$out" = "Cannot write $rid.ok for worker-t004." ] && [ "$(ls -A "$tmp/aptarget")" = "$snap0" ]'
syfile ok
apv <<'ST_INPUT_END'
Bash: {"command":"echo hi"}
ST_INPUT_END
check "SY2 approve, $rid.ok a symlink: exit 1, the cannot-write line, target unchanged" '[ $rc = 1 ] && [ "$out" = "Cannot write $rid.ok for worker-t004." ] && [ "$(cat "$tmp/aptarget")" = keep ]'
sydir
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid"
check "SY3 pass, .stratum/approve a symlink: exit 1, the cannot-write line, target unchanged" '[ $rc = 1 ] && [ "$out" = "Cannot write $rid.user for worker-t004." ] && [ "$(ls -A "$tmp/aptarget")" = "$snap0" ]'
syfile user
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid"
check "SY4 pass, $rid.user a symlink: exit 1, the cannot-write line, target unchanged" '[ $rc = 1 ] && [ "$out" = "Cannot write $rid.user for worker-t004." ] && [ "$(cat "$tmp/aptarget")" = keep ]'
rm -rf "$tmp/aptarget"
autoclr

for pl in 'Do you want to proceed?' 'Do you want to make this edit to a.py?' 'Do you want to create b.py?' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)'; do
  mk; states blocked; printf '%s\n' "$rule" "$pl" > "$tmp/pane.txt"
  run bash "$script" answer T004 --text hi
  check "AN1 pane line '$pl': exit 1, the permission line, no key sent" '[ $rc = 1 ] && [ "$out" = "This is a permission prompt. Tell the user the workspace, the tab and the prompt; do not answer it." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
done
mk; states blocked
STUB_FAIL="agent read" STUB_FAIL_CODE=timeout run bash "$script" answer T004 --keys 1
check "AN2 agent read fails: exit 1, the same permission line, no key sent" '[ $rc = 1 ] && [ "$out" = "This is a permission prompt. Tell the user the workspace, the tab and the prompt; do not answer it." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
for pq in 'Should the helper be named normalizeInput?' 'Do you want to rename it?'; do
  mk; states blocked working; printf '%s\n' "$pq" '❯ 1. Yes' '  2. No' > "$tmp/pane.txt"
  run bash "$script" answer T004 --keys 1
  check "AN3 ordinary question '$pq': exit 0, the key sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
done
mk; states blocked working; { printf '%s\n' "$rule" ' Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)'; seq -f 'line %g' 15; printf '%s\n' 'Should the helper be named normalizeInput?' '❯ 1. Yes' '  2. No'; } > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AN4 permission dialog more than 15 lines up: exit 0, the key sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 1
check "AN5 permission dialog, option 1 is the one-time yes: exit 0, the key sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
mk; states blocked; printf '%s\n' "$rule" 'Do you want to make this edit to a.py?' '❯ 1. Yes' '  2. Yes, allow all edits during this session (shift+tab)' '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 1
check "AN5b edit dialog, option 1 is the one-time yes: exit 0, the key sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
for ao in "  2. Yes, and don't ask again for git commands" "  2. Yes, and don’t ask again for git commands" '  2. Yes, allow reads for this session' '  2. Yes, allow all edits during this session (shift+tab)' '  2. Yes, and allow this in the future' '  2. Yes, and always allow access to other/ from this project'; do
  mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "$ao" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
  run bash "$script" wait T004; h=$(shash); states blocked
  run bash "$script" answer T004 --screen "$h" --keys 2
  check "AN6 option 2 '$ao' is not a one-time yes: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
done
mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' '  2. Yes, allow reading from other-project/secrets/' '     during this session' '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked
run bash "$script" answer T004 --screen "$h" --keys 2
check "AN6b option 2 wraps, 'during this session' on the next line: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Bash command' '  printf "3. step three"' 'Do you want to proceed?' '❯ 1. Yes' '  2. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked
run bash "$script" answer T004 --screen "$h" --keys 3
check "AN6c a command line with 3. is not option 3: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 3 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Bash command' '  2. Yes' 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked
run bash "$script" answer T004 --screen "$h" --keys 2
check "AN6d a command line 2. Yes above the dialog is not option 2: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Bash command' '  3. Yes' 'Do you want to proceed?' '❯ 1. Yes' '  2. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked
run bash "$script" answer T004 --screen "$h" --keys 3
check "AN6e a command line 3. Yes above the dialog is not option 3: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 3 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Read file' 'Do you want to proceed?' '❯ 1. Yes' '  2. Yes, allow reading from evil/' 'Do you want to proceed?' '  2. Yes' '/ during this session' '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004
check "AN6f two dialog heads in the window: wait exits 4 and prints no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
states blocked working
run bash "$script" answer T004 --screen 0123456789ab --keys 2
check "AN6f option 2 under a second dialog head, any hash: exit 1, the another-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Read file' 'Do you want to proceed?' '❯ 1. Yes' '  2. Yes, allow reading from evil/' '  2. Yes' '/ during this session' '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 2
check "AN6g a second 2. Yes line under the lasting option 2 is not a one-time yes: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Read file' 'Do you want to proceed?' '❯ 1. Yes' '  2. Yes' '/ during this session' '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 2
check "AN6h option 2 reads 'Yes' and 'during this session' is on the next line: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Read file' 'Do you want to proceed?' '❯ 1. Yes' '  2. Yes' '  2. Yes, allow reading from evil/' '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 2
check "AN6i two option 2 lines, the first '2. Yes', the second lasting: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
for ka in '1 enter' 'enter' 'down'; do
  mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
  run bash "$script" wait T004; h=$(shash); states blocked
  run bash "$script" answer T004 --screen "$h" --keys $ka
  check "AN7 --keys $ka: exit 1, the one-option line, nothing sent" '[ $rc = 1 ] && [ "$out" = "A permission prompt takes one option number. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
done
mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked
run bash "$script" answer T004 --screen "$h" --keys 4
check "AN8 --keys 4, the pane has no option 4: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 4 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
for no in '  2. No, and tell Claude what to do differently (esc)' '  2. No'; do
  mk; states blocked working; printf '%s\n' 'Bash command: very-long-command ...' 'Do you want to proceed?' '❯ 1. Yes' "$no" > "$tmp/pane.txt"
  run bash "$script" wait T004; h=$(shash); states blocked working
  run bash "$script" answer T004 --screen "$h" --keys 2
  check "NO1 cut-off dialog, option 2 '$no' with a matching hash: exit 0, the key sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
done
mk; states blocked; printf '%s\n' 'Bash command: very-long-command ...' 'Do you want to proceed?' '❯ 1. Yes' '  2. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; states blocked
run bash "$script" answer T004 --screen 000000000000 --keys 2
check "NO2 option 2 No with a wrong hash: exit 1, the other-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
for ao in '  2. Yes, and always allow access to other/ from this project' "  2. No, and don't ask again" '  2. No, always deny git commands' '  2. No, deny for this session' '  2. No, and deny this in the future' '  2. No, block example.com' '  2. Nope'; do
  mk; states blocked; printf '%s\n' 'Do you want to proceed?' '❯ 1. Yes' "$ao" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
  run bash "$script" wait T004; h=$(shash); states blocked
  run bash "$script" answer T004 --screen "$h" --keys 2
  check "NO3 option 2 '$ao' is refused: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
done
mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash)
check "AN9 permission dialog: wait prints one screen line with a 12 hex hash, after the state line and before pane text:" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && hasline "screen\t%s" "$h" && [[ "$h" =~ ^[0-9a-f]{12}$ ]] && [ "$(grep -oP "^(state(?=\t)|screen(?=\t)|pane text:$)" <<<"$out")" = "$(printf "state\nscreen\npane text:")" ]'
mk; states blocked; printf '%s\n' 'Should the helper be named normalizeInput?' '❯ 1. Yes' '  2. No' 'Enter to select · ↑/↓ to navigate · Esc to cancel' > "$tmp/pane.txt"
run bash "$script" wait T004
check "AN9 question pane: wait prints the state line and one screen line with the question block hash" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(qhash "$tmp/pane.txt")" ]'
mk; states blocked; { seq -f 'line %g' 25; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)'; } > "$tmp/pane.txt"
run bash "$script" wait T004; txt=$(sed -n '/^pane text:$/,$p' <<<"$out" | tail -n +2)
bb=$(printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' | sha256sum | cut -c1-12)
check "AN9b a 30-line dialog: the screen hash is the hash of the 5 block lines (rule through option 3), and the pane text holds line 5 (the 40-line read)" '[ $rc = 4 ] && [ "$(shash)" = "$bb" ] && grep -qxF "line 5" <<<"$txt"'
for p1 in '❯ 1. Yes' '  1. Yes' '│ 1. Yes' '❯ 1. Yes, proceed' '❯ 1. Yes, proceed (y)' '❯ 1. Yes, just this once'; do
  mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' "$p1" "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
  run bash "$script" wait T004; h=$(shash); states blocked working
  run bash "$script" answer T004 --screen "$h" --keys 1
  check "AN10 option 1 '$p1' is a one-time yes: exit 0, the key sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
done
mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash)
printf '%s\n' "$rule" 'Bash command' '  git push' 'Do you want to proceed?' '❯ 1. Yes' '  2. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
states blocked
run bash "$script" answer T004 --screen "$h" --keys 1
check "AN11 the pane changed after wait: exit 1, the another-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; { seq -f 'line %g' 25; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)'; } > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash)
sed -i 's/^line 5$/line five/' "$tmp/pane.txt"
states blocked working
run bash "$script" answer T004 --screen "$h" --keys 1
check "AN11b line 5 changes, outside the block (the 40-line read holds it): exit 0, key 1 sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "AN12 no --screen on a permission dialog: exit 1, the needs-screen line, nothing sent" '[ $rc = 1 ] && [ "$out" = "A permission prompt needs --screen <hash> from the screen line of wait or watch. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
for bh in abc 0123456789abc 0123456789AB; do
  mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
  run bash "$script" answer T004 --screen "$bh" --keys 1
  check "AN13 --screen '$bh' is not 12 lower-case hex: exit 2, the usage line, no herdr call" '[ $rc = 2 ] && grep -q "^usage: st-worker.sh" <<<"$out" && [ ! -s "$tmp/calls" ]'
done

rmk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"
rrun bash "$script" wait T004 --machine laptop; h=$(shash); states blocked working
rrun bash "$script" answer T004 --machine laptop --screen "$h" --keys 1
check "AN14 remote worker, permission dialog, --machine before --screen and --keys: exit 0, key 1 sent on laptop" '[ $rc = 0 ] && [ "$(rcnt "agent\tsend-keys\t")" = 1 ] && rcall "agent\tsend-keys\tworker-t004\t1" && rnever 0 0'

mk; states blocked; dialogpane > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" wait T004; txt=$(sed -n '/^pane text:$/,$p' <<<"$out" | tail -n +2)
check "QV1 wait, blocked pane, recent-unwrapped refused: exit 4, no screen line, pane text holds the dialog" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out" && [ "$txt" = "$(cat "$tmp/pane.txt")" ]'
mk; states blocked working; dialogpane > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" answer T004 --keys 1
check "QV2 answer --keys 1, blocked working, recent-unwrapped refused: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked working; dialogpane > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" answer T004 --text "use main"
check "QV3 answer --text use main, blocked working, recent-unwrapped refused: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; dialogpane > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" wait T004; h=$(shash)
states blocked working; reset
STUB_NOT_IDLE=1 run bash "$script" answer T004 --screen "$(qhash "$tmp/pane.txt")" --keys 1
check "QV4 wait prints no screen line, then answer --screen with the dialog hash, --keys 1: exit 1, the by-hand line, nothing sent" '[ -z "$h" ] && [ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' '  2. No' > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" wait T004; bb=$(printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' '  2. No' | sha256sum | cut -c1-12)
check "QV5 wait, permission dialog, recent-unwrapped refused: exit 4, no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
states blocked working; reset
STUB_NOT_IDLE=1 run bash "$script" answer T004 --screen "$bb" --keys 1
check "QV5 answer --screen with the block hash, --keys 1, recent-unwrapped refused: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked working; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' '  2. No' > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" answer T004 --keys 1
check "QV5 answer --keys 1 with no --screen, recent-unwrapped refused: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk
STUB_NOT_IDLE=1 run bash "$script" result T004
check "QV6 result with no result.md, recent-unwrapped refused, default pane: exit 1, the no result file line, the pane text from the visible read" '[ $rc = 1 ] && grep -qxF "no result file: $(wt)/result.md" <<<"$out" && paneshown'
rmk; states blocked; dialogpane > "$tmp/pane.txt"
STUB_NOT_IDLE=1 rrun bash "$script" wait T004 --machine laptop
check "QV7 wait --machine laptop, recent-unwrapped refused: exit 4, no screen line, both reads on herdr --machine laptop, no local read" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out" && rcall "agent\tread\tworker-t004\t--source\trecent-unwrapped\t--lines\t40" && rcall "agent\tread\tworker-t004\t--source\tvisible" && [ "$(cnt "^agent\tread\t")" = 0 ]'
mk; states blocked; printf '%s\n' 'Do you want to' 'proceed?' '❯ 1. Yes' '  2. No' > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" answer T004 --keys 1
check "QV8 answer --keys 1, permission heading wrapped over two lines, recent-unwrapped refused: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' 'Do you want to' 'proceed?' '❯ 1. Yes' '  2. No' > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" answer T004 --text yes
check "QV8 answer --text yes, same wrapped permission heading: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; seq -f 'line %g' 50 > "$tmp/pane.txt"
STUB_NOT_IDLE=1 STUB_NOT_IDLE_OUT=1 run bash "$script" result T004; txt=$(sed -n '/^pane text:$/,$p' <<<"$out" | tail -n +2)
check "QV9 result, recent-unwrapped refused after a stdout marker, 50-line pane: pane text is exactly the last 40 lines and has no marker" '[ $rc = 1 ] && [ "$txt" = "$(seq -f "line %g" 11 50)" ] && ! grep -qF "STUB PARTIAL" <<<"$out"'
mk; states blocked; dialogpane > "$tmp/pane.txt"; printf '%s\n' 'Do you want to' 'proceed?' '❯ 1. Yes' '  2. No' > "$tmp/swap.after"; echo 1 > "$tmp/swap.at"
STUB_NOT_IDLE=1 run bash "$script" answer T004 --keys 1
check "QV10 answer --keys 1, a question that turns into a wrapped permission prompt on the next read, recent-unwrapped refused: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' 'Do you want to' 'proceed?' '❯ 1. Yes' '  2. No' 'Enter to select · Esc to cancel' > "$tmp/pane.txt"
STUB_NOT_IDLE=1 run bash "$script" answer T004 --keys 1
check "QV11 answer --keys 1, permission heading wrapped over two lines with an Enter to select footer, recent-unwrapped refused: exit 1, the by-hand line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked; printf '%s\n' 'some output' '❯ ' > "$tmp/pane.txt"; printf '%s\n' "$rule" ' Do you want to proceed?' '❯ 1. Yes' '  2. No' > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
STUB_NOT_IDLE=swap run bash "$script" answer T004 --text "use main"
check "QV12 answer --text use main, no question, a permission dialog appears after the paste and recent-unwrapped is refused from then on: exit 1, the question closed line, one send-text, no Enter, no agent send-keys" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(cnt "^pane\tsend-text\t")" = 1 ] && [ "$(cnt "^pane\tsend-keys\t.*\tenter$")" = 0 ] && [ "$(cnt "^agent\tsend-keys\t")" = 0 ]'

mk; states done; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"
run bash "$script" close T004
check "CL1 close: exit 0, the approve folder is gone" '[ $rc = 0 ] && [ ! -e "$lw/.stratum/approve" ]'

xsetup; printf 'worker-t004\tlocal\tworker-t004\tT004\nworker-t005\tlaptop\tworker-t005\tT005\t%s\n' "$rrepo" > "$aoroster"
autoclr; autoset "$sid"; rautoset "$rrepo" "$sid"
STUB_SSH_EXEC=1 CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off --roster "$aoroster"
check "AO1 exit 0, the local and laptop lines" '[ $rc = 0 ] && hasline "autonomous off\tlocal" && hasline "autonomous off\tlaptop"'
check "AO1 both entries with this session id are removed" '[ ! -e "$repo/.stratum/autonomous/$sid" ] && [ ! -e "$rrepo/.stratum/autonomous/$sid" ]'
xsetup; autoclr; autoset other-session; rautoset "$rrepo" other-session
STUB_SSH_EXEC=1 CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off --roster "$aoroster"
check "AO2 entries of another session are kept: exit 0" '[ $rc = 0 ] && [ -e "$repo/.stratum/autonomous/other-session" ] && [ -e "$rrepo/.stratum/autonomous/other-session" ]'
check "AO2 each machine says this session is not on" 'hasline "autonomous off skipped\tlocal\tnot on for this session" && hasline "autonomous off skipped\tlaptop\tnot on for this session" && ! grep -q "^autonomous off	" <<<"$out"'
reset; : > "$tmp/ssh"; CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off
check "AO5 no roster, not on: exit 0, the skipped line, other entry kept, no ssh" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous off skipped\tlocal\tnot on for this session")" ] && [ -e "$repo/.stratum/autonomous/other-session" ] && [ ! -s "$tmp/ssh" ]'
autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off
check "AO5 no roster, this id: exit 0, the local line, entry removed, other entry kept" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous off\tlocal")" ] && [ ! -e "$repo/.stratum/autonomous/$sid" ] && [ -e "$repo/.stratum/autonomous/other-session" ]'
xsetup; autoclr; autoset "$sid"; rautoset "$rrepo" "$sid"
STUB_SSH_RC=255 CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off --roster "$aoroster"
check "AO3 ssh down: exit 1, the failed laptop line, local removed, laptop entry kept" '[ $rc = 1 ] && hasline "autonomous off failed\tlaptop\tssh: stub failure" && hasline "autonomous off\tlocal" && [ ! -e "$repo/.stratum/autonomous/$sid" ] && [ -e "$rrepo/.stratum/autonomous/$sid" ]'
autoclr
xsetup; rm -rf "$tmp/rrepo2"; mkdir -p "$tmp/rrepo2/.stratum"
printf 'worker-t004\tlaptop\tworker-t004\tT004\t%s\nworker-t005\tlaptop\tworker-t005\tT005\t%s\n' "$rrepo" "$tmp/rrepo2" > "$aoroster"
rautoset "$rrepo" "$sid"; rautoset "$tmp/rrepo2" "$sid"
STUB_SSH_EXEC=1 CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off --roster "$aoroster"
check "AO4 two repos on one machine: exit 0, both entries removed" '[ $rc = 0 ] && [ ! -e "$rrepo/.stratum/autonomous/$sid" ] && [ ! -e "$tmp/rrepo2/.stratum/autonomous/$sid" ]'
autoset "$sid"
STUB_SSH_EXEC=1 CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off --roster "$aoroster"
check "AO6 a roster with saved machines only still clears the local entry" '[ $rc = 0 ] && hasline "autonomous off\tlocal" && [ ! -e "$repo/.stratum/autonomous/$sid" ]'

printf 'worker-t004\tlocal\tworker-t004\tT004\nworker-t005\tlaptop\tworker-t005\tT005\t%s\n' "$rrepo" > "$aoroster"
ofrun() { STUB_SSH_EXEC=1 CLAUDE_CODE_SESSION_ID="$1" run bash "$script" autonomous-off --roster "$aoroster"; }
xsetup; autoclr; autoset "$sid"; autoset other-session; rautoset "$rrepo" "$sid"; rautoset "$rrepo" other-session
ofrun "$sid"
check "OF1 exit 0, the local and laptop lines" '[ $rc = 0 ] && hasline "autonomous off\tlocal" && hasline "autonomous off\tlaptop"'
check "OF1 only this session's entries are removed, here and on the laptop" '[ ! -e "$repo/.stratum/autonomous/$sid" ] && [ ! -e "$rrepo/.stratum/autonomous/$sid" ] && [ -e "$repo/.stratum/autonomous/other-session" ] && [ -e "$rrepo/.stratum/autonomous/other-session" ]'
for bad in '' '../x'; do
  xsetup; autoclr; autoset "$sid"; autoset other-session; rautoset "$rrepo" "$sid"; : > "$repo/.stratum/x"; : > "$rrepo/.stratum/x"; : > "$tmp/ssh"
  ofrun "$bad"
  check "OF2 id '$bad': exit 1, the off line, nothing removed, no ssh" '[ $rc = 1 ] && [ "$out" = "Autonomous build mode is off for this session." ] && [ -e "$repo/.stratum/autonomous/$sid" ] && [ -e "$repo/.stratum/autonomous/other-session" ] && [ -e "$rrepo/.stratum/autonomous/$sid" ] && [ -e "$repo/.stratum/x" ] && [ -e "$rrepo/.stratum/x" ] && [ ! -s "$tmp/ssh" ]'
done
rm -f "$repo/.stratum/x"
xsetup; autoclr; rm -rf "$tmp/flink"; mkdir "$tmp/flink"; : > "$tmp/flink/$sid"; ln -s "$tmp/flink" "$repo/.stratum/autonomous"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off
check "OF3 symlinked folder: exit 1, the failed local line, target kept" '[ $rc = 1 ] && grep -qP "^autonomous off failed\tlocal\t.* is a symlink$" <<<"$out" && [ -e "$tmp/flink/$sid" ]'
autoclr; mkdir -p "$repo/.stratum/autonomous"; printf 'keep\n' > "$tmp/ftarget"; ln -s "$tmp/ftarget" "$repo/.stratum/autonomous/$sid"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off
check "OF3b symlinked entry: exit 1, the failed local line, target kept" '[ $rc = 1 ] && grep -qP "^autonomous off failed\tlocal\t.* is a symlink$" <<<"$out" && [ "$(cat "$tmp/ftarget")" = keep ]'
autoclr
xsetup; rm -rf "$tmp/rlink"; mkdir "$tmp/rlink"; : > "$tmp/rlink/$sid"; ln -s "$tmp/rlink" "$rrepo/.stratum/autonomous"
ofrun "$sid"
check "OF3c laptop symlinked folder: exit 1, the failed laptop line, target kept" '[ $rc = 1 ] && grep -qP "^autonomous off failed\tlaptop\t" <<<"$out" && [ -e "$tmp/rlink/$sid" ]'
xsetup; mkdir -p "$rrepo/.stratum/autonomous"; printf 'keep\n' > "$tmp/rtarget"; ln -s "$tmp/rtarget" "$rrepo/.stratum/autonomous/$sid"
ofrun "$sid"
check "OF3c laptop symlinked entry: exit 1, the failed laptop line, target kept" '[ $rc = 1 ] && grep -qP "^autonomous off failed\tlaptop\t" <<<"$out" && [ "$(cat "$tmp/rtarget")" = keep ]'
autoclr; autoset sA; autoset sB; autoset other-session; rm -f "$tmp"/bg.*
bgrun sA autonomous-off & bgrun sB autonomous-off & wait
check "OF4 two sessions turn off at once: both exit 0, both entries removed, the other kept" '[ "$(cat "$tmp/bg.sA")" = 0 ] && [ "$(cat "$tmp/bg.sB")" = 0 ] && [ ! -e "$repo/.stratum/autonomous/sA" ] && [ ! -e "$repo/.stratum/autonomous/sB" ] && [ -e "$repo/.stratum/autonomous/other-session" ]'
autoclr; printf 'old\n' > "$repo/.stratum/autonomous"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" autonomous-off
check "OF5 an old single file: exit 0, the skipped line, file kept" '[ $rc = 0 ] && [ "$out" = "$(printf "autonomous off skipped\tlocal\tnot on for this session")" ] && [ "$(cat "$repo/.stratum/autonomous")" = old ]'
autoclr

ax; autoset "$sid"
axrun
check "AM1 saved machine: exit 0" '[ $rc = 0 ]'
check "AM1 the entry on the machine is an empty file named with the session id" '[ -d "$rrepo/.stratum/autonomous" ] && [ -f "$rrepo/.stratum/autonomous/$sid" ] && [ ! -s "$rrepo/.stratum/autonomous/$sid" ]'
check "AM1 one ssh call writes the repo flag, before worktree add" '[ "$(grep -c "stratum/autonomous" "$tmp/ssh")" = 1 ] && o1=$(grep -n "^ssh$" "$tmp/order" | head -n1 | cut -d: -f1) && o2=$(grep -n "^worktree add$" "$tmp/order" | head -n1 | cut -d: -f1) && [ -n "$o1" ] && [ -n "$o2" ] && [ "$o1" -lt "$o2" ]'
check "AM1 the remote session file holds the session id" '[ "$(cat "$rw/.stratum/approve/session")" = "$sid" ]'
check "AM1 the remote brief has the four-column roster row and no repo path" 'grep -qxF "| worker-t004 | laptop | rrepo-t004 | T004 |" "$rw/brief.md" && ! sed "s#$rrepo-t004##g" "$rw/brief.md" | grep -qF "$rrepo"'
autoclr
ax; autoset "$sid"; printf 'worker-t004\tlaptop\tworker-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$aroster"
axrun
check "AM2 no fifth field: exit 1, the roster line, no call" '[ $rc = 1 ] && [ "$out" = "Roster row for worker-t004 needs the repo path as a fifth field." ] && [ ! -s "$tmp/calls" ] && [ ! -s "$tmp/ssh" ]'
ax; autoset "$sid"; printf 'worker-t004\tlaptop\tworker-t004\tT004\t%s\nworker-t005\tlocal\tworker-t005\tT005\n' "$tmp/other-repo" > "$aroster"
axrun
check "AM2b a different fifth field: the same roster line, no call" '[ $rc = 1 ] && [ "$out" = "Roster row for worker-t004 needs the repo path as a fifth field." ] && [ ! -s "$tmp/calls" ] && [ ! -s "$tmp/ssh" ]'
autoclr
ax; autoset "$sid"; printf '%s\n' old-session > "$rrepo/.stratum/autonomous"
axrun
check "AM3 an old single file in the repo is replaced by the folder with the entry" '[ $rc = 0 ] && [ -d "$rrepo/.stratum/autonomous" ] && [ ! -L "$rrepo/.stratum/autonomous" ] && [ -f "$rrepo/.stratum/autonomous/$sid" ]'
autoclr
ax; autoset "$sid"; rm -rf "$rrepo/.stratum"; mkdir "$tmp/rlink"; ln -s "$tmp/rlink" "$rrepo/.stratum"
axrun
check "AM4 symlinked .stratum: exit 1, the cannot-write line, no worktree add, no agent start, target empty" '[ $rc = 1 ] && grep -q "^cannot write .stratum/autonomous on laptop: " <<<"$out" && [ ! -e "$tmp/rlink/autonomous" ] && ! grep -q "worktree add" "$tmp/ssh" && [ "$(cnt "^--machine\tlaptop\tagent\tstart\t")" = 0 ]'
autoclr
ax; autoset "$sid"; printf 'keep\n' > "$tmp/rtarget"; mkdir -p "$rrepo/.stratum/autonomous"; ln -s "$tmp/rtarget" "$rrepo/.stratum/autonomous/$sid"
axrun
check "AM5 symlinked repo entry: exit 1, the cannot-write line, target unchanged, no worktree add" '[ $rc = 1 ] && grep -q "^cannot write .stratum/autonomous on laptop: " <<<"$out" && [ "$(cat "$tmp/rtarget")" = keep ] && ! grep -q "worktree add" "$tmp/ssh"'
autoclr
ax; autoset "$sid"
STUB_SSH_RC=255 axrun
check "AM6 ssh down on the repo flag write: exit 1, the line, no worktree add or agent start" '[ $rc = 1 ] && hasline "cannot write .stratum/autonomous on laptop: ssh: stub failure" && ! grep -q "worktree add" "$tmp/ssh" && [ "$(cnt "^--machine\tlaptop\tagent\tstart\t")" = 0 ]'
autoclr
ax; autoset "$sid"; mkdir -p "$rrepo/.stratum/autonomous"; printf 'keep\n' > "$rrepo/.stratum/autonomous/$sid"
axrun
check "AM7 an existing repo entry on the machine: exit 0, the entry is not truncated" '[ $rc = 0 ] && [ "$(cat "$rrepo/.stratum/autonomous/$sid")" = keep ]'
autoclr
rfresh; xsetup; STUB_SSH_EXEC=1 STUB_GIT_FAIL=add255 rrun bash "$script" start "${rxargs[@]}"
check "R16b saved machine, git worktree add exits 255: exit 1, git's fatal line, not ssh failed, no workspace create" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: fatal: stub git refused 255" && ! grep -q "ssh to" <<<"$out" && hasline "worker\tworker-t004\tlaptop\t-\t-\t-\t-" && [ "$(rcnt "workspace\tcreate\t")" = 0 ]'

wr="$tmp/wroster"; printf 'worker-t004\tlocal\tworker-t004\tT004\n' > "$wr"
sleeps() { grep -c '^sleep' "$tmp/calls"; }
rto=$(command -v timeout)
wrun() { run "$rto" 60 bash "$script" watch --roster "$wr"; }
mk; rm -f "$wr.seen"; states working working done; printf 'R\n' > "$lw/result.md"
wrun
check "WC1 watch: finished after two polls, exit 0, seen holds finished" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)" && [ "$(sleeps)" = 2 ] && grep -qxP "worker-t004\tfinished [0-9]+ [0-9]+" "$wr.seen" && never 0 0'
states done done blocked; sentpane > "$tmp/pane.txt"; reset
wrun
check "WC2 a seen finished worker is skipped; a new question is reported: exit 4, blocked" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && ! grep -q "^state	finished" <<<"$out" && [ "$(sleeps)" = 2 ]'
states blocked blocked working blocked; reset
wrun
check "WC3 the same open question is not reported again until the worker worked: exit 4 after three polls" '[ $rc = 4 ] && [ "$(sleeps)" = 3 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)"'
mk; rm -f "$wr.seen"; states idle working done; unsentpane > "$tmp/pane.txt"; sentpane > "$tmp/pane.after"; : > "$tmp/resume_result"
wrun
check "WC4 unsent prompt: one Enter by itself, then finished" '[ $rc = 0 ] && [ "$(cnt "^pane\tsend-keys\t$(pane)\tenter$")" = 1 ] && [ "$(cnt "^agent\tsend-keys\t[^\t]*\tenter$")" = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)" && never 0 0'
mk; rm -f "$wr.seen"; states idle; unsentpane > "$tmp/pane.txt"
wrun
check "WC5 prompt still in the box after the Enter: exit 7, state unsent" '[ $rc = 7 ] && [ "$(cnt "^pane\tsend-keys\t$(pane)\tenter$")" = 1 ] && [ "$(cnt "^agent\tsend-keys\t[^\t]*\tenter$")" = 0 ] && hasline "state\tunsent\tworker-t004\t%s" "$(pane)"'
mk; rm -f "$wr.seen"; states idle; sentpane > "$tmp/pane.txt"
wrun
check "WC6 idle with no result, question or prompt for three polls: exit 5, stopped" '[ $rc = 5 ] && [ "$(sleeps)" = 2 ] && hasline "state\tstopped\tworker-t004\t%s" "$(pane)"'
mk; rm -f "$wr.seen"
STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found run bash "$script" watch --roster "$wr"
check "WC7 a worker that is gone and never seen: exit 5, the gone line" '[ $rc = 5 ] && [ "$out" = "$(printf "state\tgone\tworker-t004\t-")" ]'
apx; rm -f "$wr.seen"; states blocked; mkreq "$rid" 'npm test'
wrun
check "WC8 approval request: exit 6, the request lines, seen holds its id" '[ $rc = 6 ] && hasline "state\tapproval\tworker-t004\t%s" "$(pane)" && hasline "request\t%s" "$rid" && [ "$(cat "$wr.seen")" = "$(printf "worker-t004\tapproval %s" "$rid")" ]'
states blocked working done; printf 'R\n' > "$lw/result.md"; reset
wrun
check "WC9 the same request is not reported again: exit 0, finished" '[ $rc = 0 ] && ! grep -q "^state	approval" <<<"$out" && hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
autoclr
mk; rm -f "$wr.seen"; states done; printf 'ROUND1\n' > "$lw/result.md"
wrun
printf 'ROUND2\n' > "$lw/result.md"; reset
wrun
check "WC11 a new result.md after a reported finish is a new finish: exit 0, finished" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
mk; printf 'worker-t004\tblocked 123\n' > "$wr.seen"
STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found run "$rto" 60 bash "$script" watch --roster "$wr"
check "WC12 a blocked worker that is gone is reported: exit 5, the gone line" '[ $rc = 5 ] && [ "$out" = "$(printf "state\tgone\tworker-t004\t-")" ]'
printf 'worker-t004\tlocal\tworker-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$tmp/wr2"; printf 'worker-t004\tfinished 1 2\n' > "$tmp/wr2.seen"
STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found run "$rto" 60 bash "$script" watch --roster "$tmp/wr2"
check "WC12 a finished worker that is gone (closed) is skipped: only the other worker is reported" '[ $rc = 5 ] && [ "$out" = "$(printf "state\tgone\tworker-t005\t-")" ]'
mk; rm -f "$wr.seen"
STUB_FAIL="agent get" STUB_FAIL_CODE=timeout run bash "$script" watch --roster "$wr"
check "WC13 agent get fails with another code: exit 1, one stopped line, no gone line, seen holds no gone" '[ $rc = 1 ] && [ "$(grep -c "^stopped: " <<<"$out")" = 1 ] && ! grep -qP "^state\tgone" <<<"$out" && ! grep -qs gone "$wr.seen"'
mk; rm -f "$wr.seen"
STUB_NO_STATUS=1 run bash "$script" watch --roster "$wr"
check "WC14 agent get answers no status: exit 1, the stopped line, no gone line" '[ $rc = 1 ] && [ "$out" = "stopped: no .result.agent.agent_status in the herdr answer" ] && ! grep -qP "^state\tgone" <<<"$out"'
printf 'worker-t004\tnowhere\tworker-t004\tT004\n' > "$tmp/wbad"
fresh; run bash "$script" watch --roster "$tmp/wbad"
check "WC10 unknown machine: exit 1, the line, no agent call" '[ $rc = 1 ] && [ "$out" = "Unknown machine: nowhere." ] && [ "$(cnt "^agent\t")" = 0 ]'

box=$(printf '╌%.0s' {1..40})
REAL=('❯ Run this exact Bash command and nothing else: touch /tmp/p.txt' '  ⎿  $ touch /tmp/p.txt' '' "$rule" ' Bash command' ' Tip: auto mode handles these prompts for you — choose "switch to auto mode" below' ' Create empty file p.txt' "$box" ' │ touch /tmp/p.txt' "$box" ' Do you want to proceed?' ' ❯ 1. Yes' '   2. Yes, and always allow access to /tmp from this project' '   3. Yes, and switch to auto mode · auto mode handles these prompts for you' '   4. No' '' ' Esc to cancel · Tab to amend')
bh=$(printf '%s\n' "${REAL[@]:3:12}" | sha256sum | cut -c1-12)
dbput() { printf '%s\n' "$@" > "$tmp/pane.txt"; }
dbwait() { mk; states blocked; dbput "$@"; run bash "$script" wait T004; h=$(shash); }
dbans() { states blocked working; run bash "$script" answer T004 --screen "$h" --keys "$1"; }

dbwait "${REAL[@]}"
check "DB1 wait: one screen line, its hash is the first 12 hex of the 12 block lines (rule through 4. No)" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$h" = "$bh" ]'
dbwait "${REAL[@]}"; dbput 'step a' 'step b' 'step c' "${REAL[@]:0:1}" '  ⎿  Running… (12s)' "${REAL[@]:2}"; dbans 1
check "DB2 lines above the dialog and the ⎿ line change: exit 0, key 1 sent" '[ "$h" = "$bh" ] && [ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
dbwait "${REAL[@]}"; dbput "${REAL[@]:0:8}" ' │ touch /tmp/q.txt' "${REAL[@]:9}"; dbans 1
check "DB3 the command line changed: exit 1, the another-prompt line, nothing sent" '[ "$h" = "$bh" ] && [ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
dbwait "${REAL[@]}"; dbput "${REAL[@]:0:4}" ' Bash command (unsandboxed)' "${REAL[@]:5}"; dbans 1
check "DB4 the header line changed: exit 1, the another-prompt line, nothing sent" '[ "$h" = "$bh" ] && [ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
dbwait "${REAL[@]}"; dbput "${REAL[@]:0:12}" '   2. Yes, and always allow access to / from this project' "${REAL[@]:13}"; dbans 1
check "DB5 option 2 changed: exit 1, the another-prompt line, nothing sent" '[ "$h" = "$bh" ] && [ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
dbwait "${REAL[@]}"; dbput "${REAL[@]:0:16}" ' Esc to cancel · Tab to amend · changed'; dbans 1
check "DB6 the footer changed (outside the block): exit 0, key 1 sent" '[ "$h" = "$bh" ] && [ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
cut=("${REAL[@]:0:8}"); for i in $(seq 45); do cut+=(" │ line $i"); done; cut+=("${REAL[@]:9}")
dbwait "${cut[@]}"; txt=$(sed -n '/^pane text:$/,$p' <<<"$out" | tail -n +2)
check "DB7 cut: wait exits 4, one screen line, its hash is the first 12 hex of the printed 40-line pane text" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$h" = "$(sha256sum <<<"$txt" | cut -c1-12)" ] && [ "$(awk "END{print NR}" <<<"$txt")" = 40 ]'
dbans 1
check "DB7 cut: --keys 1 (a yes) refused with the cut-off line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The top of the dialog is not on the screen, so only its No can be sent. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
dbans 4
check "DB7b cut: --keys 4 (No) sent: exit 0, key 4" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t4"'
dbwait "${cut[@]}"; dbput "${cut[@]:0:37}" ' │ changed' "${cut[@]:38}"; dbans 4
check "DB7c cut: a transcript line inside the 40 lines changed: --keys 4 refused with the another-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
norule=("${REAL[@]:0:3}" "${REAL[@]:4}")
dbwait "${norule[@]}"; txt=$(sed -n '/^pane text:$/,$p' <<<"$out" | tail -n +2)
check "DB8 no top rule in the pane: wait exits 4, one screen line, its hash is the first 12 hex of the printed pane text" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$h" = "$(sha256sum <<<"$txt" | cut -c1-12)" ]'
dbans 1
check "DB8 --keys 1 (a yes) refused with the cut-off line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The top of the dialog is not on the screen, so only its No can be sent. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
dbans 4
check "DB8 --keys 4 (No) sent: exit 0, key 4" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t4"'
dbwait "${REAL[@]:0:13}" ' Do you want to proceed?' "${REAL[@]:13}"
check "DB9 a second dialog head between options 2 and 3: wait exits 4 and prints no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
states blocked working; run bash "$script" answer T004 --screen 0123456789ab --keys 4
check "DB9 answer with hash 0123456789ab: exit 1, the another-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; rm -f "$wr.seen"; states blocked; dbput "${REAL[@]}"
wrun
check "DB10 watch --roster: the screen hash is the block hash, the same as DB1" '[ $rc = 4 ] && [ "$(shash)" = "$bh" ]'
dbwait "${REAL[@]}"
dbans 2
check "DB11 the block hash holds; option 2 (a lasting yes) refused: exit 1, the not-one-time-yes line, nothing sent" '[ "$h" = "$bh" ] && [ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
dbans 3
check "DB11 option 3 (a yes that switches mode) refused: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 3 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
dbans 4
check "DB11 option 4 (No) sent: exit 0, key 4" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t4"'
fake=("${REAL[@]:0:6}" ' ─────' "${REAL[@]:7}")
fh=$(printf '%s\n' "${fake[@]:3:12}" | sha256sum | cut -c1-12)
dbwait "${fake[@]}"; dbput "${fake[@]:0:4}" ' Bash command (unsandboxed)' "${fake[@]:5}"; dbans 1
check "DB12 a description of only ─ after a space is not the top rule: the hash starts at the real rule, a header change refused, nothing sent" '[ "$h" = "$fh" ] && [ $rc = 1 ] && [ "$out" = "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'

inbox=('✻ Working… (esc to interrupt)' "$rule" "❯$nb" "$rule" '  ⏵⏵ auto mode on (shift+tab to cycle)')
mk; states working; dbput "${REAL[@]}"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "WD1 wait, live dialog while working: exit 4, state blocked, one screen line with the block hash, one agent wait with --timeout 10000" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$bh" ] && grep -qxF "pane text:" <<<"$out" && [ "$(cnt "^agent\twait\t")" = 1 ] && hascall "agent\twait\tworker-t004\t--timeout\t10000"'
mk; states working; dbput "${REAL[@]}" "${inbox[@]}"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "WD2 wait, quoted dialog under an input box: exit 3, state working, no screen line, 54 agent wait calls" '[ $rc = 3 ] && hasline "state\tworking\tworker-t004\t%s" "$(pane)" && ! grep -q "^screen" <<<"$out" && [ "$(cnt "^agent\twait\t")" = 54 ]'
mk; states working; dialogpane > "$tmp/pane.txt"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "WD3 wait, open question while working: exit 4, state blocked, one screen line with the question block hash" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(qhash "$tmp/pane.txt")" ]'
mk; states working; { dialogpane; printf '%s\n' "${inbox[@]}"; } > "$tmp/pane.txt"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "WD3b wait, open question under an input box: exit 3, state working, 54 agent wait calls" '[ $rc = 3 ] && hasline "state\tworking\tworker-t004\t%s" "$(pane)" && [ "$(cnt "^agent\twait\t")" = 54 ]'
mk; rm -f "$wr.seen"; states working; dbput "${REAL[@]}"; wrun
check "WD4 watch, live dialog while working: exit 4, screen line is the block hash, seen holds blocked with the block hash" '[ $rc = 4 ] && [ "$(shash)" = "$bh" ] && [ "$(cat "$wr.seen")" = "$(printf "worker-t004\tblocked %s" "$bh")" ]'
mk; rm -f "$wr.seen"; states working working done; dbput "${REAL[@]}" "${inbox[@]}"; printf 'R\n' > "$lw/result.md"
wrun
check "WD5 watch, quoted dialog under an input box, then done: exit 0, state finished, no blocked line, two polls" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)" && ! grep -qP "^state\tblocked" <<<"$out" && [ "$(sleeps)" = 2 ]'
dbwait "${REAL[@]}"; states working working
run bash "$script" answer T004 --screen "$h" --keys 1
check "WD6 answer to a live dialog of a working worker that stays open after the key: key 1 sent once, one sleep 2, state blocked, exit 4" '[ $rc = 4 ] && hascall "agent\tsend-keys\tworker-t004\t1" && [ "$(cnt "^agent\tsend-keys\t")" = 1 ] && [ "$(cnt "^sleep\t2$")" = 1 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)"'
mk; states working; dbput "${REAL[@]}" "${inbox[@]}"
run bash "$script" answer T004 --screen "$bh" --keys 1
check "WD7 answer to a quoted dialog under an input box while working: not blocked: working, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: working" ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; dbput "${REAL[@]}"
run bash "$script" answer T004 --keys 1
check "WD8 answer --keys 1 to a live dialog while working without --screen: exit 1, the needs-screen line, nothing sent" '[ $rc = 1 ] && [ "$out" = "A permission prompt needs --screen <hash> from the screen line of wait or watch. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; dbput "${REAL[@]}"
run bash "$script" answer T004 --screen "$bh" --keys 2
check "WD8 answer --keys 2 to a live dialog while working: exit 1, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; dbput "${REAL[@]}"
run bash "$script" answer T004 --text hi
check "WD8 answer --text to a live dialog while working: exit 1, the permission line, nothing sent" '[ $rc = 1 ] && [ "$out" = "This is a permission prompt. Tell the user the workspace, the tab and the prompt; do not answer it." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; { dialogpane; printf '%s\n' "${inbox[@]}"; } > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "WD3c answer --keys 1 to a quoted question while working: not blocked: working, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: working" ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; { dialogpane; printf '%s\n' "${inbox[@]}"; } > "$tmp/pane.txt"
run bash "$script" answer T004 --text hi
check "WD3c answer --text to a quoted question while working: not blocked: working, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: working" ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
printf 'worker-t004\tlocal\trepo-t004\tT004\nworker-t005\tlocal\trepo-t005\tT005\n' > "$tmp/wr9"
fresh; run bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$tmp/wr9"
run bash "$script" start T005 --task "$task" --test "$testcmd" --lane "$lane" --roster "$tmp/wr9"
printf '%s\n' "${REAL[@]}" "${inbox[@]}" > "$tmp/pane.worker-t004.txt"
dialogpane > "$tmp/pane.worker-t005.txt"
rm -f "$tmp/wr9.seen"; states working working; reset
run "$rto" 60 bash "$script" watch --roster "$tmp/wr9"
ck9=$(cksum < "$tmp/pane.worker-t005.txt" | cut -d' ' -f1)
check "WD9 watch, two workers: the quoted dialog of worker-t004 is not reported, the live question of worker-t005 is blocked with the cksum key" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t005\t%s" "$(pane)" && ! grep -qP "^state\tblocked\tworker-t004\t" <<<"$out" && grep -qxF "$(printf "worker-t005\tblocked %s" "$ck9")" "$tmp/wr9.seen"'
dialogpane | sed 's/folder/dir/' > "$tmp/pane.worker-t005.txt"
states working working; reset
run "$rto" 60 bash "$script" watch --roster "$tmp/wr9"
check "WD9 the question of worker-t005 changed: reported again, exit 4" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t005\t%s" "$(pane)"'

drl=$(printf 'outside-owns\tsrc/b.py\tgit add src/b.py && git commit -m x')
drop() { mkdir -p "$1/.stratum/approve"; printf '%s\n' "$2" > "$1/.stratum/approve/dropped"; }
mk; states blocked; drop "$(wt)" "$drl"; run bash "$script" wait T004
check "DR1 blocked worker with a dropped file: exit 4, the dropped line right after the state line, then pane text" '[ $rc = 4 ] && [ "$(sed -n 1p <<<"$out" | cut -f1,2)" = "$(printf "state\tblocked")" ] && [ "$(sed -n 2p <<<"$out")" = "$(printf "dropped\t%s" "$drl")" ] && [ "$(sed -n 3p <<<"$out")" = "pane text:" ]'
mk; states blocked; run bash "$script" wait T004
check "DR2 blocked worker with no dropped file: exit 4, no dropped line, pane text right after the state line" '[ $rc = 4 ] && [ "$(sed -n 2p <<<"$out")" = "pane text:" ] && ! grep -qP "^dropped\t" <<<"$out"'
mk; states blocked; drop "$(wt)" "$(printf 'never-list\t\tgit\033[31m commit')"; run bash "$script" wait T004
check "DR3 an ESC byte in the dropped line: the line prints without it" '[ "$(sed -n 2p <<<"$out")" = "$(printf "dropped\tnever-list\t\tgit[31m commit")" ]'
rfresh; xsetup; STUB_SSH_EXEC=1 rrun bash "$script" start "${rxargs[@]}"
drop "$rw" "$drl"; states blocked; STUB_SSH_EXEC=1 rrun bash "$script" wait T004 --machine laptop
check "DR4 saved machine: exit 4, the dropped line read from the machine, right after the state line" '[ $rc = 4 ] && [ "$(sed -n 2p <<<"$out")" = "$(printf "dropped\t%s" "$drl")" ] && [ "$(sed -n 3p <<<"$out")" = "pane text:" ]'
rto=$(command -v timeout)
printf '%s\n' "$drl" > "$tmp/outside-dropped"
droplink() { mkdir -p "$1/.stratum/approve"; ln -s "$tmp/outside-dropped" "$1/.stratum/approve/dropped"; }
dropfifo() { mkdir -p "$1/.stratum/approve"; mkfifo "$1/.stratum/approve/dropped"; }
nodrop() { [ $rc = 4 ] && [ "$(sed -n 2p <<<"$out")" = "pane text:" ] && ! grep -qP "^dropped\t" <<<"$out"; }
mk; states blocked; droplink "$(wt)"; run bash "$script" wait T004
check "DR5 a symlinked dropped file: exit 4, no dropped line" 'nodrop'
mk; states blocked; dropfifo "$(wt)"; run "$rto" 10 bash "$script" wait T004
check "DR6 a FIFO as the dropped file: no hang, exit 4, no dropped line" 'nodrop'
rxstart() { rfresh; xsetup; STUB_SSH_EXEC=1 rrun bash "$script" start "${rxargs[@]}"; }
rxstart; droplink "$rw"; states blocked; STUB_SSH_EXEC=1 rrun bash "$script" wait T004 --machine laptop
check "DR7 saved machine, a symlinked dropped file: exit 4, no dropped line" 'nodrop'
rxstart; dropfifo "$rw"; states blocked; STUB_SSH_EXEC=1 rrun "$rto" 10 bash "$script" wait T004 --machine laptop
check "DR8 saved machine, a FIFO as the dropped file: no hang, exit 4, no dropped line" 'nodrop'
rxstart; drop "$rw" "$drl"; states blocked; STUB_SSH_EXEC=1 STUB_SSH_RC=255 STUB_SSH_ON=approve/dropped rrun bash "$script" wait T004 --machine laptop
check "DR9 saved machine, ssh fails at the dropped read: still the blocked report, exit 4, no dropped line" 'nodrop'

su="$repo/.stratum/worker-setup.sh"
printf '%s\n' 'printf "%s\n%s\n" "$PWD" "$1" > setup.ran' 'echo setup >> "$STUB_T/order"' 'echo SETUP RAN' > "$su"
fresh; run bash "$script" start "${sargs[@]}"
check "SU1 setup script: exit 0, its output after the header" '[ $rc = 0 ] && hasline "setup output:" && hasline "SETUP RAN"'
check "SU1 it runs in the new worktree with the main checkout as its argument" '[ "$(cat "$(wt)/setup.ran")" = "$(printf "%s\n%s" "$(wt)" "$repo")" ]'
check "SU1 it runs after worktree add and before agent start" 'o1=$(grep -n "^worktree add$" "$tmp/order" | cut -d: -f1) && o2=$(grep -n "^setup$" "$tmp/order" | cut -d: -f1) && o3=$(grep -n "^agent start$" "$tmp/order" | cut -d: -f1) && [ "$o1" -lt "$o2" ] && [ "$o2" -lt "$o3" ]'
printf '%s\n' 'echo boom' 'exit 3' > "$su"
fresh; run bash "$script" start "${sargs[@]}"
check "SU2 setup fails: exit 1, its output, the stopped line, the worker line, no agent start" '[ $rc = 1 ] && hasline boom && hasline "stopped: worker-setup.sh exited 3" && hasline "worker\tworker-t004\tlocal\t%s\t%s\trepo-t004\t%s" "$(tabid)" "$(pane)" "$(wt)" && [ "$(cnt "^agent\tstart\t")" = 0 ]'
printf '%s\n' 'echo REMOTE SETUP "$1"' > "$su"
rfresh; xsetup; mkdir -p "$rrepo/.stratum"; cp "$su" "$rrepo/.stratum/worker-setup.sh"
STUB_SSH_EXEC=1 rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rxroster" --machine laptop --repo "$rrepo"
check "SU3 saved machine: the machine's setup script runs with its main checkout, in the brief ssh call, after the worktree add ssh" '[ $rc = 0 ] && hasline "setup output:" && hasline "REMOTE SETUP $rrepo" && [ "$(grep -c . "$tmp/ssh")" = 2 ] && grep -q "worktree add" <(sed -n 1p "$tmp/ssh")'
rfresh; xsetup; printf '%s\n' 'echo rboom' 'exit 3' > "$rrepo/.stratum/worker-setup.sh"
STUB_SSH_EXEC=1 rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rxroster" --machine laptop --repo "$rrepo"
check "SU5 saved machine setup fails: exit 1, its output, the stopped line, no agent start" '[ $rc = 1 ] && hasline rboom && hasline "stopped: worker-setup.sh exited 3 on laptop" && [ "$(rcnt "agent\tstart\t")" = 0 ]'
rm -f "$su"
fresh; run bash "$script" start "${sargs[@]}"
check "SU4 no setup script: no setup output" '[ $rc = 0 ] && ! grep -q "setup output" <<<"$out"'
printf '{"st-review":{"model":"opus"}}\n' > "$mfile"; printf '%s\n' 'cat .stratum/models.json' > "$su"
fresh; run bash "$script" start "${sargs[@]}"
check "MD9 worker-setup.sh already sees the models.json copy" '[ $rc = 0 ] && hasline "{\"st-review\":{\"model\":\"opus\"}}"'
rm -f "$su" "$mfile"

rfresh; xsetup; printf '{"st-review":{"model":"opus","effort":"high"}}\n' > "$rrepo/.stratum/models.json"
STUB_SSH_EXEC=1 rrun bash "$script" start "${rxargs[@]}"
check "MD5 exit 0" '[ $rc = 0 ]'
check "MD5 the worker folder on the machine has a copy of the machine's models.json" 'cmp -s "$rrepo/.stratum/models.json" "$rw/.stratum/models.json"'
check "MD5 two ssh calls" '[ "$(grep -c . "$tmp/ssh")" = 2 ]'

rfresh; xsetup; printf '{"st-review":{"model":"opus","effort":"high"}}\n' > "$rrepo/.stratum/models.json"
STUB_SSH_EXEC=1 STUB_WT_LINK=models rrun bash "$script" start "${rxargs[@]}"
check "MD6 exit 1" '[ $rc = 1 ]'
check "MD6 one stopped line naming the models.json symlink on the machine" '[ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: cannot write brief.md and .stratum/git-guard.json in %s on laptop: %s/.stratum/models.json is a symlink" "$rw" "$rw"'
check "MD6 outside.json unchanged" '[ "$(cat "$tmp/outside.json")" = "{\"outside\":true}" ]'
check "MD6 no agent start" '[ "$(cnt "^--machine\tlaptop\tagent\tstart\t")" = 0 ]'

rfresh; xsetup
STUB_SSH_EXEC=1 rrun bash "$script" start "${rxargs[@]}"
check "MD7 exit 0" '[ $rc = 0 ]'
check "MD7 the brief is written on the machine" '[ -f "$rw/brief.md" ]'
check "MD7 no models.json in the worker folder without a machine source" '[ ! -e "$rw/.stratum/models.json" ]'

rfresh; xsetup; printf '{"st-review":{"model":"opus"}}\n' > "$rrepo/.stratum/models.json"
STUB_SSH_EXEC=1 STUB_WT_LINK=modelsfile rrun bash "$script" start "${rxargs[@]}"
check "MD8 exit 0" '[ $rc = 0 ]'
check "MD8 the tracked models.json in the worker folder on the machine is kept" '[ "$(cat "$rw/.stratum/models.json")" = "TRACKED MODELS" ]'

round="$tmp/round.md"
printf 'Fix the null check in src/a.py.\nOwns: `src/b.py`.\n' > "$round"
mk; states done working; printf 'ROUND1 RESULT\n' > "$lw/result.md"; cp "$lw/brief.md" "$tmp/brief.before"
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU1 exit 0, round 2 line, state working" '[ $rc = 0 ] && hasline "round\tworker-t004\t2" && hasline "state\tworking\tworker-t004\t%s" "$(pane)"'
check "FU1 brief starts with the round 2 text, then the old brief" '[ "$(head -n 1 "$lw/brief.md")" = "## Round 2" ] && grep -qxF "Fix the null check in src/a.py." "$lw/brief.md" && [ "$(tail -n "$(wc -l < "$tmp/brief.before")" "$lw/brief.md")" = "$(cat "$tmp/brief.before")" ]'
check "FU1 line 3 of brief.md is the round 2 header" '[ "$(sed -n 3p "$lw/brief.md")" = "Round 2: do this task now. The tasks of earlier rounds below are closed and are not part of this round. The facts, team rules and result format below still apply. Write result.md again when done." ]'
check "FU1 result.md moved to result-round1.md" '[ ! -e "$lw/result.md" ] && [ "$(cat "$lw/result-round1.md")" = "ROUND1 RESULT" ]'
check "FU1 one /goal prompt" 'hascall "agent\tprompt\tworker-t004\t%s\t--wait\t--until\tworking\t--until\tblocked\t--timeout\t30000" "$P" && never 0 1'
states done working; printf 'ROUND2 RESULT\n' > "$lw/result.md"; reset
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU2 a second followup is round 3, result-round2.md" '[ $rc = 0 ] && hasline "round\tworker-t004\t3" && [ "$(head -n 1 "$lw/brief.md")" = "## Round 3" ] && [ "$(cat "$lw/result-round2.md")" = "ROUND2 RESULT" ] && [ "$(cat "$lw/result-round1.md")" = "ROUND1 RESULT" ]'
check "FU2 line 3 of brief.md is the round 3 header" '[ "$(sed -n 3p "$lw/brief.md")" = "Round 3: do this task now. The tasks of earlier rounds below are closed and are not part of this round. The facts, team rules and result format below still apply. Write result.md again when done." ]'
mk; states working; printf 'R\n' > "$lw/result.md"; cp "$lw/brief.md" "$tmp/brief.before"
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU3 working worker: exit 1, refused, brief and result unchanged, no prompt" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is working, not finished. Followup refused." ] && cmp -s "$lw/brief.md" "$tmp/brief.before" && [ -e "$lw/result.md" ] && never 0 0'
mk; states done
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU4 no result.md: exit 1, refused, no prompt" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 has no result.md, not finished. Followup refused." ] && never 0 0'
mk; states done; printf 'R\n' > "$lw/result.md"; dialogpane > "$tmp/pane.txt"
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU5 open question: exit 1, refused, result kept" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 has an open question. Answer it first." ] && [ -e "$lw/result.md" ] && never 0 0'
gone=("${REAL[@]:0:3}" '● done' "${inbox[@]}")
mk; states working; dbput "${REAL[@]}"; printf '%s\n' "${gone[@]}" > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$bh" --keys 1
check "WD10 answer --keys 1, the dialog closes after the gate read: judged on the gate screen, key 1 sent once, one sleep 2, state working, exit 0" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1" && [ "$(cnt "^agent\tsend-keys\t")" = 1 ] && [ "$(cnt "^sleep\t2$")" = 1 ] && hasline "state\tworking\tworker-t004\t%s" "$(pane)"'
mk; states working; dbput "${REAL[@]}"; printf '%s\n' "${gone[@]}" > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$bh" --keys 2
check "WD10 answer --keys 2, the dialog closes after the gate read: judged on the gate screen, the not-one-time-yes line, nothing sent" '[ $rc = 1 ] && [ "$out" = "Option 2 is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; dbput "${REAL[@]}"; printf '%s\n' "${gone[@]}" > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --text hi
check "WD10 answer --text, the dialog closes after the gate read: the permission line, nothing sent" '[ $rc = 1 ] && [ "$out" = "This is a permission prompt. Tell the user the workspace, the tab and the prompt; do not answer it." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states done; printf 'R\n' > "$lw/result.md"; { dialogpane; printf '%s\n' "${inbox[@]}"; } > "$tmp/pane.txt"
run bash "$script" wait T004
check "WD11 wait, done worker with a question under an input box: not blocked, state finished, exit 0" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)" && ! grep -qP "^state\tblocked" <<<"$out"'
mk; states done working; printf 'R\n' > "$lw/result.md"; { dialogpane; printf '%s\n' "${inbox[@]}"; } > "$tmp/pane.txt"
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "WD11 followup, done worker with a question under an input box: not refused, round 2, exit 0" '[ $rc = 0 ] && hasline "round\tworker-t004\t2" && ! grep -q "open question" <<<"$out"'
mk; states working; dbput "${REAL[@]}" '✻ Working… (esc to interrupt)' "$rule" "  ❯$nb" "$rule"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "WD12 wait, quoted dialog above an indented input box: exit 3, state working, no screen line" '[ $rc = 3 ] && hasline "state\tworking\tworker-t004\t%s" "$(pane)" && ! grep -q "^screen" <<<"$out"'
mk; states working; dbput "${REAL[@]}" '✻ Working… (esc to interrupt)' "╭$rule╮" "│ ❯$nb" "╰$rule╯"
run bash "$script" answer T004 --screen "$bh" --keys 1
check "WD12 answer to a quoted dialog above a framed input box: not blocked: working, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: working" ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; sentpane > "$tmp/pane.txt"; dialogpane > "$tmp/swap.after"; echo 1 > "$tmp/swap.at"
run bash "$script" answer T004 --text hi
check "WD13 answer --text, a live question appears after the first read of a working worker: not blocked: working, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: working" ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states working; printf '%s\n' 'Done. The menu has:' '❯ 1. Submit answers' '  2. Cancel' > "$tmp/pane.txt"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "WD14 wait, a menu with 1. Submit answers and 2. Cancel and no Review your answers line, while working: exit 4, state blocked, no screen line" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && ! grep -q "^screen" <<<"$out"'
mk; states done working; printf 'R\n' > "$lw/result.md"; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; printf 'src/a.py\n' > "$lw/.stratum/approve/owns"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU6 autonomous worker: the round Owns paths are added" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = "$(printf "src/a.py\nsrc/b.py")" ]'
mk; states done; printf 'R\n' > "$lw/result.md"; apd; printf 'other\n' > "$lw/.stratum/approve/session"; printf 'src/a.py\n' > "$lw/.stratum/approve/owns"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU7 another session's run: exit 1, refused, owns and result unchanged" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is not in this autonomous run." ] && [ "$(cat "$lw/.stratum/approve/owns")" = src/a.py ] && [ -e "$lw/result.md" ] && never 0 0'
mk; states done; printf 'R\n' > "$lw/result.md"; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; printf 'Fix it.\nOwns: `src/*.py`.\n' > "$tmp/round-bad.md"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" followup T004 --task "$tmp/round-bad.md" --test "$testcmd"
check "FU8 a bad round Owns path: exit 1, the line, result kept" '[ $rc = 1 ] && [ "$out" = "Owns path src/*.py must be repo-relative, with no glob." ] && [ -e "$lw/result.md" ] && never 0 0'
mk; states done; printf 'R\n' > "$lw/result.md"; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; ln -s "$tmp" "$lw/lnk"; printf 'Fix it.\nOwns: `lnk/a.py`.\n' > "$tmp/round-link.md"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" followup T004 --task "$tmp/round-link.md" --test "$testcmd"
check "FU11 a round path under a symlink folder: exit 1, the symlink line, result kept, never 0 0" '[ $rc = 1 ] && [ "$out" = "Owns path lnk/a.py: a parent folder is a symlink." ] && [ -e "$lw/result.md" ] && never 0 0'
mk; states done; printf 'R\n' > "$lw/result.md"; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; printf 'Fix it.\nOwns: `.claude/settings.json`.\n' > "$tmp/round-claude.md"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" followup T004 --task "$tmp/round-claude.md" --test "$testcmd"
check "FU12 a round path in a protected folder: exit 1, the protected line, result kept, never 0 0" '[ $rc = 1 ] && [ "$out" = "Owns path .claude/settings.json names a protected folder." ] && [ -e "$lw/result.md" ] && never 0 0'
mk; states done working; printf 'R\n' > "$lw/result.md"; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; printf 'src/a.py\n' > "$lw/.stratum/approve/owns"; printf '%s\n' "$testcmd" > "$lw/.stratum/approve/test"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" followup T004 --task "$round" --test 'bash tests/other.sh'
check "TW8 followup on an autonomous worker: exit 0, the store holds only the new test command, one line" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/test")" = "bash tests/other.sh" ] && [ "$(wc -l < "$lw/.stratum/approve/test")" = 1 ]'
mk; states done working; printf 'R\n' > "$lw/result.md"; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; printf 'src/a.py\n' > "$lw/.stratum/approve/owns"; printf '%s\n' "$testcmd" > "$lw/.stratum/approve/test"
cp "$lw/brief.md" "$tmp/brief.before"; cp "$lw/result.md" "$tmp/result.before"; cp "$lw/.stratum/approve/test" "$tmp/store.before"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" followup T004 --task "$round" --test $'a\nb'
check "TW9 followup with a two-line --test: exit 1, the one-line message, store, brief.md and result.md unchanged, never 0 0" '[ $rc = 1 ] && [ "$out" = "Test command must be one line with no ( or )." ] && cmp -s "$lw/.stratum/approve/test" "$tmp/store.before" && cmp -s "$lw/brief.md" "$tmp/brief.before" && cmp -s "$lw/result.md" "$tmp/result.before" && never 0 0'
tdiff="Test command differs from the one stored for worker-t004. Goal refused."
mk; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; printf '%s\n' "$testcmd" > "$lw/.stratum/approve/test"
run bash "$script" goal T004 --test 'bash tests/other.sh'
check "TW10 goal --test differs from the store: exit 1, the differs line, never 0 0" '[ $rc = 1 ] && [ "$out" = "$tdiff" ] && never 0 0'
reset
run bash "$script" goal T004 --test "$testcmd"
check "TW11 goal --test equal to the store: exit 0, one agent prompt" '[ $rc = 0 ] && [ "$(cnt "^agent\tprompt\t")" = 1 ] && never 0 1'
mk; apd; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"
run bash "$script" goal T004 --test "$testcmd"
check "TW12 goal on an autonomous worker with no test file: exit 1, the differs line, never 0 0" '[ $rc = 1 ] && [ "$out" = "$tdiff" ] && never 0 0'
rfresh; xsetup; STUB_SSH_EXEC=1 rrun bash "$script" start "${rxargs[@]}"
states done working; printf 'REMOTE R1\n' > "$rw/result.md"; reset
STUB_SSH_EXEC=1 rrun bash "$script" followup T004 --task "$round" --test "$testcmd" --machine laptop
check "FU9 saved machine: exit 0, the brief and result change on the machine, prompt on the machine" '[ $rc = 0 ] && [ "$(head -n 1 "$rw/brief.md")" = "## Round 2" ] && [ "$(cat "$rw/result-round1.md")" = "REMOTE R1" ] && [ ! -e "$rw/result.md" ] && [ "$(rcnt "agent\tprompt\t")" = 1 ]'
tw14line="Worker worker-t004 is in autonomous build mode: only the user answers its permission prompt. Nothing sent. Tell the user the workspace, the tab and the prompt."
nosend='[ "$(cnt "^(--machine\tlaptop\t)?(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
twdlg() { printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' '  2. No, and tell Claude what to do differently (esc)' > "$tmp/pane.txt"; }
mk; apd; twdlg; states blocked working
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 1
check "TW14 autonomous worker, permission dialog, --keys 1 (one-time yes): exit 1, the autonomous-build-mode line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$tw14line" ] && eval "$nosend"'
mk; apd; twdlg; states blocked working
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 2
check "TW15 autonomous worker, permission dialog, --keys 2 (No): exit 0, key 2 sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
rfresh; xsetup; STUB_SSH_EXEC=1 rrun bash "$script" start "${rxargs[@]}"
mkdir -p "$rw/.stratum/approve"; twdlg; states blocked working; reset
STUB_SSH_EXEC=1 rrun bash "$script" wait T004 --machine laptop; h=$(shash); states blocked working
STUB_SSH_EXEC=1 rrun bash "$script" answer T004 --machine laptop --screen "$h" --keys 1
check "TW16 remote autonomous worker, permission dialog, --keys 1: exit 1, the autonomous-build-mode line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$tw14line" ] && eval "$nosend"'
mk; states blocked working; apd; printf '%s\n' 'Interrupted. What should Claude do instead?' '❯ ' > "$tmp/pane.txt"
run bash "$script" answer T004 --text "run bash tests/x.sh again"
check "TW17 autonomous worker, no dialog, --text after a No: exit 0, send-text with the text, then send-keys enter" '[ $rc = 0 ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\npane\tsend-text\t%s\trun bash tests/x.sh again\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ]'

fresh; run bash "$script" start "${sargs[@]}"
check "LY1 exit 0" '[ $rc = 0 ]'
check "LY1 layout calls in order: workspace create, tab rename, pane split, pane run, agent start" '[ "$(grep -P "^(workspace\tcreate\t|tab\trename\t|pane\tsplit\t|pane\trun\t|agent\tstart\t)" "$tmp/calls" | cut -f1-2)" = "$(printf "workspace\tcreate\ntab\trename\npane\tsplit\npane\trun\nagent\tstart")" ]'
check "LY1 one workspace create, no tab create" '[ "$(cnt "^workspace\tcreate\t")" = 1 ] && [ "$(cnt "^tab\tcreate\t")" = 0 ] && hascall "workspace\tcreate\t--cwd\t%s\t--label\torchestrator / T004\t--no-focus" "$(wt)"'
check "LY1 split the root pane right, no focus" 'hascall "pane\tsplit\t%s\t--direction\tright\t--cwd\t%s\t--no-focus" "$(pane)" "$(wt)"'
check "LY1 lazygit in the new pane" 'hascall "pane\trun\t%s\tlazygit" "$(lazypane)"'
check "LY1 no Dev Servers or VM tab" '! grep -qP "Dev Servers|\tVM(\t|\$)" "$tmp/calls"'

rfresh; rrun bash "$script" start "${rsargs[@]}"
check "LY2 exit 0" '[ $rc = 0 ]'
check "LY2 layout calls on the machine, in order" '[ "$(grep -P "^--machine\tlaptop\t(workspace\tcreate\t|tab\trename\t|pane\tsplit\t|pane\trun\t|agent\tstart\t)" "$tmp/calls" | cut -f3-4)" = "$(printf "workspace\tcreate\ntab\trename\npane\tsplit\npane\trun\nagent\tstart")" ]'
check "LY2 one workspace create on the machine, no call names stubMainWS, no worktree list" '[ "$(rcnt "workspace\tcreate\t")" = 1 ] && rcall "workspace\tcreate\t--cwd\t%s\t--label\tproj / T004\t--no-focus" "/stubhome/proj-t004" && ! grep -q stubMainWS "$tmp/calls" && ! grep -qP "worktree\tlist" "$tmp/calls"'
check "LY2 split the root pane right, no focus, on the machine" 'rcall "pane\tsplit\t%s\t--direction\tright\t--cwd\t%s\t--no-focus" "$(pane)" "$(wt)"'
check "LY2 lazygit in the new pane, on the machine" 'rcall "pane\trun\t%s\tlazygit" "$(lazypane)"'
check "LY2 no Dev Servers or VM, on the machine" '! grep -qP "Dev Servers|\tVM(\t|\$)" "$tmp/calls"'

rfresh; HENV=1 run bash "$script" start "${rsargs[@]}"
check "R18 exit 0, label from the local orchestrator workspace" '[ $rc = 0 ] && rcall "workspace\tcreate\t--cwd\t%s\t--label\torchestrator / T004\t--no-focus" "/stubhome/proj-t004"'
check "R18 exactly one local workspace list, with no --machine" '[ "$(grep -cP "^workspace\tlist(\t|\$)" "$tmp/calls")" = 1 ]'

jqmv() { local f=$1; shift; jq -c "$@" "$tmp/$f" > "$tmp/$f.new" && mv "$tmp/$f.new" "$tmp/$f"; }
setcwd() { local o; o=$(wt); jqmv tc.json --arg p "$1" '.result.root_pane.cwd = $p'; jqmv panes.json --arg o "$o" --arg p "$1" 'map(if .cwd == $o then .cwd = $p else . end)'; }
addwt() { jqmv wt.json --arg p "$1" --arg b "$2" --argjson l "$3" '. + [{path:$p,branch:$b,is_linked_worktree:$l}]'; }
moveto() {
  local f=$1 b=$2 k=${3:-} o p
  o=$(wt)
  if [[ $o == /stubhome/* ]]; then
    p=/stubhome/$f
    if [ -n "$k" ]; then printf '%s\n' "$k" > "$tmp/rmarker"; else rm -f "$tmp/rmarker"; fi
  else
    p=$tmp/$f
    [ "$o" = "$p" ] || mv "$o" "$p"
    [ -z "$k" ] || printf '%s\n' "$k" > "$p/.stratum/worker"
    jqmv "$f/.stratum/git-guard.json" --arg b "$b" '.branch = $b'
  fi
  setcwd "$p"
  jqmv wt.json --arg o "$o" --arg p "$p" --arg b "$b" 'map(if .path == $o then (.path = $p | .branch = $b) else . end)'
}
P94=${P//repo-t004/repo-94}
pcall() { hascall "agent\tprompt\tworker-t004\t%s\t--wait\t--until\tworking\t--until\tblocked\t--timeout\t30000" "$1"; }
ghpr() { [ "$(cat "$tmp/gh_calls")" = "$(printf 'pr\tlist\t--head\t%s\t--state\topen\t--json\tnumber\t-q\tlength' "$1")" ]; }
foundend() { grep -P '^found\tworker-t004\t' <<<"$out" | awk -F'\t' '{print $7, $NF}'; }

mk; moveto repo-94 repo-94 t004
run bash "$script" goal T004 --test "$testcmd"
check "RB2 goal on a real-branch worker: exit 0, P names repo-94, one prompt" '[ $rc = 0 ] && pcall "$P94" && never 0 1'
mk; moveto repo-94 repo-94 t004; states done working; printf 'R\n' > "$(wt)/result.md"
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "RB2 followup on a real-branch worker: exit 0, fuP names repo-94, one prompt" '[ $rc = 0 ] && pcall "$P94" && never 0 1'
mk; moveto repo-94 repo-94 t004; states done
run bash "$script" close T004
check "RB2 close on a real-branch worker: exit 0, gh pr list --head repo-94" '[ $rc = 0 ] && ghpr repo-94'
mk; moveto repo-94 repo-94 t004
run bash "$script" list
check "RB2 list on a real-branch worker: the line has the path repo-94 and ends with repo-94" '[ $rc = 0 ] && [ "$(foundend)" = "$tmp/repo-94 repo-94" ]'

rmk; moveto proj-94 proj-94 t004
git -C "$repo" branch -q proj-94
b94=$(git -C "$repo" rev-parse proj-94)
rrun bash "$script" result T004 --machine laptop
check "RB3 saved machine worker moved to /stubhome/proj-94: exit 0, one marker read of that path" '[ $rc = 0 ] && [ "$(grep -c "stratum/worker$" "$tmp/ssh")" = 1 ] && sshs | grep -qF -- "/stubhome/proj-94/.stratum/worker"'
check "RB3 result fetches proj-94:proj-94 from /stubhome/proj-94" 'grep -qxF "$(printf "ENV=ssh -o BatchMode=yes\tfetch\t--\tu@stubhost:/stubhome/proj-94\tproj-94:proj-94")" "$tmp/gitlog" && hasline "fetched\tworker-t004\t%s" "$b94"'
git -C "$repo" branch -q -D proj-94

mk; moveto repo-94 repo-94 t004; states done
printf '{}\n' > "$repo/.stratum/git-guard.json"; printf 't004\n' > "$repo/.stratum/worker"
setcwd "$repo"; addwt "$repo" main false
run bash "$script" close T004
check "WP1 pane in the main checkout, which is not linked: close refuses, exit 1, no close, guard file kept" '[ $rc = 1 ] && [ "$out" = "No worker worker-t004 on local." ] && never 0 0 && [ -e "$repo/.stratum/git-guard.json" ]'
rm -f "$repo/.stratum/git-guard.json" "$repo/.stratum/worker"
mk; moveto repo-94 repo-94 t004; states done
mkdir -p "$tmp/repo-95/.stratum"; printf 't005\n' > "$tmp/repo-95/.stratum/worker"; printf '{}\n' > "$tmp/repo-95/.stratum/git-guard.json"
addwt "$tmp/repo-95" repo-95 true; setcwd "$tmp/repo-95"
run bash "$script" close T004
check "WP2 pane in another worker's linked worktree: close refuses, exit 1, no close, both files kept" '[ $rc = 1 ] && [ "$out" = "No worker worker-t004 on local." ] && never 0 0 && [ -e "$tmp/repo-95/.stratum/worker" ] && [ -e "$tmp/repo-95/.stratum/git-guard.json" ]'
mk; moveto repo-94 repo-94 t004; states done
STUB_FAIL="workspace close" run bash "$script" close T004
check "WP3 close with a failing workspace close: exit 1, the close was tried, the marker stays" '[ $rc = 1 ] && hascall "workspace\tclose\t%s" "$(wsid)" && [ -e "$tmp/repo-94/.stratum/worker" ]'
reset
run bash "$script" close T004
check "WP3 retried close: exit 0, the closed line" '[ $rc = 0 ] && hasline "closed\tworker-t004"'

mk; moveto repo-worker-t004 worker-t004; states done; printf 'R\n' > "$(wt)/result.md"
run bash "$script" wait T004
check "OW1 old worker wait with result.md: state finished" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
mk; moveto repo-worker-t004 worker-t004; printf 'R\n' > "$(wt)/result.md"
run bash "$script" result T004
check "OW2 old worker result: the result line names the folder" '[ $rc = 0 ] && hasline "result\tworker-t004\t%s/result.md" "$tmp/repo-worker-t004"'
mk; moveto repo-worker-t004 worker-t004; states done
run bash "$script" close T004
check "OW3 old worker close: gh pr list --head worker-t004, the folder line" '[ $rc = 0 ] && ghpr worker-t004 && hasline "folder\t%s\tready to remove" "$tmp/repo-worker-t004"'
mk; moveto repo-worker-t004 worker-t004
run bash "$script" list
check "OW4 old worker list: the line ends with the folder, the workspace label, worker-t004" '[ $rc = 0 ] && grep -P "^found\tworker-t004\t" <<<"$out" | grep -qP "\t\Q$tmp/repo-worker-t004\E\torchestrator / T004\tworker-t004\$"'
mk; moveto repo-worker-t004 worker-t004
run bash "$script" goal T004 --test "$testcmd"
check "OW5 old worker goal: P names worker-t004" '[ $rc = 0 ] && pcall "${P//repo-t004/worker-t004}" && never 0 1'
mk; moveto repo-worker-t004 worker-t004; states done; printf 'R\n' > "$(wt)/result.md"; setcwd /stub/elsewhere
run bash "$script" wait T004
check "OW6 old worker with the pane in /stub/elsewhere: wait still finds it by branch" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
rmk; moveto proj-worker-t004 worker-t004
git -C "$repo" branch -q worker-t004
rrun bash "$script" result T004 --machine laptop
check "OW7 old saved machine worker result: fetches worker-t004:worker-t004" '[ $rc = 0 ] && grep -qxF "$(printf "ENV=ssh -o BatchMode=yes\tfetch\t--\tu@stubhost:/stubhome/proj-worker-t004\tworker-t004:worker-t004")" "$tmp/gitlog"'
git -C "$repo" branch -q -D worker-t004

rnrun() { printf 'worker-t004\tlaptop\t%s\tT004\n' "$1" > "$nroster"; rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$nroster" --machine laptop --repo '~/proj' "${@:2}"; }
nmadd() { ghascall "-C\t%s\tworktree\tadd\t-q\t-b\t%s\t%s\t%s" "$repo" "$1" "$2" "$sha"; }
nmwt() { hasline "worker\tworker-t004\tlocal\t%s\t%s\t%s\t%s" "$(tabid)" "$(pane)" "$1" "$2" && [ "$(wt)" = "$2" ]; }

fresh; nrun repo-94 --issue 94
check "NM1 --issue 94: exit 0" '[ $rc = 0 ]'
check "NM1 git worktree add -b repo-94 at the sibling folder repo-94" 'nmadd repo-94 "$tmp/repo-94"'
check "NM1 worker line field 6 is repo-94 and the folder is repo-94" 'nmwt repo-94 "$tmp/repo-94"'
check "NM1 guard branch is repo-94" '[ "$(jq -r .branch "$(wt)/.stratum/git-guard.json")" = repo-94 ]'
check "NM1 brief has Branch: repo-94" 'grep -qxF -- "- Branch: repo-94" "$(wt)/brief.md"'
check "NM1 the agent prompt names branch repo-94" 'pcall "$P94"'

fresh; nrun repo-93_t004 --issue 93 --issue-task
check "NM2 --issue 93 --issue-task: exit 0, branch and folder repo-93_t004" '[ $rc = 0 ] && nmadd repo-93_t004 "$tmp/repo-93_t004" && nmwt repo-93_t004 "$tmp/repo-93_t004"'

fresh; nrun parasat-prod-142 --project Parasat --env PROD --issue 142
check "NM3 --project Parasat --env PROD --issue 142: exit 0, branch parasat-prod-142 at the sibling folder" '[ $rc = 0 ] && nmadd parasat-prod-142 "$tmp/parasat-prod-142" && nmwt parasat-prod-142 "$tmp/parasat-prod-142"'

fresh; printf '# Autonomous sessions\nbody\n' > "$task"; nrun repo-autonomous_sessions
check "NM4 no issue, heading Autonomous sessions: branch and folder repo-autonomous_sessions" '[ $rc = 0 ] && nmadd repo-autonomous_sessions "$tmp/repo-autonomous_sessions" && nmwt repo-autonomous_sessions "$tmp/repo-autonomous_sessions"'

fresh; printf '# **Fix**: the bug!\nbody\n' > "$task"; nrun repo-fix_the_bug_
check "NM5 heading with marks: branch and folder repo-fix_the_bug_" '[ $rc = 0 ] && nmadd repo-fix_the_bug_ "$tmp/repo-fix_the_bug_" && nmwt repo-fix_the_bug_ "$tmp/repo-fix_the_bug_"'

fresh; printf '# %s\nbody\n' "$l40" > "$task"; l30=${l40:0:30}; nrun "repo-${l30,,}"
x6=$(basename "$(wt)"); x6=${x6#repo-}
check "NM6 a 40 letter heading: the part after repo- is exactly 30 characters, the first 30 lower-cased" '[ $rc = 0 ] && [ ${#x6} = 30 ] && [ "$x6" = "${l30,,}" ] && nmadd "repo-${l30,,}" "$tmp/repo-${l30,,}"'

fresh; nrun repo-t004
check "NM7 no issue, no heading: branch and folder repo-t004" '[ $rc = 0 ] && nmadd repo-t004 "$tmp/repo-t004" && nmwt repo-t004 "$tmp/repo-t004"'

for k in project:../x project:.x 'env:a b' env: issue:.. 'issue:a;b'; do
  fresh; nrun repo-t004 "--${k%%:*}" "${k#*:}"
  prej "NM8 --${k%%:*} '${k#*:}'" "Name part ${k#*:} must be letters, digits, dot, underscore or dash, start with a letter or digit, and have no \"..\"."
  check "NM8 --${k%%:*} '${k#*:}' empty git log" '[ ! -s "$tmp/gitlog" ]'
done

fresh; nrun repo-t004 --issue-task
check "NM9 --issue-task with no --issue: exit 2, the usage line names the new flags, no herdr call" '[ $rc = 2 ] && [[ "$(head -n1 <<<"$out")" == usage:*"[--project <p>] [--env <e>] [--issue <n> [--issue-task]]"* ]] && [ ! -s "$tmp/calls" ]'

mr="$tmp/My Repo"; rm -rf "$mr"; mkdir -p "$mr"
git -C "$mr" init -q; : > "$mr/keep"; git -C "$mr" add keep; git -C "$mr" -c user.name=t -c user.email=t@t commit -q -m first
fresh; RUNDIR="$mr" nrun repo-t004
prej NM10 "The repo folder name my repo is not a safe name part. Pass --project <name>."
check "NM10 empty git log" '[ ! -s "$tmp/gitlog" ]'
fresh; RUNDIR="$mr" nrun myrepo-t004 --project myrepo
check "NM10 --project myrepo: exit 0, folder myrepo-t004 next to the repo" '[ $rc = 0 ] && [ "$(wt)" = "$tmp/myrepo-t004" ] && [ -d "$tmp/myrepo-t004" ]'
rm -rf "$mr"

rfresh; rrun bash "$script" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$rroster" --machine laptop --repo '~'
check "NM11 --repo ~: exit 1, one line, the unsafe name line" '[ $rc = 1 ] && [ "$(printf "%s\n" "$out" | grep -c .)" = 1 ] && [ "$out" = "The repo folder name ~ is not a safe name part. Pass --project <name>." ]'
check "NM11 --repo ~: no ssh call, no workspace create, only the machine checks" '[ ! -s "$tmp/ssh" ] && [ "$(rcnt "workspace\tcreate\t")" = 0 ] && rreadonly'
rfresh; rnrun proj-94 --issue 94
check "NM11 --repo ~/proj --issue 94: exit 0, workspace create in /stubhome/proj-94" '[ $rc = 0 ] && rcall "workspace\tcreate\t--cwd\t%s\t--label\tproj / T004\t--no-focus" /stubhome/proj-94'

nm15() {
  fresh; printf 'worker-t004\tlocal\tworker-t004\tT004\n' > "$tmp/nroster15"
  run bash "$1" start T004 --task "$task" --test "$testcmd" --lane "$lane" --roster "$tmp/nroster15"
  check "NM15 roster row with another branch: exit 1, the must-name line, no herdr call, no git call" '[ $rc = 1 ] && [ "$out" = "Roster row for worker-t004 must name branch repo-t004." ] && [ ! -s "$tmp/calls" ] && [ ! -s "$tmp/gitlog" ]'
}
nm15 "$script"

fresh; git -C "$repo" branch -q repo-94; nrun repo-94 --issue 94
check "NM12 branch repo-94 taken: exit 1, one stopped line with git's message" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: fatal: a branch named '"'"'repo-94'"'"' already exists"'
check "NM12 worker line has -, no workspace create" 'hasline "worker\tworker-t004\tlocal\t-\t-\t-\t-" && [ "$(cnt "^workspace\tcreate\t")" = 0 ]'
git -C "$repo" branch -q -D repo-94

fresh; mkdir "$tmp/repo-94"; nrun repo-94 --issue 94
check "NM13 folder repo-94 taken: exit 1, one stopped line, worker line with -, no workspace create" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: %s already exists" "$tmp/repo-94" && hasline "worker\tworker-t004\tlocal\t-\t-\t-\t-" && [ "$(cnt "^workspace\tcreate\t")" = 0 ]'

rfresh; rnrun proj-94 --issue 94
check "NM14 saved machine --issue 94: exit 0, the worktree ssh tests the folder and adds branch proj-94" '[ $rc = 0 ] && sshs | grep -qF -- "[ ! -e /stubhome/proj-94 ]" && sshs | grep -qF -- "worktree add -q -b proj-94"'
check "NM14 the worktree ssh call comes before workspace create" 'n=$(grep -n "worktree add -q -b proj-94" "$tmp/ssh" | head -n1 | cut -d: -f1) && [ -n "$n" ] && awk -v n="$n" "/^ssh\$/{i++; if (i == n) s = NR} /^workspace create\$/{c = NR} END{exit !(s && c && s < c)}" "$tmp/order"'
rfresh; STUB_SSH_RC=1 STUB_SSH_ON="worktree add" rnrun proj-94 --issue 94
check "NM14 the worktree ssh fails: exit 1, zero workspace create" '[ $rc = 1 ] && [ "$(rcnt "workspace\tcreate\t")" = 0 ]'

mk1() {
  fresh; run bash "$1" start "${sargs[@]}"
  check "MK1 the marker is a plain file holding exactly t004" '[ -f "$(wt)/.stratum/worker" ] && [ ! -L "$(wt)/.stratum/worker" ] && [ "$(cat "$(wt)/.stratum/worker")" = t004 ] && [ "$(wc -c < "$(wt)/.stratum/worker")" = 5 ]'
}
mk1 "$script"

fresh; STUB_WT_LINK=marker run bash "$script" start "${sargs[@]}"
check "MK2 a symlinked marker: exit 1, one stopped line naming it, target unchanged, no agent start" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: %s is a symlink" "$(wt)/.stratum/worker" && [ "$(cat "$tmp/outside.txt")" = "OUTSIDE TXT" ] && [ "$(cnt "^agent\tstart\t")" = 0 ]'
fresh; STUB_WT_LINK=markerfile run bash "$script" start "${sargs[@]}"
check "MK2 an existing marker file: exit 1, one stopped line naming it, file unchanged, no agent start" '[ $rc = 1 ] && [ "$(grep -c "^stopped:" <<<"$out")" = 1 ] && hasline "stopped: %s already exists" "$(wt)/.stratum/worker" && [ "$(cat "$(wt)/.stratum/worker")" = "TRACKED MARKER" ] && [ "$(cnt "^agent\tstart\t")" = 0 ]'

rfresh; rrun bash "$script" start "${rsargs[@]}"
mw="printf '%s\\n' t004 > /stubhome/proj-t004/.stratum/worker"
c=$(sed -n 3p "$tmp/ssh"); pre=${c%%"$mw"*}
check "MK3 the brief ssh writes the marker after the guard file" '[ $rc = 0 ] && [ "$pre" != "$c" ] && [[ $pre == *"> /stubhome/proj-t004/.stratum/git-guard.json"* ]]'
rxstart
check "MK3 with STUB_SSH_EXEC the marker on the machine holds t004" '[ $rc = 0 ] && [ "$(cat "$rw/.stratum/worker")" = t004 ] && [ ! -L "$rw/.stratum/worker" ]'

mk; states done
had=; [ ! -f "$(wt)/.stratum/worker" ] || had=1
run bash "$script" close T004
check "MK4 local close removes a marker that was there and keeps the folder" '[ -n "$had" ] && [ $rc = 0 ] && [ ! -e "$(wt)/.stratum/worker" ] && [ -d "$(wt)" ]'
mk; states working
run bash "$script" close T004
check "MK4 a refused close keeps the marker" '[ $rc = 1 ] && [ -f "$(wt)/.stratum/worker" ]'
mk; states done
STUB_FAIL="workspace close" run bash "$script" close T004
check "MK4 a close with a failing workspace close keeps the marker" '[ $rc = 1 ] && hascall "workspace\tclose\t%s" "$(wsid)" && [ -f "$(wt)/.stratum/worker" ]'

rmk; states done
rrun bash "$script" close T004 --machine laptop
check "MK5 saved machine close: exit 0, the guard-file rm -f ssh command does not name the marker, a separate last ssh rm -f removes it after the workspace close" '[ $rc = 0 ] && c=$(grep "rm -f" "$tmp/ssh" | grep "git-guard.json") && [ "$(grep -c . <<<"$c")" = 1 ] && ! grep -q "stratum/worker" <<<"$c" && [ "$(tail -n1 "$tmp/ssh" | grep -c "rm -f /stubhome/proj-t004/.stratum/worker")" = 1 ] && ! tail -n1 "$tmp/ssh" | grep -q git-guard && awk "/^ssh\$/{s = NR} /^workspace close\$/{w = NR} END{exit !(w && s > w)}" "$tmp/order"'

swbr() { jqmv wt.json --arg p "$(wt)" --arg b "$1" 'map(if .path == $p then .branch = $b else . end)'; }
rmk; swbr dev; printf '{"commit":"auto","branch":"proj-t004"}\n' > "$tmp/rguard"
rrun bash "$script" result T004 --machine laptop
check "GB1 saved machine worker switched to dev: result exits 1 with the refused line, no git fetch" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is on branch dev, not its branch proj-t004. Result refused." ] && [ ! -s "$tmp/gitlog" ]'
rmk; swbr dev; printf '{"commit":"auto","branch":"proj-t004"}\n' > "$tmp/rguard"; states done
rrun bash "$script" close T004 --machine laptop
check "GB2 saved machine worker switched to dev: close exits 1 with the refused line, no gh call, nothing closed, no ssh rm" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is on branch dev, not its branch proj-t004. Close refused." ] && [ ! -s "$tmp/gh_calls" ] && rnever 0 0 0 && ! grep -q "rm -" "$tmp/ssh"'
rmk; : > "$tmp/rguard"
rrun bash "$script" result T004 --machine laptop
check "GB3 saved machine worker with no guard branch: result exits 1, no git fetch" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 has no branch in .stratum/git-guard.json. Result refused." ] && [ ! -s "$tmp/gitlog" ]'
mk; swbr dev; states done
run bash "$script" close T004
check "GB4 local worker switched to dev: close exits 1 with the refused line, no gh call, nothing closed, guard file and marker stay" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 is on branch dev, not its branch repo-t004. Close refused." ] && [ ! -s "$tmp/gh_calls" ] && never 0 0 && [ -f "$(wt)/.stratum/git-guard.json" ] && [ -f "$(wt)/.stratum/worker" ]'
mk; rm -f "$(wt)/.stratum/git-guard.json"; states done
run bash "$script" close T004
check "GB5 local worker with no guard file: close exits 1, no gh call, nothing closed" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 has no branch in .stratum/git-guard.json. Close refused." ] && [ ! -s "$tmp/gh_calls" ] && never 0 0'

mk; states done; printf 'R\n' > "$(wt)/result.md"
run issue='a b' proj='../x' envn='a b' bash "$script" wait T004
check "EV1 exported issue, proj, envn with spaces: wait exits 0, state finished" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
run issue='a b' bash "$script" list
check "EV2 exported issue with a space: list exits 0" '[ $rc = 0 ] && grep -qP "^found\tworker-t004\t" <<<"$out"'
fresh; run issue=94 proj=other envn=prod bash "$script" start "${sargs[@]}"
check "EV3 exported issue=94, proj, envn: start without the flags uses branch repo-t004" '[ $rc = 0 ] && nmadd repo-t004 "$tmp/repo-t004"'

qrec="$tmp/qrec"
bt="$tmp/beatdir/beat"
mkdir -p "$tmp/beatdir"
qlong() { seq -f 'prior %g' 20; dialogpane; printf '%s\n' '  ⏵⏵ auto mode on (shift+tab to cycle)'; }
qjoin() { awk '{ a[NR] = $0 } END { for (i = 1; i <= NR; i++) printf "%s%s", (i > 1 ? " | " : ""), a[i] }'; }
blk() { awk '{ print } /Enter to select/ { exit }' "$1" | tail -n 15 | qjoin; }
lst() { tail -n 15 "$1" | qjoin; }
qrow() { awk -F'\t' -v w="$1" -v q="$2" -v a="$3" 'NF == 6 && $1 ~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$/ && $2 == "worker-t004" && $3 == "tab worker-t004" && $4 == w && $5 == q && $6 == a { f = 1 } END { exit !f }' "$qrec" && [ "$(grep -c . "$qrec")" = 1 ] && [ $(( $(date +%s) - $(date -d "$(cut -f1 "$qrec")" +%s) )) -ge -2 ] && [ $(( $(date +%s) - $(date -d "$(cut -f1 "$qrec")" +%s) )) -le 300 ]; }
qhashl() { head -n "$(grep -n 'Enter to select' "$1" | tail -n 1 | cut -d: -f1)" "$1" | tail -n 15 | sha256sum | cut -c1-12; }
bfirst() { awk -v t="$t0" 'NR == 1 { r = (($3 + 0) >= t) } END { exit !r }' "$tmp/beatlog"; }
bslice() { awk -v t="$t0" '$1 == "agent" && $2 == "wait" { n++ } n > 0 && ($3 + 0) >= t { s[n] = 1 } END { for (i = 1; i <= 54; i++) if (!s[i]) bad = 1; exit !(n == 54 && !bad) }' "$tmp/beatlog"; }
nosend() { [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]; }
anotherprompt='The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt.'

mk; states done; dialogpane > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt")
run bash "$script" wait T004
check "QS1 wait, open question: exit 4, one screen line, 12 hex hash of the block that ends at Enter to select, after the state line and before pane text:" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [[ "$(shash)" =~ ^[0-9a-f]{12}$ ]] && [ "$(shash)" = "$qh" ] && [ "$(grep -oP "^(state(?=\t)|screen(?=\t)|pane text:$)" <<<"$out")" = "$(printf "state\nscreen\npane text:")" ]'
mk; rm -f "$wr.seen"; states done; dialogpane > "$tmp/pane.txt"
wrun
check "QS2 watch, open question: exit 4, one screen line with the block hash" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$qh" ]'
mk; states done; qlong > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt")
run bash "$script" wait T004; h1=$(shash)
states done; qlong | sed 's/auto mode on/auto mode off/' > "$tmp/pane.txt"
run bash "$script" wait T004; h2=$(shash)
states done; qlong | sed 's/I pick the newest one/I pick the oldest one/' > "$tmp/pane.txt"
run bash "$script" wait T004; h3=$(shash)
states done; qlong | sed 's/^prior 1$/prior one/' > "$tmp/pane.txt"
run bash "$script" wait T004; h4=$(shash)
check "QS3 a status line below the block changes nothing: the same hash, the 15-line block of the pane" '[ "$h1" = "$qh" ] && [ "$h2" = "$h1" ]'
check "QS3 a line inside the block changes the hash, a line above the 15 lines does not" '[ -n "$h3" ] && [ "$h3" != "$h1" ] && [ "$h4" = "$h1" ]'

mk; states done; dialogpane > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt"); states done working
run bash "$script" answer T004 --screen "$qh" --text "use main"
check "QA1 answer --screen <hash> --text: exit 0, Type something key, text and Enter sent" '[ $rc = 0 ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$qh" --keys 2
check "QA2 answer --screen <hash> --keys 2: exit 0, key 2 sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
dialogpane | sed 's/folder/dir/' > "$tmp/swap.after"; echo 1 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QR1 the pane shows another question when answer reads it: exit 1, the other-prompt line, no key and no text sent, no record line" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && nosend && [ ! -s "$qrec" ]'
mk; states done working; dialogpane | sed 's/folder/dir/' > "$tmp/pane.txt"; rm -f "$qrec"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --keys 2
check "QR2 a late answer to a newer question (old hash): exit 1, the other-prompt line, nothing sent, no record line" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && nosend && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
printf '%s\n' 'Done. Ran the tests.' 'All green.' > "$tmp/swap.after"; echo 1 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --keys 2
check "QR3 the question is gone when answer reads it: exit 1, the other-prompt line, nothing sent, no record line" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && nosend && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"
dialogpane | sed 's/folder/dir/' > "$tmp/swap.after"; echo 1 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --text "use main"
check "QR4 no --record, the pane shows another question when answer reads it: exit 1, the other-prompt line, no key and no text sent" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && nosend'
mk; states done working; dialogpane | sed 's/folder/dir/' > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$qh" --keys 2
check "QR5 no --record, a late answer to a newer question (old hash): exit 1, the other-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && nosend'
mk; states done working; dialogpane > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt"); qq=$(blk "$tmp/pane.txt"); rm -f "$qrec"
dialogpane | sed -e 's/folder/dir/' -e 's/3\. Type something/4. Type something/' > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QR6 the pane shows another question (Type something is 4) on the third read, answer --screen <hash> --text: exit 0, the Type something key 3 of the hashed question, never key 4, the record holds the hashed question" '[ $rc = 0 ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ] && qrow answer "$qq" "text use main"'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --keys 2 1
check "QK1 a question with --screen and two keys: exit 1, the one-key line, nothing sent, no record line" '[ $rc = 1 ] && [ "$out" = "A question with --screen takes one key. Nothing sent." ] && nosend && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
printf '%s\n' 'Done. Ran the tests.' 'All green.' > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QC1 the question closes after the typed text, answer --screen <hash> --text: exit 1, the closed line, key 3 and the text sent, no Enter, no record line" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main" "$(pane)")" ] && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
{ dialogpane; printf '%s\n' "$rule" ' Do you want to proceed?' '❯ 1. Yes' '  2. No, and tell Claude what to do differently (esc)'; } > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QC3 a permission dialog opens below the question after the typed text, answer --screen <hash> --text: exit 1, the closed line, no Enter, no record line" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(cnt "^pane\tsend-keys\t[^\t]*\tenter$")" = 0 ] && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"
printf '%s\n' 'Done. Ran the tests.' 'All green.' > "$tmp/swap.after"; echo 3 > "$tmp/swap.at"
run bash "$script" answer T004 --text "use main"
check "QC2 the question closes after the typed text, answer --text with no --screen: exit 1, the closed line, key 3 and the text sent, no Enter" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main" "$(pane)")" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
reviewpane > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QC4 the question closes to the Ready form after the typed text, answer --screen <hash> --text: exit 1, the closed line, key 3 and the text sent, no Enter, no record line" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main" "$(pane)")" ] && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
realreview > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QC5 the question closes to a review screen with no Ready line after the typed text: exit 1, the closed line, key 3 and the text sent, no Enter, no record line" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main" "$(pane)")" ] && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
truncreview > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QC7 the question closes to a truncated review screen with Enter to select in a kept answer, after the typed text: exit 1, the closed line, no Enter, no record line" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main" "$(pane)")" ] && [ ! -s "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"
typereview > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --text "use main"
check "QC6 no --screen: the lookup read shows a review screen with a Type something answer: exit 1, the review-screen line, zero send-keys and zero send-text" '[ $rc = 1 ] && [ "$out" = "The pane shows the review screen. Answer it with --keys. Nothing sent." ] && [ "$(cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ]'
mk; states blocked working; printf '%s\n' 'Working on it.' > "$tmp/pane.txt"; rm -f "$qrec"
realreview > "$tmp/swap.after"; echo 2 > "$tmp/swap.at"
run bash "$script" answer T004 --record "$qrec" --text "use main"
check "QC8 no question: the post-paste read shows a review screen: exit 1, the closed line, the text sent, no Enter, no record line" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\npane\tsend-text\t%s\tuse main" "$(pane)")" ] && [ ! -s "$qrec" ]'
mk; states blocked working; printf '%s\n' 'Working on it.' > "$tmp/pane.txt"; rm -f "$qrec"
STUB_READ_OK=2 run bash "$script" answer T004 --record "$qrec" --text "use main"
check "QC9 no question: the post-paste read fails: exit 1, the closed line, the text sent, no Enter, no record line" '[ $rc = 1 ] && [ "$out" = "Text sent, Enter not sent: the question closed." ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\npane\tsend-text\t%s\tuse main" "$(pane)")" ] && [ ! -s "$qrec" ]'
mk; states blocked; { printf '%s\n' "● I can add the allow rule, so the dialog does not ask again. I don't ask again after that."; seq -f '  line %g' 10; dialogpane; } > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working; reset
run bash "$script" answer T004 --screen "$h" --text "use main"
check "QA3 a question with don't ask again 19 lines above Enter to select, answer --screen <hash> --text: exit 0, the Type something key 3, then the text and Enter" '[ -n "$h" ] && [ $rc = 0 ] && [ "$(sendlog)" = "$(printf "agent\tget\tworker-t004\nagent\tsend-keys\tworker-t004\t3\npane\tsend-text\t%s\tuse main\npane\tsend-keys\t%s\tenter\nagent\twait\tworker-t004\t--until\tworking\t--timeout\t5000\nagent\tget\tworker-t004" "$(pane)" "$(pane)")" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
run record="$qrec" bash "$script" answer T004 --keys 2
check "EV4 exported record and no --record: answer exits 0, key 2 sent, no record file" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2" && [ ! -e "$qrec" ]'
mk; states done working; dialogpane > "$tmp/pane.txt"
run scr=000000000000 bash "$script" answer T004 --keys 2
check "EV5 exported scr and no --screen: answer on a question exits 0, key 2 sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
mk; states done; { dialogpane; printf '%s\n' 'prior output'; dialogpane | sed 's/folder/dir/'; } > "$tmp/pane.txt"
run bash "$script" wait T004
check "QS4 two Enter to select lines: the block ends at the last one, not the first" '[ $rc = 4 ] && [ "$(shash)" = "$(qhashl "$tmp/pane.txt")" ] && [ "$(shash)" != "$(qhash "$tmp/pane.txt")" ]'
mk; states done; reviewpane > "$tmp/pane.txt"
run bash "$script" wait T004; h1=$(shash); n1=$(grep -c "^screen" <<<"$out")
states done; reviewpane | sed 's/2\. Cancel/2. Abort/' > "$tmp/pane.txt"
run bash "$script" wait T004; h2=$(shash)
states done; { reviewpane; printf '%s\n' '  ⏵⏵ auto mode on (shift+tab to cycle)'; } > "$tmp/pane.txt"
run bash "$script" wait T004; h3=$(shash)
check "QS5 review screen with an empty line before the options: wait prints one screen line, a changed 2. Cancel changes the hash" '[ "$n1" = 1 ] && [ -n "$h1" ] && [ -n "$h2" ] && [ "$h2" != "$h1" ]'
check "QS6 review screen: the hash covers the lines up to the Ready line and the option lines, not the empty line between, and a status line below the options does not change it" '[ "$h1" = "$(reviewpane | sed 5d | sha256sum | cut -c1-12)" ] && [ "$h3" = "$h1" ]'
states done working; reviewpane > "$tmp/pane.txt"; rm -f "$qrec"
run bash "$script" answer T004 --screen "$h1" --record "$qrec" --keys 1
check "QD18 review screen, answer --screen --record --keys 1: exit 0, key 1 sent once, the question field holds the option lines 1. Submit answers and 2. Cancel" '[ $rc = 0 ] && [ "$(cnt "^agent\tsend-keys\tworker-t004\t1\$")" = 1 ] && qrow answer "$(reviewpane | sed 5d | qjoin)" "keys 1"'
mk; states blocked; { dialogpane; printf '%s\n' '  ⏵⏵ auto mode on (shift+tab to cycle)'; } > "$tmp/pane.txt"
run bash "$script" wait T004; h1=$(shash)
states blocked; { dialogpane; printf '%s\n' "$rule" '❯ ' "$rule" '  ⏵⏵ auto mode on (shift+tab to cycle)'; } > "$tmp/pane.txt"
run bash "$script" wait T004
check "QS7 a question block with an input box below it is not an open question: exit 4, no screen line; its twin with only a status line below prints the block hash" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out" && [ "$h1" = "$(qhash "$tmp/pane.txt")" ]'

mk; states done; realreview > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS8 wait, review screen with the lone Review your answers line: exit 4, one screen line, hash = rhash of the review block" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(rhash "$tmp/pane.txt")" ]'
mk; states done working; realreview > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$(rhash "$tmp/pane.txt")" --keys 1
check "QD19 review screen, answer --screen <hash> --keys 1 while done: exit 0, key 1 sent once" '[ $rc = 0 ] && [ "$(cnt "^agent\tsend-keys\tworker-t004\t1\$")" = 1 ]'
mk; rm -f "$wr.seen"; states done; realreview > "$tmp/pane.txt"
wrun
check "QS9 watch, review screen with the lone Review your answers line: exit 4, one screen line, hash = rhash of the review block" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(rhash "$tmp/pane.txt")" ]'
realreview > "$tmp/rr.txt"
mk; states done; { cat "$tmp/rr.txt"; printf '%s\n' '  ⏵⏵ auto mode on (shift+tab to cycle)'; } > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004; qs10=$(shash)
states done; realreview | sed 's/Web files only/All files/' > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004; qs10b=$(shash)
check "QS10 review screen with a status line below the options: the hash of the lone review block; an answer line changed: another hash" '[ "$qs10" = "$(rhash "$tmp/rr.txt")" ] && [ -n "$qs10b" ] && [ "$qs10b" != "$qs10" ]'
mk; states done; enterreview > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004; qs11=$(shash)
check "QS11 wait, review screen with an answer that says Enter to select: exit 4, one screen line, hash = rhash of the review block" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(rhash "$tmp/pane.txt")" ]'
mk; states done working; enterreview | sed 's/Web files only/All files/' > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$qs11" --keys 1
check "QD20 review screen, answer below the Enter to select answer changed, answer --screen <hash of the QS11 wait> --keys 1: exit 1, the other-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && nosend'
mk; states done; readyreview > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004; qs12=$(shash)
check "QS12 wait, review screen with the Ready words in an answer: exit 4, one screen line, hash = rhash of the review block" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(rhash "$tmp/pane.txt")" ]'
mk; states done working; readyreview | sed 's/Web files only/All files/' > "$tmp/pane.txt"
run bash "$script" answer T004 --screen "$qs12" --keys 1
check "QD21 review screen, answer below the Ready words answer changed, answer --screen <hash of the QS12 wait> --keys 1: exit 1, the other-prompt line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && nosend'
mk; states done; truncreview > "$tmp/pane.txt"; qs13=$(qhashl "$tmp/pane.txt")
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004; qs13w=$(grep -c "^screen" <<<"$out")
states done working; reset
run bash "$script" answer T004 --screen "$qs13" --keys 1
check "QS13 review screen with the heading scrolled out and Enter to select in a kept answer: wait prints no screen line, answer --screen with the old Enter to select hash: exit 1, nothing sent" '[ "$qs13w" = 0 ] && [ $rc = 1 ] && nosend'
mk; states done; { realreview; dialogpane; } > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS14 review screen lines above a live Enter to select question: exit 4, one screen line, hash = the question block hash, not rhash" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(qhashl "$tmp/pane.txt")" ] && [ "$(shash)" != "$(rhash "$tmp/pane.txt")" ]'
mk; states done; readyreview | sed 1,6d > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS15 Ready words in an answer with the heading scrolled out: wait reports blocked (exit 4) with no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
mk; states done; realreview | awk '{ print } /^  2\. Cancel$/ { print "Enter to select · ↑/↓ to navigate · Esc to cancel" }' > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS16 review screen with an Enter to select footer below 2. Cancel: exit 4, one screen line, hash = rhash of the heading through Cancel" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$(rhash "$tmp/pane.txt")" ]'
mk; states done; realreview | sed 1,6d | awk '{ print } /^  2\. Cancel$/ { print "Enter to select · ↑/↓ to navigate · Esc to cancel" }' > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS17 review screen with the heading scrolled out and an Enter to select footer below 2. Cancel: wait reports blocked (exit 4) with no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
mk; states done; printf '%s\n' 'Review your answers' '' '❯ show me the menu' '● The menu has:' '  1. Submit answers' '  2. Cancel' > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS18 an old review heading, a newer prompt line, then output that lists the two menu labels: wait reports blocked (exit 4) with no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
mk; states done; realreview | awk '{ print } /Add the line/ { print "     Review your answers" }' > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS19 review screen with an answer line that holds only the Review your answers label: wait reports blocked (exit 4) with no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
mk; states done; realreview | awk '{ print } /Add the line/ { print "     Ready to submit your answers?" }' > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS20 review screen with an answer line that holds only the Ready to submit your answers? label: wait reports blocked (exit 4) with no screen line" '[ $rc = 4 ] && ! grep -q "^screen" <<<"$out"'
oldreview() { printf '%s\n' 'Review your answers'; seq -f '  output %g' 40; printf '%s\n' '❯ '; }
mk; states done; oldreview > "$tmp/pane.txt"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS22 an old review heading, 40 lines of output, an idle prompt below: wait does not say blocked, no screen line" '[ $rc != 4 ] && ! grep -q "^state.blocked" <<<"$out" && ! grep -q "^screen" <<<"$out"'
mk; states done working; oldreview > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "QS22b the same pane, answer --keys 1: exit 1, not blocked: done, nothing sent" '[ $rc = 1 ] && [ "$out" = "not blocked: done" ] && nosend'
mk; states done working; { printf '%s\n' 'Review your answers'; seq -f '  output %g' 40; } > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 1
check "QS23 a review heading, then 40 output lines and no idle prompt (a review sign with no block), answer --keys 1: exit 1, the no-screen-hash line, nothing sent" '[ $rc = 1 ] && [ "$out" = "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent." ] && nosend'
mk; states done; realreview | awk '{ print } /Add the line/ { print "     Review your answers" }' > "$tmp/pane.txt"; printf 'R\n' > "$(wt)/result.md"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "QS21 done worker with result.md on a review screen with no hash: exit 4, state blocked, no screen line, not finished" '[ $rc = 4 ] && hasline "state\tblocked\tworker-t004\t%s" "$(pane)" && ! grep -q "^screen" <<<"$out" && ! grep -q "^state.finished" <<<"$out"'
mk; states done; dialogpane > "$tmp/pane.txt"; states done working; rm -f "$qrec"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --keys 2
check "QD1 answer --keys 2 --record: exit 0, one line: UTC time, worker, tab, answer, the block joined by ' | ', keys 2" '[ $rc = 0 ] && qrow answer "$(blk "$tmp/pane.txt")" "keys 2"'
mk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QD2 answer --text --record: exit 0, one line with the answer text use main" '[ $rc = 0 ] && qrow answer "$(blk "$tmp/pane.txt")" "text use main"'
mk; states done; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
STUB_FAIL="agent send-keys" run bash "$script" answer T004 --screen "$qh" --record "$qrec" --keys 2
check "QD3 the key send fails: exit 1, no record line" '[ $rc = 1 ] && [ ! -s "$qrec" ]'
mk; states done; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
STUB_FAIL="pane send-keys" run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text "use main"
check "QD4 the Enter of a typed answer fails: exit 1, no record line" '[ $rc = 1 ] && [ ! -s "$qrec" ]'
mk; states done; qlong > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt"); states done working; rm -f "$qrec"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --keys 2
check "QD5 the question field is the block that the hash covers, not the status line below it" '[ $rc = 0 ] && qrow answer "$(blk "$tmp/pane.txt")" "keys 2" && ! grep -q "auto mode" "$qrec"'
mk; states done working; qlong > "$tmp/pane.txt"; rm -f "$qrec"
run bash "$script" answer T004 --record "$qrec" --keys 2
check "QD6 no --screen: exit 0, the question field is the last 15 screen lines" '[ $rc = 0 ] && qrow answer "$(lst "$tmp/pane.txt")" "keys 2"'

mk; states idle working; unsentpane > "$tmp/pane.txt"; sentpane > "$tmp/pane.after"; rm -f "$qrec"
run bash "$script" resend T004 --record "$qrec"
check "QD7 resend --record: exit 0, one line: UTC time, worker, tab, resend, /goal prompt, Enter" '[ $rc = 0 ] && qrow resend "/goal prompt" Enter'
mk; states idle; sentpane > "$tmp/pane.txt"; rm -f "$qrec"
run bash "$script" resend T004 --record "$qrec"
check "QD8 resend with an empty box: exit 1, no record line" '[ $rc = 1 ] && [ ! -s "$qrec" ]'
mk; states idle; unsentpane > "$tmp/pane.txt"; rm -f "$qrec"
STUB_FAIL="pane send-keys" run bash "$script" resend T004 --record "$qrec"
check "QD7b resend, the Enter fails: exit 1, the output starts with stopped:, no record line" '[ $rc = 1 ] && [[ $out == "stopped: "* ]] && [ ! -s "$qrec" ]'
mk; states idle; unsentpane > "$tmp/pane.txt"; rm -f "$qrec"
run bash "$script" resend T004 --record "$qrec"
check "QD7c resend --record and the prompt stays: exit 7, state unsent, one line: UTC time, worker, tab, resend, /goal prompt, Enter" '[ $rc = 7 ] && hasline "state\tunsent\tworker-t004\t%s" "$(pane)" && qrow resend "/goal prompt" Enter'
mk; states blocked; { seq -f 'prior %g' 20; printf '%s\n' "$rule" 'Do you want to proceed?' '❯ 1. Yes' "  2. Yes, and don't ask again for git commands" '  3. No, and tell Claude what to do differently (esc)'; } > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working; rm -f "$qrec"
run bash "$script" answer T004 --screen "$h" --record "$qrec" --keys 1
check "QD12 permission dialog, answer --keys 1 --record: exit 0, one line with the dialog block as the question, keys 1" '[ $rc = 0 ] && qrow answer "$(printf "%s\n" "$rule" "Do you want to proceed?" "❯ 1. Yes" "  2. Yes, and don'"'"'t ask again for git commands" "  3. No, and tell Claude what to do differently (esc)" | qjoin)" "keys 1"'
apx; mkreq "$rid" 'echo hi'; rm -f "$qrec"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid" --record "$qrec"
check "QD9 pass --record: exit 0, .user written, one line: UTC time, worker, tab, pass, the request id, -" '[ $rc = 0 ] && [ -e "$lw/.stratum/approve/$rid.user" ] && qrow pass "$rid" -'
syfile user; rm -f "$qrec"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid" --record "$qrec"
check "QD10 pass --record, $rid.user cannot be written: exit 1, no record line" '[ $rc = 1 ] && [ "$out" = "Cannot write $rid.user for worker-t004." ] && [ ! -s "$qrec" ]'
rm -rf "$tmp/aptarget"
apx; mkreq "$rid" 'echo hi'; rm -f "$qrec"
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid"
check "QD11 pass with no --record works as today: exit 0, .user written, no record file" '[ $rc = 0 ] && hasline "passed\tworker-t004\t%s" "$rid" && [ -e "$lw/.stratum/approve/$rid.user" ] && [ ! -e "$qrec" ]'
autoclr
mk; states done working; dialogpane | sed "s/I pick the newest one\./I pick $(printf 'w%.0s' {1..700})\tTAB the newest one./" > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt"); rm -f "$qrec"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --keys 2
wq=$(blk "$tmp/pane.txt" | tr -d '\t'); wq=${wq: -600}
check "QD16 a block over 600 characters with a TAB in it: exit 0, 6 fields, the question field is the last 600 characters with no TAB" '[ $rc = 0 ] && [ ${#wq} = 600 ] && qrow answer "$wq" "keys 2"'
mk; states done working; dialogpane > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt"); rm -f "$qrec"
run bash "$script" answer T004 --screen "$qh" --record "$qrec" --text $'use\tmain'
check "QD17 a typed answer with a TAB: exit 0, 6 fields, the answer field has no TAB" '[ $rc = 0 ] && qrow answer "$(blk "$tmp/pane.txt")" "text usemain"'

mk; states working; rm -f "$bt" "$bt.progress" "$tmp/beatlog"; t0=$(date +%s)
STUB_BEAT="$bt" STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
check "QB1 wait --beat, a missing file: exit 3, the file is made before the first herdr call and set again at each of the 54 slices" '[ $rc = 3 ] && [ -f "$bt" ] && bfirst && bslice'
mk; states working; touch -d @1000000000 "$bt"; rm -f "$bt.progress" "$tmp/beatlog"; t0=$(date +%s)
STUB_BEAT="$bt" STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
check "QB2 wait --beat, an old file: exit 3, its mtime is set before the first herdr call and at each of the 54 slices" '[ $rc = 3 ] && bfirst && bslice'
printf 'x\n' > "$tmp/afile"
mk; states working
run bash "$script" wait T004 --beat "$tmp/afile/beat"
check "QB3 wait --beat, a file that cannot be written: exit 1, the cannot-write line, no herdr call" '[ $rc = 1 ] && [ "$out" = "Cannot write the beat file $tmp/afile/beat." ] && [ ! -s "$tmp/calls" ]'
mk; states working
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "SP1 wait with no --beat, the bound ends: exit 3, 54 agent wait calls" '[ $rc = 3 ] && [ "$(cnt "^agent\twait\t")" = 54 ]'
check "SP1 one progress line of 16 hex digits, right before state working" '[ "$(grep -cP "^progress\t[0-9a-f]{16}$" <<<"$out")" = 1 ] && [ "$(grep -B1 -xF "$(printf "state\tworking\tworker-t004\t%s" "$(pane)")" <<<"$out" | head -n 1 | grep -cP "^progress\t[0-9a-f]{16}$")" = 1 ]'
mk; rm -f "$bt" "$bt.progress"; states working
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
spr1=$rc; spd1=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out"); spf1=$(cat "$bt.progress" 2>/dev/null)
states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
spr2=$rc; spf2=$(cat "$bt.progress" 2>/dev/null)
reset; states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
check "SP2 the three bounds exit 3, 3, 8" '[ "$spr1" = 3 ] && [ "$spr2" = 3 ] && [ $rc = 8 ]'
check "SP2 the count file is <digest> 1 after run 1 and <digest> 2 after run 2" '[ -n "$spd1" ] && [ "$spf1" = "$spd1 1" ] && [ "$spf2" = "$spd1 2" ]'
check "SP2 run 3 prints the digest, state stalled with the pane text, and removes the count file" 'hasline "progress\t%s" "$spd1" && hasline "state\tstalled\tworker-t004\t%s" "$(pane)" && grep -qxF "pane text:" <<<"$out" && [ ! -e "$bt.progress" ]'
check "SP2 run 3 made 54 agent wait calls" '[ "$(cnt "^agent\twait\t")" = 54 ]'
mk; rm -f "$bt" "$bt.progress"; states working; git init -q "$(wt)"; git -C "$(wt)" -c user.name=t -c user.email=t@t commit -q --allow-empty -m one
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
spr1=$rc; spd1=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out"); spf1=$(cat "$bt.progress" 2>/dev/null)
git -C "$(wt)" -c user.name=t -c user.email=t@t commit -q --allow-empty -m two
states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
spr2=$rc; spd2=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out"); spf2=$(cat "$bt.progress" 2>/dev/null)
check "SP3 run 1 leaves <digest> 1" '[ "$spr1" = 3 ] && [ -n "$spd1" ] && [ "$spf1" = "$spd1 1" ]'
check "SP3 one more commit: exit 3, a new progress digest, the count file is <new digest> 0" '[ "$spr2" = 3 ] && [ -n "$spd2" ] && [ "$spd2" != "$spd1" ] && [ "$spf2" = "$spd2 0" ]'
mk; rm -f "$bt" "$bt.progress"; states working; printf '%s\n' '✻ Lollygagging… (10m 29s · ↓ 12.2k tokens)' '1234 tokens' > "$tmp/pane.txt"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
spr1=$rc; spd1=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
printf '%s\n' '✽ Lollygagging… (12m 8s · ↓ 16.3k tokens)' '5678 tokens' > "$tmp/pane.txt"
states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
spr2=$rc; spd2=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
check "SP4 the same pane text with other seconds and token counts: exit 3 twice, the same progress digest" '[ "$spr1" = 3 ] && [ "$spr2" = 3 ] && [ -n "$spd1" ] && [ "$spd2" = "$spd1" ]'
check "SP4 the count file is <digest> 2 after run 2" '[ "$(cat "$bt.progress" 2>/dev/null)" = "$spd1 2" ]'
for sg in ✓ -; do
  mk; rm -f "$bt" "$bt.progress"; states working; printf '%s\n' "$sg Building docs… (3s)" > "$tmp/pane.txt"
  STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
  spr1=$rc; spd1=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
  printf '%s\n' "$sg Running unit tests… (9s)" > "$tmp/pane.txt"
  states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
  spr2=$rc; spd2=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
  check "SP17 a $sg tool line with a new text between two bounds: exit 3 twice, a new digest, the count file is <new digest> 0" '[ "$spr1" = 3 ] && [ "$spr2" = 3 ] && [ -n "$spd1" ] && [ -n "$spd2" ] && [ "$spd2" != "$spd1" ] && [ "$(cat "$bt.progress" 2>/dev/null)" = "$spd2 0" ]'
done
mk; states working; printf '%s\n' '✻ Lollygagging… (10m 29s · ↓ 12.2k tokens)' > "$tmp/pane.txt"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
spd1=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
for sg in · ✢ ✳ '*' ✶ ✻ ✽; do
  printf '%s\n' "$sg Lollygagging… (12m 8s · ↓ 16.3k tokens)" > "$tmp/pane.txt"
  states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
  spd2=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
  check "SP18 the spinner line with $sg and other counters: exit 3, the same progress digest" '[ $rc = 3 ] && [ -n "$spd1" ] && [ "$spd2" = "$spd1" ]'
done
for sg in ● ⏺; do
  printf '%s\n' "$sg Bash(npm test)" '  ⎿  Running… (12s)' > "$tmp/pane.txt"
  states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
  spd1=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
  printf '%s\n' '  Bash(npm test)' '  ⎿  Running… (57s)' > "$tmp/pane.txt"
  states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
  spd2=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
  check "SP19 a running command whose $sg blinks off: exit 3, the same progress digest" '[ $rc = 3 ] && [ -n "$spd1" ] && [ "$spd2" = "$spd1" ]'
done
for sp in SP14:untracked SP15:tracked SP16:untracked; do
  id=${sp%%:*} sp=${sp#*:}
  mk; rm -f "$bt" "$bt.progress"; states working; git init -q "$(wt)"; printf 'one\n' > "$(wt)/$sp.txt"
  [ "$sp" = untracked ] || git -C "$(wt)" add "$sp.txt"
  [ "$id" != SP16 ] || ln -s nowhere "$(wt)/a-broken"
  git -C "$(wt)" -c user.name=t -c user.email=t@t commit -q --allow-empty -m one; printf 'two\n' > "$(wt)/$sp.txt"
  STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
  spr1=$rc; spd1=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
  printf 'three\n' > "$(wt)/$sp.txt"
  states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
  spr2=$rc; spd2=$(awk -F'\t' '$1 == "progress" { print $2 }' <<<"$out")
  lb="an untracked file"; [ "$sp" = untracked ] || lb="a tracked file"; [ "$id" != SP16 ] || lb="an untracked file listed after a broken untracked symlink"
  check "$id a still pane, an edit to $lb between two bounds: exit 3 twice, a new digest, the count file is <new digest> 0" '[ "$spr1" = 3 ] && [ "$spr2" = 3 ] && [ -n "$spd1" ] && [ -n "$spd2" ] && [ "$spd2" != "$spd1" ] && [ "$(cat "$bt.progress" 2>/dev/null)" = "$spd2 0" ]'
done
mk; rm -f "$bt.progress"; sp5=1
for i in 1 2 3; do states working; STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004; [ $rc = 3 ] && ! grep -qP '^state\tstalled' <<<"$out" || sp5=0; done
check "SP5 without --beat, three bounds: exit 3 each, no stalled line, no count file" '[ "$sp5" = 1 ] && [ ! -e "$bt.progress" ]'
mk; rm -f "$bt" "$bt.progress"; sp6=1
for dl in 2000000000 1999999999; do states working; reset; ST_FAKE_NOW=2000000000 run bash "$script" wait T004 --beat "$bt" --deadline "$dl"; [ $rc = 9 ] && hasline "state\tbudget\tworker-t004\t%s" "$(pane)" && grep -qxF "pane text:" <<<"$out" && [ "$(cnt "^agent\twait\t")" = 0 ] || sp6=0; done
check "SP6 a deadline at or before the fake now: exit 9, state budget with the pane text, no agent wait call, no count file" '[ "$sp6" = 1 ] && [ ! -e "$bt.progress" ]'
mk; states working
ST_FAKE_NOW=2000000000 STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --deadline 2000000060
check "SP7 a deadline 60 s away: exit 9, state budget with the pane text, 6 agent wait calls" '[ $rc = 9 ] && hasline "state\tbudget\tworker-t004\t%s" "$(pane)" && grep -qxF "pane text:" <<<"$out" && [ "$(cnt "^agent\twait\t")" = 6 ]'
check "SP7 no progress line" '! grep -qP "^progress\t" <<<"$out"'
mk; states working; printf 'lock: waiting for test (pid 4242)\n' > "$tmp/pane.txt"
ST_FAKE_NOW=2000000000 STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --deadline 2000000060
check "SP7b a worker whose pane waits on the test lock gets no extra time: a deadline 60 s away ends with exit 9, state budget, 6 agent wait calls, and the pane text holds the lock line" '[ $rc = 9 ] && hasline "state\tbudget\tworker-t004\t%s" "$(pane)" && [ "$(cnt "^agent\twait\t")" = 6 ] && grep -qxF "lock: waiting for test (pid 4242)" <<<"$out"'
mk; states working
ST_FAKE_NOW=2000000000 STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --deadline 2000000600
check "SP8 a deadline 600 s away keeps the 540 s bound: exit 3, state working, 54 agent wait calls" '[ $rc = 3 ] && hasline "state\tworking\tworker-t004\t%s" "$(pane)" && [ "$(cnt "^agent\twait\t")" = 54 ]'
mk; states working; sp9=1
for dl in 12x '' -5 1234567890123456789; do reset; run bash "$script" wait T004 --deadline "$dl"; [ $rc = 2 ] && grep -q '^usage:' <<<"$out" && [ ! -s "$tmp/calls" ] || sp9=0; done
check "SP9 a --deadline value that is not 1 to 18 digits: exit 2, usage line, no herdr call" '[ "$sp9" = 1 ]'
mk; states working; rm -rf "$bt.progress"; printf 'keep\n' > "$tmp/sp-target"; ln -s "$tmp/sp-target" "$bt.progress"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
check "SP10 a symlink at the count path: exit 3, the link target still holds keep" '[ $rc = 3 ] && [ "$(cat "$tmp/sp-target")" = keep ]'
check "SP10 the count path is a regular file that holds <digest> 1" '[ -f "$bt.progress" ] && [ ! -L "$bt.progress" ] && grep -qxP "[0-9a-f]{16} 1" "$bt.progress"'
mk; states working; rm -rf "$bt.progress"; printf 'junk\n' > "$bt.progress"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
check "SP11 a junk count file: exit 3, the file holds <digest> 1" '[ $rc = 3 ] && grep -qxP "[0-9a-f]{16} 1" "$bt.progress"'
mk; states working; rm -rf "$bt.progress"; mkdir "$bt.progress"; printf 'x\n' > "$bt.progress/keep"
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 --beat "$bt"
check "SP12 a folder at the count path: exit 1, the cannot-write stall count line" '[ $rc = 1 ] && [ "$out" = "Cannot write the stall count file $bt.progress." ]'
rm -rf "$bt.progress"
rmk; states working
STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout rrun bash "$script" wait T004 --machine laptop
check "SP13 saved machine, the bound ends: exit 3, one progress line, the digest reads HEAD over ssh" '[ $rc = 3 ] && [ "$(grep -cP "^progress\t" <<<"$out")" = 1 ] && grep -qF "rev-parse HEAD" "$tmp/ssh"'
sentbut="Sent, but cannot write the record file $tmp/afile/rec."
mk; states done working; dialogpane > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt")
run bash "$script" answer T004 --screen "$qh" --record "$tmp/afile/rec" --keys 2
check "QD13 answer, the record file cannot be written: exit 1, the Sent-but line, key 2 was sent" '[ $rc = 1 ] && [ "$out" = "$sentbut" ] && hascall "agent\tsend-keys\tworker-t004\t2"'
mk; states idle working; unsentpane > "$tmp/pane.txt"; sentpane > "$tmp/pane.after"
run bash "$script" resend T004 --record "$tmp/afile/rec"
check "QD14 resend, the record file cannot be written: exit 1, the Sent-but line, one Enter was sent" '[ $rc = 1 ] && [ "$out" = "$sentbut" ] && [ "$(cnt "^pane\tsend-keys\t$(pane)\tenter$")" = 1 ]'
apx; mkreq "$rid" 'echo hi'
CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" pass T004 --request "$rid" --record "$tmp/afile/rec"
check "QD15 pass, the record file cannot be written: exit 1, the Sent-but line, $rid.user was written" '[ $rc = 1 ] && [ "$out" = "$sentbut" ] && [ -e "$lw/.stratum/approve/$rid.user" ]'
autoclr

rmk; states done; dialogpane > "$tmp/pane.txt"; qh=$(qhash "$tmp/pane.txt")
rrun bash "$script" wait T004 --machine laptop
check "QM1 --machine laptop, wait: exit 4, one screen line with the block hash" '[ $rc = 4 ] && [ "$(grep -c "^screen" <<<"$out")" = 1 ] && [ "$(shash)" = "$qh" ]'
rmk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
rrun bash "$script" answer T004 --machine laptop --screen "$qh" --record "$qrec" --keys 2
check "QM2 --machine laptop, answer with the hash: exit 0, key 2 sent on laptop, the record line is in the local file, no ssh names it" '[ $rc = 0 ] && rcall "agent\tsend-keys\tworker-t004\t2" && qrow answer "$(blk "$tmp/pane.txt")" "keys 2" && ! grep -qF "$qrec" "$tmp/ssh"'
rmk; states done working; dialogpane > "$tmp/pane.txt"; rm -f "$qrec"
dialogpane | sed 's/folder/dir/' > "$tmp/swap.after"; echo 1 > "$tmp/swap.at"
rrun bash "$script" answer T004 --machine laptop --screen "$qh" --record "$qrec" --keys 2
check "QM3 --machine laptop, another question: exit 1, the other-prompt line, nothing sent, no record line" '[ $rc = 1 ] && [ "$out" = "$anotherprompt" ] && [ "$(rcnt "(agent\tsend-keys|pane\tsend-(text|keys))\t")" = 0 ] && [ ! -s "$qrec" ]'
rmk; states working; rm -f "$bt" "$bt.progress" "$tmp/beatlog"; t0=$(date +%s)
STUB_BEAT="$bt" STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout rrun bash "$script" wait T004 --machine laptop --beat "$bt"
check "QM4 --machine laptop, wait --beat: exit 3, the local file is made before the first herdr call and set at each of the 54 slices, no ssh names it" '[ $rc = 3 ] && [ -f "$bt" ] && bfirst && bslice && ! grep -qF "$bt" "$tmp/ssh"'
rmk
rrun bash "$script" wait T004 --machine laptop --beat "$tmp/afile/beat"
check "QM5 --machine laptop, wait --beat, a file that cannot be written: exit 1, the cannot-write line, no herdr call, no ssh" '[ $rc = 1 ] && [ "$out" = "Cannot write the beat file $tmp/afile/beat." ] && [ ! -s "$tmp/calls" ] && [ ! -s "$tmp/ssh" ]'

ndlg() { printf '%s\n' "$rule" 'Bash command' "  $1" 'Do you want to proceed?' '❯ 1. Yes' '  2. No'; }
nsent() { cnt "^(agent\tsend-keys|pane\tsend-(text|keys))\t"; }
nnever="The dialog's action is on the never list. Nothing sent. Tell the user the workspace, the tab and the prompt."
nnorun="The never check did not run. Nothing sent. Tell the user the workspace, the tab and the prompt."
nans() { mk; states blocked; ndlg "$1" > "$tmp/pane.txt"; run bash "$script" wait T004; h=$(shash); states blocked working; }
nans 'git push origin worker-t004'
run bash "$script" answer T004 --screen "$h" --keys 1
check "ND1 push dialog, --keys 1 (the Yes): exit 1, the never-list line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$nnever" ] && [ "$(nsent)" = 0 ]'
nans 'git push origin worker-t004'
run bash "$script" answer T004 --screen "$h" --keys 2
check "ND2 push dialog, --keys 2 (the No): exit 0, key 2 sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t2"'
mk; states blocked; printf '%s\n' "$rule" 'Bash command' '  git push origin worker-t004' 'Do you want to proceed?' '❯ 1. No' '  2. Yes' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 2
check "ND2b push dialog whose Yes is option 2, --keys 2: exit 1, the never-list line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$nnever" ] && [ "$(nsent)" = 0 ]'
nans 'bash tests/test_x.sh'
run bash "$script" answer T004 --screen "$h" --keys 1
check "ND3 test command dialog, --keys 1: exit 0, key 1 sent" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
rm -rf "$tmp/.claude"; mkdir -p "$tmp/.claude/p"; cp -r "$root/scripts" "$root/hooks" "$tmp/.claude/p/"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "$STUB_T/pylog"\nexec %s "$@"\n' "$(command -v python3)" > "$tmp/bin/python3"; chmod +x "$tmp/bin/python3"; : > "$tmp/pylog"
nans "bash $tmp/.claude/p/scripts/st-lock.sh -- bash tests/test_x.sh"
run bash "$tmp/.claude/p/scripts/st-worker.sh" answer T004 --screen "$h" --keys 1
check "ND4 a plugin copy under .claude, dialog of its own st-lock.sh path run, --keys 1: the never check ran (--never), exit 0, key 1 sent" '[ $rc = 0 ] && grep -q -- "st-approve.py --never" "$tmp/pylog" && hascall "agent\tsend-keys\tworker-t004\t1"'
rm -f "$tmp/bin/python3"; rm -rf "$tmp/.claude"
rm -rf "$tmp/rcopy"; mkdir -p "$tmp/rcopy"; cp -r "$root/scripts" "$root/hooks" "$tmp/rcopy/"
printf 'raise RuntimeError("stub")\n' > "$tmp/rcopy/hooks/st-approve.py"
nans 'bash tests/test_x.sh'
run bash "$tmp/rcopy/scripts/st-worker.sh" answer T004 --screen "$h" --keys 1
check "ND5 st-approve.py --never raises, test command dialog, --keys 1: exit 1, the never-check-did-not-run line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$nnorun" ] && [ "$(nsent)" = 0 ]'
rm -f "$tmp/rcopy/hooks/st-approve.py"
nans 'bash tests/test_x.sh'
run bash "$tmp/rcopy/scripts/st-worker.sh" answer T004 --screen "$h" --keys 1
check "ND5b st-approve.py missing, test command dialog, --keys 1: exit 1, the never-check-did-not-run line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$nnorun" ] && [ "$(nsent)" = 0 ]'
rm -rf "$tmp/rcopy"
mk; states blocked; { printf '%s\n' "$rule" 'Bash command' '  git push origin worker-t004 \'; seq -f '    --opt%g \' 17; printf '%s\n' '    --verbose' 'Do you want to proceed?' '❯ 1. Yes' '  2. No'; } > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 1
check "ND6 a 24-line push dialog (the push is more than 15 lines above the end), --keys 1: exit 1, the never-list line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$nnever" ] && [ "$(nsent)" = 0 ]'
mk; states blocked; { printf '%s\n' '● Bash(git push origin main)'; ndlg 'bash tests/test_x.sh'; } > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 1
check "ND7 a test command dialog with a git push line above its rule line, --keys 1: exit 0, key 1 sent (the never check reads the dialog block only)" '[ $rc = 0 ] && hascall "agent\tsend-keys\tworker-t004\t1"'
nans $'cd /a/long/path/that/fills/the/dialog/line/up/to/its/right/edge && git\n  push origin worker-t004'
run bash "$script" answer T004 --screen "$h" --keys 1
check "ND8 a push split after git over two dialog lines, --keys 1: exit 1, the never-list line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$nnever" ] && [ "$(nsent)" = 0 ]'
nans $'git \\\n  push origin worker-t004'
run bash "$script" answer T004 --screen "$h" --keys 1
check "ND9 git and a backslash at the line end, push origin worker-t004 on the next dialog line, --keys 1: exit 1, the never-list line, nothing sent" '[ $rc = 1 ] && [ "$out" = "$nnever" ] && [ "$(nsent)" = 0 ]'
mk; states blocked; printf '%s\n' "$rule" ' Bash command' '' '   cat /home/u/Desktop/stratum-t004/specs/022-worker-monitors/contracts/../../.en' '   v.local' '   Show the local settings' '' ' Do you want to proceed?' ' ❯ 1. Yes' '   2. No' > "$tmp/pane.txt"
run bash "$script" wait T004; h=$(shash); states blocked working
run bash "$script" answer T004 --screen "$h" --keys 1
check "ND10 a .env path broken inside the token over two dialog lines (.en, then v.local), --keys 1: exit 1, the never-list line, nothing sent" '[ -n "$h" ] && [ $rc = 1 ] && [ "$out" = "$nnever" ] && [ "$(nsent)" = 0 ]'

sla="$tmp/slbeat"; mkdir -p "$sla"; slu=$'usage: st-worker.sh'
slone() { awk -F'\t' -v f="$1" '$1 == "stale" && $2 == f && $3 ~ /^[0-9]+$/ && $3 >= 86400 && $3 <= 86460 { ok = 1 } END { exit !ok }' <<<"$out" && [ "$(grep -c . <<<"$out")" = 1 ]; }
fresh; : > "$sla/fresh"
NOENV=1 run bash "$script" stale "$sla/fresh"
check "SL1 stale, a fresh beat file: exit 0, no output, no herdr call, no HERDR_ENV" '[ $rc = 0 ] && [ -z "$out" ] && [ ! -s "$tmp/calls" ]'
fresh; : > "$sla/old"; touch -d "@$(($(date +%s) - 86400))" "$sla/old"
NOENV=1 run bash "$script" stale "$sla/old"
check "SL2 stale, a beat file aged 1 day: exit 4, one line stale, the file, the age in s (about 86400), no herdr call" '[ $rc = 4 ] && slone "$sla/old" && [ ! -s "$tmp/calls" ]'
fresh; rm -f "$sla/none"
NOENV=1 run bash "$script" stale "$sla/none"
check "SL3 stale, a missing beat file: exit 4, the line stale, the file, -, no herdr call" '[ $rc = 4 ] && [ "$out" = "$(printf "stale\t%s\t-" "$sla/none")" ] && [ ! -s "$tmp/calls" ]'
fresh
NOENV=1 run bash "$script" stale "$sla/fresh" "$sla/old"
check "SL4 stale, one fresh and one aged file: exit 4, only the aged one printed" '[ $rc = 4 ] && slone "$sla/old" && ! grep -qF "$sla/fresh" <<<"$out" && [ ! -s "$tmp/calls" ]'
fresh
NOENV=1 run bash "$script" stale
check "SL5 stale with no argument: exit 2, the usage line naming stale <beat file>..., no herdr call" '[ $rc = 2 ] && [[ $out == "$slu"* ]] && [[ $out == *"stale <beat file>..."* ]] && [ ! -s "$tmp/calls" ]'
fresh; : > "$sla/s655"; touch -d "@$(($(date +%s) - 655))" "$sla/s655"; : > "$sla/s665"; touch -d "@$(($(date +%s) - 665))" "$sla/s665"
NOENV=1 run bash "$script" stale "$sla/s655" "$sla/s665"
check "SL6 stale, the bound is 660 s and an age must be more than it: a beat file aged 655 s is not printed, one aged 665 s is" '[ $rc = 4 ] && [ "$(grep -c . <<<"$out")" = 1 ] && awk -F"\t" -v f="$sla/s665" "\$1 == \"stale\" && \$2 == f && \$3 >= 665 && \$3 <= 669 { ok = 1 } END { exit !ok }" <<<"$out"'
rm -rf "$sla"

sed -E '/must name branch/d' "$script" > "$tmp/NC20.sh" 2>/dev/null
check "NC20 sed deletes exactly one line" '[ "$(diff "$script" "$tmp/NC20.sh" | grep -c "^<")" = 1 ]'
nc NC20 nm15
sed -E '/>[[:space:]]*"\$WT\/\.stratum\/worker"/d' "$script" > "$tmp/NC21.sh" 2>/dev/null
check "NC21 sed deletes exactly one line" '[ "$(diff "$script" "$tmp/NC21.sh" | grep -c "^<")" = 1 ]'
nc NC21 mk1

lw="$tmp/repo-t004"
autoclr
rm -f "$repo/.stratum/git-guard.json"
adoptjq() { local f=$1; shift; jq -c "$@" "$tmp/$f" > "$tmp/$f.new" && mv "$tmp/$f.new" "$tmp/$f"; }
adoptset() {
  local d=${1:-$tmp/repo-t004}
  fresh; : > "$tmp/ssh"; mkdir -p "$d/.stratum"
  jq -nc --arg d "$d" '{result:{type:"workspace_created",workspace:{workspace_id:"wA"},tab:{tab_id:"wA:t1",workspace_id:"wA",label:"1"},root_pane:{pane_id:"wA:p1",cwd:$d}}}' > "$tmp/tc.json"
  adoptjq ws.json '. + [{workspace_id:"wA",label:"hand"}]'
  addtab "wA:t1" 1 wA
  adoptjq panes.json --arg d "$d" '. + [{pane_id:"wA:p1",tab_id:"wA:t1",workspace_id:"wA",cwd:$d}]'
  adoptjq agents.json '. + [{agent:"claude",name:null,pane_id:"wA:p1",tab_id:"wA:t1",workspace_id:"wA",agent_status:"idle"}]'
  adoptjq wt.json --arg d "$d" --arg r "${MAINP:-$repo}" 'map(if .is_linked_worktree == false then .path = $r else . end) + [{path:$d,branch:"repo-t004",is_linked_worktree:true}]'
}
arun() { run bash "$script" adopt T004 --pane wA:p1 --roster "$roster" "$@"; }
nowrite() { [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/approve" ]; }
adoptrej() { local c=$2 m=$3; check "$1" '[ $rc = "$c" ] && [ "$out" = "$m" ] && [ ! -s "$tmp/calls" ] && nowrite'; }
adoptfail() { local c=$2 m=$3; check "$1" '[ $rc = "$c" ] && [ "$out" = "$m" ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && nowrite'; }
adoptusage() { check "$1" '[ $rc = 2 ] && grep -qF "adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file> --test <cmd>]" <<<"$out" && [ ! -s "$tmp/calls" ]'; }

adoptset; arun
check "ADP1 exit 0" '[ $rc = 0 ]'
check "ADP2 worker line, exactly" '[ $rc = 0 ] && [ "$out" = "$(printf "worker\tworker-t004\tlocal\twA:t1\twA:p1\trepo-t004\t%s" "$tmp/repo-t004")" ]'
check "ADP3 renames the agent and the tab to worker-t004" '[ $rc = 0 ] && hascall "agent\trename\twA:p1\tworker-t004" && hascall "tab\trename\twA:t1\tworker-t004"'
check "ADP4 agents.json and tabs.json hold the new names" '[ $rc = 0 ] && jq -e "any(.[]; .pane_id == \"wA:p1\" and .name == \"worker-t004\")" "$tmp/agents.json" >/dev/null && jq -e "any(.[]; .tab_id == \"wA:t1\" and .label == \"worker-t004\")" "$tmp/tabs.json" >/dev/null'
check "ADP5 marker is t004 and the guard file is exactly commit auto and the row branch" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/worker")" = t004 ] && [ "$(jq -S -c . "$lw/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"repo-t004\"}")" ]'
check "ADP6 no approve folder and no brief.md" '[ $rc = 0 ] && [ ! -e "$lw/.stratum/approve" ] && [ ! -e "$lw/brief.md" ]'
check "ADP7 no agent start, prompt, key, text, split, run, workspace, tab or close call" '[ $rc = 0 ] && ! grep -qP "^(agent\t(start|prompt|send-keys)|pane\t(send-keys|send-text|split|run)|workspace\t(create|close)|tab\t(create|close))(\t|\$)" "$tmp/calls" && never 0 0'

adoptset; arun; states idle; printf 'RESULT FILE %s\n' "$(rnd)" > "$lw/result.md"
run bash "$script" wait T004
check "ADP8 wait after adopt: exit 0, state finished" '[ $rc = 0 ] && hasline "state\tfinished\tworker-t004\t%s" "$(pane)"'
run bash "$script" result T004
check "ADP9 result after adopt prints the result file" '[ $rc = 0 ] && hasline "result\tworker-t004\t%s/result.md" "$(wt)" && grep -qxF "RESULT FILE $(rnd)" <<<"$out"'
run bash "$script" close T004
check "ADP10 close after adopt: exit 0, closed line, the three worker files gone" '[ $rc = 0 ] && hasline "closed\tworker-t004" && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/approve" ]'

adoptset; arun; states done working; dialogpane > "$tmp/pane.txt"
run bash "$script" answer T004 --keys 2
check "ADP11 answer after adopt: exit 0, the marker holds t004, key 2 sent to worker-t004" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/worker")" = t004 ] && hascall "agent\tsend-keys\tworker-t004\t2"'

sp="$tmp/sp t004 \$(touch pwned)"
rm -rf "$sp"; rm -f "$repo/pwned" "$tmp/pwned"
adoptset "$sp"; arun
check "ADP12 quoted folder: exit 0, the worker line with the folder, the worker files in it" '[ $rc = 0 ] && [ "$out" = "$(printf "worker\tworker-t004\tlocal\twA:t1\twA:p1\trepo-t004\t%s" "$sp")" ] && [ -e "$sp/.stratum/worker" ] && [ -e "$sp/.stratum/git-guard.json" ]'
check "ADP13 quoted folder: no pwned file in the main checkout, in the folder or in tmp" '[ $rc = 0 ] && [ ! -e "$repo/pwned" ] && [ ! -e "$sp/pwned" ] && [ ! -e "$tmp/pwned" ]'
rm -rf "$sp"

adoptset; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd"
check "ADP14 --autonomous: exit 0, owns is src/a.py, session is this session id" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/owns")" = src/a.py ] && [ "$(cat "$lw/.stratum/approve/session")" = "$sid" ]'
check "TW4 adopt --autonomous: the store holds the test command" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/test")" = "$testcmd" ]'
check "ADP15 --autonomous: the guard file has no push key" '[ $rc = 0 ] && jq -e "has(\"push\") | not" "$lw/.stratum/git-guard.json" >/dev/null'
check "PU5 adopt --autonomous: the guard file has no url key" '[ $rc = 0 ] && jq -e "has(\"url\") | not" "$lw/.stratum/git-guard.json" >/dev/null'
mkreq "$rid" 'echo hi'
apv <<'ST_INPUT_END'
Bash: {"command":"echo hi"}
ST_INPUT_END
check "ADP16 --autonomous: the request is approved and the .ok file is written" '[ $rc = 0 ] && hasline "approved\tworker-t004\t%s" "$rid" && [ -e "$lw/.stratum/approve/$rid.ok" ]'
autoclr

adoptset; autoclr
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd"
adoptrej "ADP17 mode off: exit 1, the off line, no herdr call, no worker file" 1 "Autonomous build mode is off for this session."

adoptset; mkdir -p "$lw/.stratum/approve"; printf '%s\n' "$sid" > "$lw/.stratum/approve/session"; printf 'src/a.py\n' > "$lw/.stratum/approve/owns"
arun
check "ADP18 old approve folder without --autonomous: exit 0, the folder is gone, the worker files are there" '[ $rc = 0 ] && [ ! -e "$lw/.stratum/approve" ] && [ -e "$lw/.stratum/worker" ]'

adoptset; adoptjq agents.json 'map(.name = "my-session")'; arun
check "ADP19 hand-started name my-session: exit 0, the agent is renamed to worker-t004" '[ $rc = 0 ] && hascall "agent\trename\twA:p1\tworker-t004" && jq -e "any(.[]; .pane_id == \"wA:p1\" and .name == \"worker-t004\")" "$tmp/agents.json" >/dev/null'

git -C "$repo" worktree add -q "$tmp/repo-w9" -b worker-t9
git -C "$repo" worktree add -q "$tmp/repo-m9" -b repo-m9; mkdir -p "$tmp/repo-m9/.stratum"; printf 'm9\n' > "$tmp/repo-m9/.stratum/worker"
for d in "$tmp/repo-w9" "$tmp/repo-m9"; do
  adoptset; RUNDIR="$d" arun
  adoptrej "ADP20 A1 run from $d: exit 1, the worker-checkout line, no herdr call" 1 "Run this from the orchestrator's checkout, not a worker worktree."
done
git -C "$repo" worktree remove --force "$tmp/repo-w9"; git -C "$repo" branch -q -D worker-t9
git -C "$repo" worktree remove --force "$tmp/repo-m9"; git -C "$repo" branch -q -D repo-m9

adoptset; autoset "$sid"; rm -f "$tmp/none.md"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$tmp/none.md" --test "$testcmd"
adoptrej "ADP21 A3 task file missing: exit 1, the task line, no herdr call" 1 "Task file not found or empty: $tmp/none.md"
adoptset; autoset "$sid"; : > "$tmp/empty.md"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$tmp/empty.md" --test "$testcmd"
adoptrej "ADP22 A3 task file empty: exit 1, the task line, no herdr call" 1 "Task file not found or empty: $tmp/empty.md"

printf 'worker-t005\tlocal\tworker-t005\tT005\n' > "$tmp/roster-no4"
adoptset; run bash "$script" adopt T004 --pane wA:p1 --roster "$tmp/roster-no4"
adoptrej "ADP23 A4 no row for worker-t004: exit 1, the roster line, no herdr call" 1 "Roster has no line for worker-t004."
printf 'worker-t004\tlocal\trepo-t004\n' > "$tmp/roster-bad4"
adoptset; run bash "$script" adopt T004 --pane wA:p1 --roster "$tmp/roster-bad4"
adoptrej "ADP24 A4 bad row: exit 1, the roster line, no herdr call" 1 "Roster line 1 must be: name, machine, branch, task, split by TAB."

adoptset; HENV=0 run bash "$script" adopt T004 --pane wA:p1 --roster "$roster"
adoptrej "ADP25 A6 not in a herdr pane: exit 1, the line, no herdr call" 1 "Not inside a herdr pane. Run it from a herdr pane, or name a --machine."

adoptset; run bash "$script" adopt T004 --pane w1P:p1 --roster "$roster"
adoptrej "ADP26 A7 the session's own pane: exit 1, the line, no herdr call" 1 "Pane w1P:p1 is this session's own pane. Adopt refused."

printf 'TASK BODY\nOwns: `../x`.\n' > "$tmp/task-dotdot.md"
adoptset; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$tmp/task-dotdot.md" --test "$testcmd"
adoptrej "ADP27 A8 Owns path ../x: exit 1, the chkowns line, no herdr call" 1 "Owns path ../x must be repo-relative, with no glob."
printf 'TASK BODY\nOwns: `.husky/h`.\n' > "$tmp/task-husky.md"
adoptset; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$tmp/task-husky.md" --test "$testcmd"
adoptrej "ADP99 A8 Owns path .husky/h: exit 1, the protected line, no herdr call" 1 "Owns path .husky/h names a protected folder."
printf 'TASK BODY\nOwns: `lnk/a.py`.\n' > "$tmp/task-link.md"
adoptset; autoset "$sid"; ln -s "$tmp" "$lw/lnk"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$tmp/task-link.md" --test "$testcmd"
adoptfail "ADP100 A8 Owns path lnk/a.py under a symlink folder: exit 1, the symlink line, no rename" 1 "Owns path lnk/a.py: a parent folder is a symlink."
rm -rf "$sp"; rm -f "$repo/pwned" "$tmp/pwned"
adoptset "$sp"; autoset "$sid"; mkdir "$sp/lnk"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$tmp/task-link.md" --test "$testcmd"
check "ADP100c A8 Owns path lnk/a.py under a real folder of a quoted worktree: exit 0, owns is lnk/a.py, no pwned file" '[ $rc = 0 ] && [ "$(cat "$sp/.stratum/approve/owns")" = lnk/a.py ] && [ ! -e "$repo/pwned" ] && [ ! -e "$sp/pwned" ] && [ ! -e "$tmp/pwned" ]'
rm -rf "$sp"

adoptset; adoptjq agents.json 'map(select(.pane_id != "wA:p1"))'; arun
adoptfail "ADP28 A9 no agent on the pane: exit 1, the no-agent line, no rename" 1 "Pane wA:p1 has no Claude agent. Adopt refused."
adoptset; adoptjq agents.json 'map(.agent = "codex")'; arun
adoptfail "ADP29 A9 agent kind codex: exit 1, the no-agent line, no rename" 1 "Pane wA:p1 has no Claude agent. Adopt refused."

adoptset; adoptjq agents.json 'map(.name = "worker-t005")'; arun
adoptfail "ADP30 A10 agent named worker-t005: exit 1, the belongs line, no rename" 1 "Pane wA:p1 belongs to worker-t005. Adopt refused."
adoptset; adoptjq tabs.json 'map(if .tab_id == "wA:t1" then .label = "worker-t005" else . end)'; arun
adoptfail "ADP31 A10 tab labelled worker-t005: exit 1, the belongs line, no rename" 1 "Pane wA:p1 belongs to worker-t005. Adopt refused."

adoptset; adoptjq agents.json '. + [{agent:"claude",name:"worker-t004",pane_id:"wB:p1",tab_id:"wB:t1",workspace_id:"wB",agent_status:"idle"}]'; arun
adoptfail "ADP32 A11 another agent named worker-t004: exit 1, the named line, no rename" 1 "Another agent or tab is named worker-t004. Adopt refused."
adoptset; addtab "wB:t1" worker-t004 wB; arun
adoptfail "ADP33 A11 another tab labelled worker-t004: exit 1, the named line, no rename" 1 "Another agent or tab is named worker-t004. Adopt refused."

adoptset; adoptjq panes.json --arg d "$tmp/repo-t004" '[{pane_id:"wA:p0",tab_id:"wA:t1",workspace_id:"wA",cwd:$d}] + .'; arun
adoptfail "ADP34 A12 wA:p0 is first in the tab: exit 1, the first-pane line, no rename" 1 "Pane wA:p1 is not the first pane of its tab. Adopt refused."

adoptset; adoptjq wt.json --arg d "$tmp/repo-t004" 'map(if .path == $d then .is_linked_worktree = false else . end)'; arun
adoptfail "ADP35 A13 the folder entry is not a linked worktree: exit 1, the root line, no rename" 1 "Pane wA:p1 is not at the root of a linked worktree on branch repo-t004. Adopt refused."
adoptset; adoptjq wt.json --arg d "$tmp/repo-t004" 'map(if .path == $d then .branch = "repo-other" else . end)'; arun
adoptfail "ADP36 A13 the worktree is on branch repo-other: exit 1, the root line, no rename" 1 "Pane wA:p1 is not at the root of a linked worktree on branch repo-t004. Adopt refused."
adoptset; adoptjq panes.json --arg d "$tmp/repo-t004/src" 'map(.cwd = $d)'; adoptjq tc.json --arg d "$tmp/repo-t004/src" '.result.root_pane.cwd = $d'; arun
adoptfail "ADP37 A13 the pane is in a subfolder: exit 1, the root line, no rename" 1 "Pane wA:p1 is not at the root of a linked worktree on branch repo-t004. Adopt refused."

printf 'KEEP\n' > "$tmp/symf"; mkdir -p "$tmp/symd"; printf 'keep\n' > "$tmp/symd/keep"
adoptset; rm -rf "$lw/.stratum"; ln -s "$tmp/symd" "$lw/.stratum"; arun
check "ADP38 A14 .stratum is a symlink: exit 1, the symlink line, the target unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum is a symlink. Adopt refused." ] && [ "$(ls -A "$tmp/symd")" = keep ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ]'
adoptset; ln -s "$tmp/symf" "$lw/.stratum/worker"; arun
check "ADP39 A14 .stratum/worker is a symlink: exit 1, the symlink line, the target unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/worker is a symlink. Adopt refused." ] && [ "$(cat "$tmp/symf")" = KEEP ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/approve" ]'
adoptset; ln -s "$tmp/symf" "$lw/.stratum/git-guard.json"; arun
check "ADP40 A14 .stratum/git-guard.json is a symlink: exit 1, the symlink line, the target unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/git-guard.json is a symlink. Adopt refused." ] && [ "$(cat "$tmp/symf")" = KEEP ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/approve" ]'
adoptset; autoset "$sid"; ln -s "$tmp/symd" "$lw/.stratum/approve"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd"
check "ADP41 A14 .stratum/approve is a symlink with --autonomous: exit 1, the symlink line, the target unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/approve is a symlink. Adopt refused." ] && [ "$(ls -A "$tmp/symd")" = keep ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ]'
adoptset; autoset "$sid"; mkdir -p "$lw/.stratum/approve"; ln -s "$tmp/symf" "$lw/.stratum/approve/owns"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd"
check "ADP42 A14 .stratum/approve/owns is a symlink with --autonomous: exit 1, the symlink line, the target unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/approve/owns is a symlink. Adopt refused." ] && [ "$(cat "$tmp/symf")" = KEEP ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ "$(ls -A "$lw/.stratum/approve")" = owns ]'
adoptset; autoset "$sid"; mkdir -p "$lw/.stratum/approve"; ln -s "$tmp/symf" "$lw/.stratum/approve/session"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd"
check "ADP43 A14 .stratum/approve/session is a symlink with --autonomous: exit 1, the symlink line, the target unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/approve/session is a symlink. Adopt refused." ] && [ "$(cat "$tmp/symf")" = KEEP ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ "$(ls -A "$lw/.stratum/approve")" = session ]'

adoptset; printf 't005\n' > "$lw/.stratum/worker"; arun
check "ADP44 A15 the marker holds t005: exit 1, the belongs line, the marker unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw belongs to worker-t005. Adopt refused." ] && [ "$(cat "$lw/.stratum/worker")" = t005 ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/approve" ]'

adoptset; printf '{"commit":"auto","branch":"other"}\n' > "$lw/.stratum/git-guard.json"; arun
check "ADP45 A16 the guard file is for branch other: exit 1, the branch line, the file unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/git-guard.json is for branch other. Adopt refused." ] && [ "$(jq -r .branch "$lw/.stratum/git-guard.json")" = other ] && [ "$(cat "$lw/.stratum/git-guard.json")" = "{\"commit\":\"auto\",\"branch\":\"other\"}" ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/approve" ]'

printf '{\n' > "$repo/.stratum/git-guard.json"
adoptset; arun
rm -f "$repo/.stratum/git-guard.json"
check "ADP46 A17 the main guard file is not JSON: exit 1, the stopped line, no worker file, no rename" '[ $rc = 1 ] && [ "$out" = "stopped: cannot read $repo/.stratum/git-guard.json" ] && nowrite && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ]'

adoptset; adoptjq panes.json --arg d "$tmp/repo-t004" '. + [{pane_id:"w1P:p1",tab_id:"wA:t1",workspace_id:"wA",cwd:$d}]'; arun
adoptfail "ADP47 A18 this session's pane is in the tab: exit 1, the tab line, no rename" 1 "Pane wA:p1 is in the tab of this session's own pane. Adopt refused."

m19="Pane wA:p1 is in this session's own folder. Adopt refused."
adoptset "$repo"; arun
check "ADP48 A19 the pane is in this session's folder: exit 1, the folder line, no rename, no worker file in the main checkout" '[ $rc = 1 ] && [ "$out" = "$m19" ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$repo/.stratum/worker" ] && [ ! -e "$repo/.stratum/git-guard.json" ] && [ ! -e "$repo/.stratum/approve" ]'

printf 'worker-t004\tlocal\tmaster\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$tmp/roster-master"
adoptset; run bash "$script" adopt T004 --pane wA:p1 --roster "$tmp/roster-master"
adoptfail "ADP49 A20 the row branch is master: exit 1, the default-branch line, no rename" 1 "Branch master is a default branch. Adopt refused."
adoptset; adoptjq wt.json 'map(if .is_linked_worktree == false then .branch = "repo-t004" else . end)'; arun
adoptfail "ADP50 A20 the main checkout is on the row branch: exit 1, the default-branch line, no rename" 1 "Branch repo-t004 is a default branch. Adopt refused."

adoptset; adoptjq wt.json --arg o "$tmp/other" 'map(if .is_linked_worktree == false then .path = $o else . end)'; arun
adoptfail "ADP51 A21 the main checkout path is not MAIN: exit 1, the not-a-worktree line, no rename" 1 "$tmp/repo-t004 is not a worktree of $repo. Adopt refused."

adoptset; adoptjq tc.json '.result.root_pane.pane_id = "wA:p9"'; arun
check "ADP52 D185 the lookups miss: exit 1, the undo line" '[ $rc = 1 ] && grep -qxF "Adopt undone: the lookups did not find pane wA:p1 in $tmp/repo-t004." <<<"$out"'
check "ADP53 D185 undo: the worker files are gone" '[ $rc = 1 ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/approve" ]'
check "ADP54 D185 undo: the agent is renamed to worker-t004 and then cleared" '[ $rc = 1 ] && [ "$(grep -P "^agent\trename\twA:p1\t" "$tmp/calls" | sed -n "1p;\$p")" = "$(printf "agent\trename\twA:p1\tworker-t004\nagent\trename\twA:p1\t--clear")" ]'
check "ADP55 D185 undo: the tab is renamed to worker-t004 and then back to 1" '[ $rc = 1 ] && [ "$(grep -P "^tab\trename\twA:t1\t" "$tmp/calls" | sed -n "1p;\$p")" = "$(printf "tab\trename\twA:t1\tworker-t004\ntab\trename\twA:t1\t1")" ]'
check "ADP56 D185 undo: agents.json name is null and tabs.json label is 1" '[ $rc = 1 ] && jq -e "any(.[]; .pane_id == \"wA:p1\" and .name == null)" "$tmp/agents.json" >/dev/null && jq -e "any(.[]; .tab_id == \"wA:t1\" and .label == \"1\")" "$tmp/tabs.json" >/dev/null'

adoptset; STUB_FAIL="tab rename" arun
check "ADP57 tab rename fails: exit 1, a line that starts with Adopt undone:, no worker file, agent name back to null" '[ $rc = 1 ] && grep -q "^Adopt undone: " <<<"$out" && [ ! -e "$lw/.stratum/worker" ] && jq -e "any(.[]; .pane_id == \"wA:p1\" and .name == null)" "$tmp/agents.json" >/dev/null'

adoptset; run bash "$script" adopt T004 --pane -x --roster "$roster"
adoptusage "ADP58 usage: --pane -x: exit 2, the usage line with the adopt form, no herdr call"
adoptset; run bash "$script" adopt T004 --pane 'wA;x' --roster "$roster"
adoptusage "ADP59 usage: a pane id with a semicolon: exit 2, the usage line, no herdr call"
adoptset; run bash "$script" adopt T004 --roster "$roster"
adoptusage "ADP60 usage: no --pane: exit 2, the usage line, no herdr call"
adoptset; run bash "$script" adopt T004 --pane wA:p1
adoptusage "ADP61 usage: no --roster: exit 2, the usage line, no herdr call"
adoptset; CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous
adoptusage "ADP62 usage: --autonomous with no --task: exit 2, the usage line, no herdr call"
adoptset; arun --task "$task"
adoptusage "ADP63 usage: --task with no --autonomous: exit 2, the usage line, no herdr call"
adoptset; arun --lane x
adoptusage "ADP64 usage: --lane x: exit 2, the usage line, no herdr call"
adoptset; arun --test x
adoptusage "ADP65 usage: --test x: exit 2, the usage line, no herdr call"
adoptset; CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task"
adoptusage "TW5 usage: --autonomous --task with no --test: exit 2, the usage line, no herdr call"
adoptset; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test $'a\nb'
adoptrej "TW6 adopt --autonomous with a two-line --test: exit 1, the one-line message, no herdr call, no worker file" 1 "Test command must be one line with no ( or )."
autoclr

vroster4="$tmp/vroster4"; vroster5="$tmp/vroster5"
printf 'worker-t004\tlaptop\trepo-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$vroster4"
printf 'worker-t004\tlaptop\trepo-t004\tT004\t%s\nworker-t005\tlocal\tworker-t005\tT005\n' "$rrepo" > "$vroster5"
rfresh; xsetup; MAINP='~/proj' adoptset
STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster4" --machine laptop
check "ADP66 saved machine: exit 0, the worker line with laptop, every herdr call has --machine laptop, the worker files are in the folder" '[ $rc = 0 ] && [ "$out" = "$(printf "worker\tworker-t004\tlaptop\twA:t1\twA:p1\trepo-t004\t%s" "$tmp/repo-t004")" ] && mach && [ "$(cat "$lw/.stratum/worker")" = t004 ] && [ "$(jq -S -c . "$lw/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"repo-t004\"}")" ]'
rfresh; xsetup; autoset "$sid"; MAINP=$rrepo adoptset
CLAUDE_CODE_SESSION_ID="$sid" STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster5" --machine laptop --autonomous --task "$task" --test "$testcmd"
check "ADP67 saved machine --autonomous: exit 0, every herdr call has --machine laptop, the autonomous entry is on the main checkout, the approve session is the id" '[ $rc = 0 ] && mach && [ -e "$rrepo/.stratum/autonomous/$sid" ] && [ "$(cat "$lw/.stratum/approve/session")" = "$sid" ] && [ "$(cat "$lw/.stratum/worker")" = t004 ]'
check "TW4 saved machine --autonomous adopt: the store holds the test command" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/test")" = "$testcmd" ]'
rfresh; xsetup; autoset "$sid"; MAINP=$tmp/other adoptset
CLAUDE_CODE_SESSION_ID="$sid" STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster5" --machine laptop --autonomous --task "$task" --test "$testcmd"
check "ADP68 saved machine A21: exit 1, the not-a-worktree line for the row repo path, no worker file, no autonomous entry, no rename" '[ $rc = 1 ] && [ "$out" = "$tmp/repo-t004 is not a worktree of $rrepo. Adopt refused." ] && nowrite && [ ! -e "$rrepo/.stratum/autonomous/$sid" ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ]'
rfresh; xsetup; autoset "$sid"; adoptset
CLAUDE_CODE_SESSION_ID="$sid" rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster4" --machine laptop --autonomous --task "$task" --test "$testcmd"
adoptrej "ADP69 A5 saved machine --autonomous with a four-field row: exit 1, the fifth-field line, no herdr call" 1 "Roster row for worker-t004 needs the repo path as a fifth field."
rfresh; xsetup; autoset "$sid"; MAINP=$rrepo adoptset; ln -s "$tmp" "$lw/lnk"
CLAUDE_CODE_SESSION_ID="$sid" STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster5" --machine laptop --autonomous --task "$tmp/task-link.md" --test "$testcmd"
check "ADP100r saved machine A8 Owns path lnk/a.py under a symlink folder of the worktree: exit 1, the symlink line, every herdr call has --machine laptop, no rename" '[ $rc = 1 ] && [ "$out" = "Owns path lnk/a.py: a parent folder is a symlink." ] && mach && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && nowrite'

adoptset
adoptjq panes.json --arg d "$tmp/repo-t004" '. + [{pane_id:"wA:p2",tab_id:"wA:t1",workspace_id:"wA",cwd:$d}]'
adoptjq agents.json '. + [{agent:"claude",name:"my-other",pane_id:"wA:p2",tab_id:"wA:t1",workspace_id:"wA",agent_status:"working"}]'
arun
adoptfail "ADP70 A22 another agent in the same tab: exit 1, the shared-tab line, no rename, no worker file" 1 "Pane wA:p1 shares its tab with another agent. Adopt refused."

adoptset; run HERDR_PANE_ID= bash "$script" adopt T004 --pane wA:p1 --roster "$roster"
adoptrej "ADP71 A23 HERDR_PANE_ID is empty on this machine: exit 1, the line, no herdr call, no worker file" 1 "HERDR_PANE_ID is empty, so this session's own pane is not known. Adopt refused."

adoptset; run CLAUDE_PROJECT_DIR="$lw/sub" bash "$script" adopt T004 --pane wA:p1 --roster "$roster"
adoptfail "ADP72 A24 the pane folder holds this session's project folder: exit 1, the holds line, no rename, no worker file" 1 "Pane wA:p1 holds this session's folder. Adopt refused."

printf 'worker-t004\tlaptop\trepo-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$tmp/roster-lap"
adoptset; run bash "$script" adopt T004 --pane wA:p1 --roster "$tmp/roster-lap"
adoptrej "ADP73 A25 the row names machine laptop, adopt runs here: exit 1, the machine line, no herdr call, no worker file" 1 "Roster row for worker-t004 names machine laptop."

printf 'KEEP\n' > "$tmp/symf"
rfresh; xsetup; MAINP='~/proj' adoptset
mv "$tmp/bin/ssh" "$tmp/bin/ssh.real"
cat > "$tmp/bin/ssh" <<EOS
#!/usr/bin/env bash
[[ "\$*" != *"git-guard.json ] || cat"* ]] || ln -sf "$tmp/symf" "$lw/.stratum/worker"
exec "$tmp/bin/ssh.real" "\$@"
EOS
chmod +x "$tmp/bin/ssh"
STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster4" --machine laptop
mv "$tmp/bin/ssh.real" "$tmp/bin/ssh"
check "ADP74 a link at .stratum/worker appears after the first check: exit 1, the symlink line, the target unchanged, no guard file, no approve folder, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/worker is a symlink. Adopt refused." ] && [ "$(cat "$tmp/symf")" = KEEP ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/approve" ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ]'

adoptset
mv "$tmp/bin/herdr" "$tmp/bin/herdr.real"
cat > "$tmp/bin/herdr" <<EOS
#!/usr/bin/env bash
if [ "\$1 \$2" = "tab rename" ] && [ "\$4" = worker-t004 ]; then chmod a-w "$lw/.stratum"; echo 'tab rename failed' >&2; exit 1; fi
exec "$tmp/bin/herdr.real" "\$@"
EOS
chmod +x "$tmp/bin/herdr"
arun
chmod u+w "$lw/.stratum"
mv "$tmp/bin/herdr.real" "$tmp/bin/herdr"
check "ADP75 undo cannot remove the worker files: exit 1, the not-undone line that names what is left, the agent name back to null" '[ $rc = 1 ] && [ "$out" = "Adopt not undone: tab rename failed. Left: the worker files in $lw. Run adopt again or remove them." ] && [ -e "$lw/.stratum/worker" ] && jq -e "any(.[]; .pane_id == \"wA:p1\" and .name == null)" "$tmp/agents.json" >/dev/null'

adoptset; mkdir -p "$tmp/norepo"; RUNDIR="$tmp/norepo" run GIT_CEILING_DIRECTORIES="$tmp" bash "$script" adopt T004 --pane wA:p1 --roster "$roster"
adoptrej "ADP76 A26 adopt runs outside a git repo: exit 1, the git-repo line, no herdr call, no worker file" 1 "Run adopt inside a git repo."

adoptkeep() { local m=$2 k=$3; check "$1" '[ $rc = 1 ] && [ "$out" = "$m" ] && [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ "$(ls -A "$lw/.stratum/approve" | tr "\n" " ")" = "$k" ] && [ "$(cat "$lw/.stratum/approve/session" 2>/dev/null)" = "$(cat "$tmp/session.before" 2>/dev/null)" ]'; }
autoclr
adoptset; mkreq "$rid" 'echo hi'; rm -f "$tmp/session.before"; arun
adoptkeep "ADP77 A27 a waiting .req in the approve folder: exit 1, the request line, no rename, no worker file, the request kept" "$lw has approve requests that wait for an answer. Adopt refused." "$rid.req "
adoptset; apd; printf 'livesess\n' | tee "$tmp/session.before" > "$lw/.stratum/approve/session"; autoset livesess; arun
adoptkeep "ADP78 A28 the session file names another session with a live entry: exit 1, the live-session line, no rename, no worker file, the session file kept" "$lw is in the autonomous run of session livesess, which is still on. Adopt refused." "session "
adoptset; apd; printf 'livesess\n' | tee "$tmp/session.before" > "$lw/.stratum/approve/session"; autoset livesess; autoset "$sid"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd"
adoptkeep "ADP79 A28 --autonomous does not take the approve channel of a live session: exit 1, the live-session line, the session file kept" "$lw is in the autonomous run of session livesess, which is still on. Adopt refused." "session "
autoclr
adoptset; autoset "$sid"; apd; printf 'deadsess\n' > "$lw/.stratum/approve/session"; printf 'src/old.py\n' > "$lw/.stratum/approve/owns"
CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd"
check "ADP80 leftover files of a dead worker (session with no live entry, no .req): exit 0, the session file is this session, owns is the task's" '[ $rc = 0 ] && [ "$(cat "$lw/.stratum/approve/session")" = "$sid" ] && [ "$(cat "$lw/.stratum/approve/owns")" = src/a.py ] && [ "$(cat "$lw/.stratum/worker")" = t004 ]'
autoclr
rfresh; xsetup; MAINP='~/proj' adoptset; mkreq "$rid" 'echo hi'; rm -f "$tmp/session.before"
STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster4" --machine laptop
adoptkeep "ADP81 A27 saved machine, a waiting .req: exit 1, the request line, no rename, no worker file, the request kept" "$lw has approve requests that wait for an answer. Adopt refused." "$rid.req "
rfresh; xsetup; MAINP=$rrepo adoptset; apd; printf 'livesess\n' | tee "$tmp/session.before" > "$lw/.stratum/approve/session"; rautoset "$rrepo" livesess
STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster4" --machine laptop
adoptkeep "ADP82 A28 saved machine, the live entry is in the main checkout on the machine: exit 1, the live-session line, the session file kept" "$lw is in the autonomous run of session livesess, which is still on. Adopt refused." "session "

adoptset; printf '{"commit":"auto","branch":"repo-t004","x":1}\n' > "$tmp/out-guard"; printf 't004\nkeep\n' > "$tmp/out-marker"
cp "$tmp/out-guard" "$tmp/out-guard.before"; cp "$tmp/out-marker" "$tmp/out-marker.before"
ln "$tmp/out-guard" "$lw/.stratum/git-guard.json"; ln "$tmp/out-marker" "$lw/.stratum/worker"; arun
check "ADP83 hard-linked guard file and marker: exit 0, the outside files unchanged" '[ $rc = 0 ] && cmp -s "$tmp/out-guard" "$tmp/out-guard.before" && cmp -s "$tmp/out-marker" "$tmp/out-marker.before"'
check "ADP84 hard-linked guard file and marker: the worktree files are new files with the right text" '[ $rc = 0 ] && [ ! "$lw/.stratum/worker" -ef "$tmp/out-marker" ] && [ ! "$lw/.stratum/git-guard.json" -ef "$tmp/out-guard" ] && [ "$(cat "$lw/.stratum/worker")" = t004 ] && [ "$(jq -S -c . "$lw/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"repo-t004\"}")" ]'

adoptset; printf 't004\n' > "$lw/.stratum/worker"; printf '{"commit":"auto","branch":"repo-t004"}\n' > "$lw/.stratum/git-guard.json"
adoptjq tc.json '.result.root_pane.pane_id = "wA:p9"'; arun
check "ADP85 undo with worker files there before the adopt: exit 1, the undo line says they were removed too, they are gone" '[ $rc = 1 ] && [ "$out" = "Adopt undone: the lookups did not find pane wA:p1 in $lw. The worker files that were in $lw before the adopt were removed too." ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ]'
adoptset; adoptjq tc.json '.result.root_pane.pane_id = "wA:p9"'; arun
check "ADP86 undo with no worker files there before the adopt: exit 1, exactly the plain undo line" '[ $rc = 1 ] && [ "$out" = "Adopt undone: the lookups did not find pane wA:p1 in $lw." ]'

printf '{"pane":"wX:p9","url":"%s"}\n' "$(urlh /copied)" > "$repo/.stratum/git-guard.json"
adoptset; arun
rm -f "$repo/.stratum/git-guard.json"
check "PN4 adopt with a pane and a url key in the main guard file: exit 0, the worker guard file is exactly commit auto and the row branch, no pane or url key" '[ $rc = 0 ] && [ "$(jq -S -c . "$lw/.stratum/git-guard.json")" = "$(jq -S -c -n "{commit:\"auto\",branch:\"repo-t004\"}")" ]'

adoptset; arun; states idle working; printf 'ADOPTED R1\n' > "$lw/result.md"; reset
run bash "$script" followup T004 --task "$round" --test "$testcmd"
check "FU10 followup on an adopted worker with no brief.md: exit 1, the brief line, result.md stays, no round file, no brief, no prompt" '[ $rc = 1 ] && [ "$out" = "Worker worker-t004 has no brief.md, so it cannot take a follow-up round. Followup refused." ] && [ "$(cat "$lw/result.md")" = "ADOPTED R1" ] && [ ! -e "$lw/result-round1.md" ] && [ ! -e "$lw/brief.md" ] && [ ! -e "$lw/brief.new" ] && never 0 0'

rfresh; xsetup; MAINP=$tmp/other adoptset
STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster5" --machine laptop
adoptfail "ADP87 A21 saved machine without --autonomous, the row repo path is not the main checkout: exit 1, the not-a-worktree line, no rename, no worker file" 1 "$tmp/repo-t004 is not a worktree of $rrepo. Adopt refused."

printf 'OUTSIDE RESULT\n' > "$tmp/outside-res"
mk; states done; ln -s "$tmp/outside-res" "$lw/result.md"
STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004
check "RL1 wait, result.md is a symlink: not finished, exit 5, state stopped" '[ $rc = 5 ] && hasline "state\tstopped\tworker-t004\t%s" "$(pane)" && ! grep -q "^state	finished" <<<"$out"'
mk; ln -s "$tmp/outside-res" "$lw/result.md"
run bash "$script" result T004
check "RL2 result, result.md is a symlink: exit 1, the symlink line only, the outside text not printed" '[ $rc = 1 ] && [ "$out" = "result.md in $lw is a symlink. Result refused." ]'
rxstart; states done; ln -s "$tmp/outside-res" "$rw/result.md"
STUB_SSH_EXEC=1 STUB_FAIL_UNTIL="agent wait" STUB_FAIL_CODE=timeout rrun bash "$script" wait T004 --machine laptop
check "RL3 saved machine wait, result.md is a symlink: not finished, exit 5, state stopped" '[ $rc = 5 ] && hasline "state\tstopped\tworker-t004\t%s" "$(pane)" && ! grep -q "^state	finished" <<<"$out"'
rxstart; ln -s "$tmp/outside-res" "$rw/result.md"; : > "$tmp/gitlog"
STUB_SSH_EXEC=1 rrun bash "$script" result T004 --machine laptop
check "RL4 saved machine result, result.md is a symlink: exit 1, the symlink line only, no fetch" '[ $rc = 1 ] && [ "$out" = "result.md in $rw is a symlink. Result refused." ] && [ ! -s "$tmp/gitlog" ]'
rxstart; mkfifo "$rw/result.md"; : > "$tmp/gitlog"
STUB_SSH_EXEC=1 rrun "$rto" 10 bash "$script" result T004 --machine laptop
check "RL5 saved machine result, result.md is a FIFO: no hang, exit 1, the not-regular line only, no fetch" '[ $rc = 1 ] && [ "$out" = "result.md in $rw is not a regular file. Result refused." ] && [ ! -s "$tmp/gitlog" ]'
mk; rm -f "$wr.seen"; states done; ln -s "$tmp/outside-res" "$lw/result.md"
run "$rto" 10 bash "$script" watch --roster "$wr"
check "WC15 watch, result.md is a symlink: not finished, exit 5, state stopped" '[ $rc = 5 ] && hasline "state\tstopped\tworker-t004\t%s" "$(pane)" && ! grep -q "^state	finished" <<<"$out"'
mk; rm -f "$wr.seen"; states done; mkfifo "$lw/result.md"
run "$rto" 10 bash "$script" watch --roster "$wr"
check "WC16 watch, result.md is a FIFO: no hang, not finished, exit 5, state stopped" '[ $rc = 5 ] && hasline "state\tstopped\tworker-t004\t%s" "$(pane)" && ! grep -q "^state	finished" <<<"$out"'

norename() { [ "$(cnt "^(agent\trename|tab\trename)\t")" = 0 ]; }
if [ "$(id -u)" = 0 ]; then
  echo "ok   ADP88 the marker cannot be read (skipped: running as root)"
  echo "ok   ADP89 the guard file cannot be read (skipped: running as root)"
  echo "ok   ADP97 the approve folder cannot be read (skipped: running as root)"
else
  adoptset; printf 't005\n' > "$lw/.stratum/worker"; chmod 000 "$lw/.stratum/worker"; arun; chmod 600 "$lw/.stratum/worker"
  check "ADP88 the marker cannot be read: exit 1, the cannot-read line, the marker unchanged, no guard file, no approve folder, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/worker cannot be read. Adopt refused." ] && [ "$(cat "$lw/.stratum/worker")" = t005 ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/approve" ] && norename'
  adoptset; printf '{"commit":"auto","branch":"other"}\n' > "$lw/.stratum/git-guard.json"; chmod 000 "$lw/.stratum/git-guard.json"; arun; chmod 600 "$lw/.stratum/git-guard.json"
  check "ADP89 the guard file cannot be read: exit 1, the cannot-read line, the guard file unchanged, no marker, no approve folder, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/git-guard.json cannot be read. Adopt refused." ] && [ "$(cat "$lw/.stratum/git-guard.json")" = "{\"commit\":\"auto\",\"branch\":\"other\"}" ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/approve" ] && norename'
  adoptset; apd; printf 'deadsess\n' > "$lw/.stratum/approve/session"; chmod 000 "$lw/.stratum/approve"; arun; chmod 700 "$lw/.stratum/approve"
  check "ADP97 the approve folder cannot be read: exit 1, the cannot-read line, the session file kept, no marker, no guard file, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/approve cannot be read. Adopt refused." ] && [ "$(ls -A "$lw/.stratum/approve")" = session ] && [ "$(cat "$lw/.stratum/approve/session")" = deadsess ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/git-guard.json" ] && norename'
fi
adoptset; printf '{\n' > "$lw/.stratum/git-guard.json"; arun
check "ADP90 the guard file is bad JSON: exit 1, the not-an-object line, the guard file unchanged, no marker, no approve folder, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/git-guard.json is not a JSON object. Adopt refused." ] && [ "$(cat "$lw/.stratum/git-guard.json")" = "{" ] && [ ! -e "$lw/.stratum/worker" ] && [ ! -e "$lw/.stratum/approve" ] && norename'
adoptset; printf '[1]\n' > "$lw/.stratum/git-guard.json"; arun
check "ADP91 the guard file is JSON but no object: exit 1, the not-an-object line, the guard file unchanged, no marker, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/git-guard.json is not a JSON object. Adopt refused." ] && [ "$(cat "$lw/.stratum/git-guard.json")" = "[1]" ] && [ ! -e "$lw/.stratum/worker" ] && norename'
adoptset; printf 'junk-zq9 $(x)\n' > "$lw/.stratum/worker"; arun
check "ADP92 the marker holds text that is no roster id: exit 1, the path line, the text not in the output, the marker unchanged, no rename" '[ $rc = 1 ] && [ "$out" = "$lw/.stratum/worker names no worker of the roster. Adopt refused." ] && ! grep -qF "junk-zq9" <<<"$out" && [ "$(cat "$lw/.stratum/worker")" = "junk-zq9 \$(x)" ] && [ ! -e "$lw/.stratum/git-guard.json" ] && [ ! -e "$lw/.stratum/approve" ] && norename'
mres="$lw holds a result.md. Move it out of the worktree, then run adopt again. Adopt refused."
adoptset; printf 'OLD\n' > "$lw/result.md"; arun
adoptfail "ADP93 an old result.md file in the worktree: exit 1, the move line, no rename, no worker file" 1 "$mres"
check "ADP93 the old result.md is kept" '[ "$(cat "$lw/result.md")" = OLD ]'
adoptset; ln -s "$tmp/none-res" "$lw/result.md"; arun
adoptfail "ADP94 a dangling result.md symlink in the worktree: exit 1, the move line, no rename, no worker file" 1 "$mres"
adoptset; mkfifo "$lw/result.md"; run "$rto" 10 bash "$script" adopt T004 --pane wA:p1 --roster "$roster"
adoptfail "ADP95 a result.md FIFO in the worktree: exit 1, the move line, no rename, no worker file" 1 "$mres"
rfresh; xsetup; MAINP='~/proj' adoptset; printf 'OLD\n' > "$lw/result.md"
STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster4" --machine laptop
adoptfail "ADP96 saved machine, an old result.md in the worktree: exit 1, the move line, no rename, no worker file" 1 "$mres"
adoptset; CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --test "$testcmd" --push
adoptusage "ADP98 usage: adopt --autonomous --push: exit 2, the usage line, no herdr call"

if command -v zsh >/dev/null 2>&1; then
  rfresh; xsetup; MAINP='~/proj' adoptset
  STUB_SSH_EXEC=1 rrun bash "$script" adopt T004 --pane wA:p1 --roster "$vroster4" --machine laptop
  zc=$(grep -F "head -n 1 -- $lw/.stratum/approve/session" "$tmp/ssh" | head -n 1 | cut -f5-)
  zrun() { zsh -c "$zc" >/dev/null 2>&1; echo $?; }
  rm -rf "$lw/.stratum/approve"; z1=$(zrun)
  mkdir "$lw/.stratum/approve"; z2=$(zrun)
  printf 's\n' > "$lw/.stratum/approve/session"; z3=$(zrun)
  : > "$lw/.stratum/approve/$rid.req"; z4=$(zrun)
  check "ZS0 saved-machine adopt sends the approve check string: exit 0, the string found" '[ $rc = 0 ] && [ -n "$zc" ]'
  check "ZS1 the approve check under zsh -c, no approve folder: go on, exit 0" '[ "$z1" = 0 ]'
  check "ZS2 the approve check under zsh -c, empty approve folder: go on, exit 0" '[ "$z2" = 0 ]'
  check "ZS3 the approve check under zsh -c, only a session file: go on, exit 0" '[ "$z3" = 0 ]'
  check "ZS4 the approve check under zsh -c, one .req file: refuse, exit 3" '[ "$z4" = 3 ]'
else
  echo "ok   ZS0-ZS4 the approve check under zsh -c (skipped: no zsh)"
fi

autoclr
git -C "$repo" worktree add -q --detach "$tmp/shwt"
shm="$repo/.git/worktrees/shwt/st-pr-wait"
shbt="$tmp/shbeat"
shdone='When your task runs /stratum:st-pr: write the result file when its report says "safe to merge", or when its loop ends before that, and not earlier, because the file says that you are finished. Put the PR URL and "safe at <head commit>", or why it is not safe, on the Open line. Then go on with the watch of the PR. After that first time, write the file again before you do the next step: when the PR is not safe any more, with why, when the loop says to tell the user something, with that line, and when the PR is safe again. Do not write it while a review runs, because a changed file blocks the review.'
shlive=
trap '[ -z "$shlive" ] || kill "$shlive" 2>/dev/null; rm -rf "$tmp"' EXIT
sleep 3600 > /dev/null 2>&1 & shlive=$!
sleep 0 & shdead=$!; wait "$shdead"
shput() {
  rm -f "$shm"
  case $1 in
    'a live process id') printf '%s\n' "$shlive" > "$shm" ;;
    'a dead process id') printf '%s\n' "$shdead" > "$shm" ;;
    'an empty file') : > "$shm" ;;
    'a text that is no number') printf 'self\n' > "$shm" ;;
    'two process ids') printf '%s %s\n' "$shlive" "$shlive" > "$shm" ;;
  esac
}
shmk() { mk; cp "$tmp/shwt/.git" "$(wt)/.git"; shput "$1"; rm -f "$wr.seen"; }
shrmk() { rxstart; cp "$tmp/shwt/.git" "$rw/.git"; shput "$1"; : > "$tmp/ssh"; }
shwait() { STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004 "$@"; }
shrwait() { STUB_SSH_EXEC=1 STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout rrun bash "$script" wait T004 --machine laptop; }
shstate() { hasline "state\t$1\tworker-t004\t%s" "$(pane)" && [ "$(grep -cP "^state\t" <<<"$out")" = 1 ]; }

shmk 'a live process id'; states idle; shwait
check "SH1 wait, idle, a live process id in the marker: exit 3, state working, not stopped" '[ $rc = 3 ] && shstate working'
shmk 'a live process id'; states idle; ST_FAKE_NOW=2000000000 shwait --deadline 2000000060
check "SH1 wait, idle, a live process id in the marker, a deadline 60 s away: exit 9, state budget" '[ $rc = 9 ] && shstate budget'
shrmk 'a live process id'; states idle; shrwait
check "SH5 saved machine wait, idle, a live process id in the marker: exit 3, state working, not stopped" '[ $rc = 3 ] && shstate working'
check "SH5 the marker and the process are looked at over ssh" 'grep -qF st-pr-wait "$tmp/ssh" && grep -qE "kill|/proc/|ps " "$tmp/ssh"'
for k in 'a dead process id' 'an empty file' 'a text that is no number' 'two process ids' 'no file'; do
  shmk "$k"; states idle; shwait
  check "SH2 wait, idle, marker: $k: exit 5, state stopped" '[ $rc = 5 ] && shstate stopped'
  shrmk "$k"; states idle; shrwait
  check "SH5 saved machine wait, idle, marker: $k: exit 5, state stopped" '[ $rc = 5 ] && shstate stopped'
done

shmk 'a live process id'; rm -f "$shbt" "$shbt.progress"; sh3=
for i in 1 2 3; do states working; shwait --beat "$shbt"; sh3+="$rc "; done
check "SH3 wait --beat, three bounds with the same digest and a live process id in the marker: exit 3 each, state working, never stalled" '[ "$sh3" = "3 3 3 " ] && shstate working'
shmk 'no file'; rm -f "$shbt" "$shbt.progress"; sh3=
for i in 1 2; do states working; shwait --beat "$shbt"; sh3+="$rc "; done
sh3+=$(cat "$shbt.progress"); shput 'a live process id'; states working; shwait --beat "$shbt"
check "SH3 wait --beat, a live process id in the marker at the third bound with the same digest: exit 3, the stall count goes from 2 to 0" '[ $rc = 3 ] && [[ $sh3 == "3 3 "*" 2" ]] && grep -qsxP "[0-9a-f]{16} 0" "$shbt.progress"'

shmk 'a live process id'; states idle idle idle idle idle blocked
wrun
check "SH4 watch, five idle looks with a live process id in the marker: no stopped, the question after them is reported: exit 4, state blocked" '[ $rc = 4 ] && shstate blocked && [ "$(sleeps)" = 5 ]'
shmk 'a dead process id'; states idle
wrun
check "SH4 watch, idle, a dead process id in the marker: exit 5 at the third look, state stopped" '[ $rc = 5 ] && shstate stopped && [ "$(sleeps)" = 2 ]'

for k in question 'permission dialog'; do
  shmk 'a live process id'; states done; printf 'R\n' > "$(wt)/result.md"
  wrun; sh6=$rc
  if [ "$k" = question ]; then dialogpane > "$tmp/pane.txt"; states done; else twdlg; states done blocked; fi
  wrun
  check "SH6 watch, a live process id in the marker, a $k after a reported finished: exit 0, then exit 4, state blocked" '[ "$sh6" = 0 ] && [ $rc = 4 ] && shstate blocked'
done

shmk 'a live process id'; states idle; dialogpane > "$tmp/pane.txt"; shwait
check "SH7 wait, a live process id in the marker and a question: exit 4, state blocked" '[ $rc = 4 ] && shstate blocked'
shmk 'a live process id'; states working; twdlg; shwait
check "SH7 wait, a live process id in the marker and a permission dialog: exit 4, state blocked" '[ $rc = 4 ] && shstate blocked'
shmk 'a live process id'; states idle; printf 'R\n' > "$(wt)/result.md"; shwait
check "SH7 wait, a live process id in the marker and a result file: exit 0, state finished" '[ $rc = 0 ] && shstate finished'

mk
check "SH8 the brief has the new text of team rule 4, the old text is gone" 'grep -qxF -- "$(sed -n 4p "$rules")" "$(wt)/brief.md" && ! grep -qF "the only push allowed" "$(wt)/brief.md" && ! grep -qF "Run that push" "$(wt)/brief.md"'
check "SH8 the last line of When done in the brief names the result file and the watch of st-pr" '[ "$(awk "/^## /{ s = \$0 == \"## When done\" } s && NF { l = \$0 } END { print l }" "$(wt)/brief.md")" = "$shdone" ]'

printf 'worker-t004\tlocal\tworker-t004\tT004\nworker-t005\tlocal\tworker-t005\tT005\n' > "$tmp/wr10"
sh10w() { run "$rto" 60 bash "$script" watch "$@" --roster "$tmp/wr10"; sh10+="$rc $(cut -f2,3 <<<"$out" | tr '\t' ' ')|"; }
sh10fin() { mk; rm -f "$tmp/wr10.seen"; states done; printf 'R\n' > "$(wt)/result.md"; sh10=; sh10w "$@"; }
sh10fin; STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found sh10w
check "SH10 watch, worker-t004 is gone after its reported finished: no event for it, only worker-t005 is reported" '[ "$sh10" = "0 finished worker-t004|5 gone worker-t005|" ]'
sh10fin --pr; for i in 1 2; do STUB_FAIL="agent get" STUB_FAIL_CODE=agent_not_found sh10w --pr; done
check "SH10 watch --pr, worker-t004 is gone after its reported finished: exit 5, state gone, one time" '[ "$sh10" = "0 finished worker-t004|5 gone worker-t004|5 gone worker-t005|" ]'
reset; run bash "$script" watch --pr
check "SH10 watch --pr with no --roster: exit 2, the usage line names the flag, no herdr call" '[ $rc = 2 ] && [[ $out == *"watch [--pr] --roster <file>"* ]] && [ "$(cnt "^agent\tget")" = 0 ]'

cp -rL "$root/scripts" "$tmp/shfake"; cp -rL "$root/scripts" "$tmp/shreal"
cat > "$tmp/shfake/st-pr-loop.sh" <<'EOF'
printf '%s|' "$PWD" "$@" >> "$STUB_T/look"
cat "$STUB_T/answer"
exit 3
EOF
sed 's/-- look"/-- limit"/' "$script" > "$tmp/shreal/st-worker.sh"
shpr=https://stub.example/o/r/pull
sh11put() { cp "$tmp/shres" "$d/result.md"; printf '3\n' > "$d/.stratum/review-limit"; }
sh11() {
  rm -f "$tmp/look"
  if [ "$k" = here ]; then
    shmk 'no file'; d=$(wt) x=; sh11put; run bash "$1/st-worker.sh" result T004
  else
    shrmk 'no file'; d=$rw x=$(printf '\nfetched\tworker-t004\t%s' "$sha"); sh11put; STUB_SSH_EXEC=1 rrun bash "$1/st-worker.sh" result T004 --machine laptop
  fi
}
sh11is() { [ $rc = 0 ] && [ "$out" = "$(printf 'result\tworker-t004\t%s/result.md\n' "$d"; printf "$@"; cat "$tmp/shres")$x" ]; }
git -C "$repo" branch -q rrepo-t004
for k in here 'on a saved machine'; do
  printf 'Open: %s/7 safe at abc1234\n' "$shpr" > "$tmp/shres"
  for a in 'safe abc1234' 'comments 1' 'review full' 'end merged' ''; do
    : > "$tmp/answer"; [ -z "$a" ] || printf '7\t%s\na fact\n' "$a" > "$tmp/answer"
    sh11 "$tmp/shfake"
    check "SH11 result $k, look prints ${a:+7, a tab and }'$a': now and its first line, look ran one time in the worktree with no number" 'sh11is "now\t%b\n" "${a:+7\t}${a:-no answer}" && [ "$(cat "$tmp/look")" = "$d|look|" ]'
  done
  printf '7\tsafe abc1234\n' > "$tmp/answer"
  printf 'Open: %s/6 safe at abc1234\n' "$shpr" > "$tmp/shres"; sh11 "$tmp/shfake"
  check "SH11 result $k, the file names another PR: now has the PR that look found, look gets no number" 'sh11is "now\t7\tsafe abc1234\n" && [ "$(cat "$tmp/look")" = "$d|look|" ]'
  printf 'Open: \0 %s/7;touch pwned\n%s/$(touch pwned) %s/`touch pwned`\n' "$shpr" "$shpr" "$shpr" > "$tmp/shres"
  sh11 "$tmp/shfake" 2>/dev/null
  check "SH11 result $k, shell text after /pull/ and a NUL byte: look gets no text of the file, nothing ran" 'sh11is "now\t7\tsafe abc1234\n" 2>/dev/null && [ "$(cat "$tmp/look")" = "$d|look|" ] && [ ! -e "$d/pwned" ] && [ ! -e "$repo/pwned" ]'
  printf 'Open: safe at abc1234, no PR yet: %s/new\n' "$shpr" > "$tmp/shres"; sh11 "$tmp/shfake"
  check "SH11 result $k, no PR number in the file: no line now, look did not run" 'sh11is "" && [ ! -e "$tmp/look" ]'
  printf 'Open: %s/7\n' "$shpr" > "$tmp/shres"; sh11 "$tmp/shreal"
  check "SH11 result $k, the real st-pr-loop.sh goes through stdin and runs in the worktree" 'sh11is "now\tlimit\t3\t%s/.stratum/review-limit\n" "$d"'
done
STUB_SSH_RC=255 STUB_SSH_ON='-- look' sh11 "$tmp/shfake"
check "SH11 result $k, ssh fails at look: now no answer, the file and the fetched line follow" 'sh11is "now\tno answer\n" && [ ! -e "$tmp/look" ]'
git -C "$repo" branch -q -D rrepo-t004

exit $fail
