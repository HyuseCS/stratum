#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
fail=0
left=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
export GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp" XDG_STATE_HOME="$tmp/state"
export CODEX_HOME="$tmp/codex"

export REAL_SLEEP
REAL_SLEEP=$(command -v sleep)
export S="$tmp/s"
export ALLLOG="$tmp/alllog"
mkdir -p "$tmp/bin"
cat > "$tmp/bin/sleep" <<'FAKE'
#!/bin/sh
[ "$1" = 1 ] || exit 0
echo 1 >> "$S/sleeps"
[ -f "$S/late" ] && [ "$(grep -c '' "$S/sleeps")" = 2 ] && writelog
exit 0
FAKE
cat > "$tmp/bin/herdr" <<'FAKE'
#!/usr/bin/env bash
{ printf '%s' "$1"; for a in "${@:2}"; do printf '\t%s' "$a"; done; echo; } | tee -a "$S/log" | tr '\t' ' ' >> "$ALLLOG"
err() { printf '{"error":{"code":"%s","message":"%s"}}\n' "$1" "$2"; exit 1; }
[ -e "$tabs/st-codex-t1.review" ] && touch "$S/marker_at_$2"
case "$1 $2" in
  "agent list")
    printf '{"id":"x%s","result":{"agents":%s}}\n' "$RANDOM" "$(cat "$S/agents")" ;;
  "tab create")
    ws=$HERDR_WORKSPACE_ID
    [ -f "$S/tab_ws" ] && ws=$(cat "$S/tab_ws")
    printf 'p%s%s' "$RANDOM" "$RANDOM" > "$S/pane"
    printf '%s:t%s' "$ws" "$RANDOM" > "$S/tab"
    [ -f "$S/tab_id" ] && cp "$S/tab_id" "$S/tab"
    pane=$(cat "$S/pane")
    [ -f "$S/nopane" ] && pane=
    printf '{"id":"x%s","result":{"tab":{"tab_id":"%s","workspace_id":"%s"},"root_pane":{"pane_id":"%s"}}}\n' "$RANDOM" "$(cat "$S/tab")" "$ws" "$pane" ;;
  "tab close")
    [ -f "$S/close_fail" ] && err tab_not_found "no such tab"
    printf '{"id":"x","result":{}}\n' ;;
  "agent start")
    [ -f "$S/start_sleep" ] && "$REAL_SLEEP" "$(cat "$S/start_sleep")"
    n=$(cat "$S/startcount" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" > "$S/startcount"
    [ "$n" -le "$(cat "$S/start_busy" 2>/dev/null || echo 0)" ] && err agent_pane_busy "pane is busy"
    [ -f "$S/notready" ] && err agent_not_ready "agent did not become ready"
    pane=
    while [ $# -gt 0 ]; do [ "$1" = --pane ] && pane=$2; shift; done
    [ "$pane" = "$(cat "$S/pane" 2>/dev/null)" ] || err pane_not_found "no such pane"
    printf '{"id":"x%s","result":{"agent":{"name":"ok"}}}\n' "$RANDOM" ;;
  "agent get")
    [ -f "$S/gone" ] && err agent_not_found "no such agent"
    [ "$3" = st-codex-t1 ] || err agent_not_found "no such agent"
    st=$S/status
    [ -f "$S/cleared" ] && [ -f "$S/status_after_clear" ] && st=$S/status_after_clear
    printf '{"id":"x%s","result":{"agent":{"agent_status":"%s"}}}\n' "$RANDOM" "$(cat "$st" 2>/dev/null || echo idle)" ;;
  "agent wait")
    [ -f "$S/wait_gone" ] && { touch "$S/gone"; err agent_not_found "no such agent"; }
    [ -f "$S/wait_hang" ] && { touch "$S/gone"; exec "$REAL_SLEEP" 10; }
    printf '{"id":"x","result":{}}\n' ;;
  "agent read")
    [ -f "$S/read_err" ] && err agent_read_failed "read failed"
    cat "$S/screen" ;;
  "agent send-keys")
    printf '{"id":"x","result":{}}\n' ;;
  "agent prompt")
    if [ "$4" = /clear ]; then
      [ -f "$S/clear_err" ] && err agent_prompt_failed "clear failed"
      [ -f "$S/keep" ] || touch "$S/cleared"
      printf '{"id":"x","result":{}}\n'
      exit 0
    fi
    [ -f "$S/on_prompt" ] && (cd "$PROJ" && bash "$S/on_prompt")
    [ -f "$tabs/st-codex-t1.review" ] && { cp "$tabs/st-codex-t1.review" "$S/marker_seen"; kill -0 "$(cat "$S/marker_seen")" 2>/dev/null && touch "$S/marker_live"; }
    if [ -f "$S/screen_prompt" ]; then
      nonce=$(grep -o 'ST-ADVISOR-BEGIN-[0-9a-f]\{12\}' "$PF" | tail -1 | sed 's/.*-//')
      sed "s/@N@/$nonce/g" "$S/screen_prompt" > "$S/screen"
    fi
    [ -e "$S/nolog" ] || [ -e "$S/late" ] || writelog
    [ -f "$S/prompt_hang" ] && { touch "$S/gone"; exec "$REAL_SLEEP" 10; }
    [ -f "$S/prompt_gone" ] && touch "$S/gone"
    [ -f "$S/prompt_err" ] && err "$(cat "$S/prompt_err")" "prompt failed"
    printf '{"id":"x","result":{"state":"done"}}\n' ;;
  *) err unknown "unknown command" ;;
esac
FAKE
export SID=01a2a8ae-0000-7000-8000-000000000001
export EARLIER="$tmp/earlier"
cat > "$tmp/bin/usermsg" <<'FAKE'
#!/bin/sh
printf '{"type":"response_item","payload":{"type":"message","role":"user","content":[{"type":"input_text","text":"%s"}]}}\n' "$1"
more=
[ -n "${2-}" ] && more=$(printf ',{"type":"text","text":"%s","text_elements":[]}' "$2")
[ -e "$S/noitem" ] || printf '{"type":"event_msg","payload":{"type":"item_completed","thread_id":"@T@","turn_id":"01a2a8ae-0000-7000-8000-000000000002","item":{"type":"UserMessage","id":"01a2a8ae-0000-7000-8000-000000000003","content":[{"type":"text","text":"%s","text_elements":[]}%s]}}}\n' "$1" "$more"
FAKE
cat > "$tmp/bin/writelog" <<'FAKE'
#!/bin/sh
n=$(grep -o 'ST-ADVISOR-BEGIN-[0-9a-f]\{12\}' "$PF" | tail -1 | sed 's/.*-//')
d="$CODEX_HOME/sessions/2026/11/09"
mkdir -p "$d"
ask="Read the review request in $PF and follow it. Change no file."
id=$SID
[ -e "$S/badid" ] && id=${SID}0
{
  printf '{"type":"session_meta","payload":{"session_id":"%s","id":"%s","cli_version":"0.180.0"}}\n' "$SID" "$SID"
  echo '{"type":"response_item","payload":{"type":"message","role":"user","content":[{"type":"input_text","text":"<environment_context>"}]}}'
  if [ -e "$S/draft" ]; then usermsg draft/clear
  elif grep -q st-codex-t1 "$S/agents" && [ ! -e "$S/cleared" ]; then cat "$EARLIER"; fi
  if [ -e "$S/glued" ]; then usermsg "draft/clear$ask"
  elif [ -e "$S/tail" ]; then usermsg "$ask Be brief."
  elif [ -e "$S/pieces" ]; then usermsg "$ask" " Be brief."
  elif ! head -n1 "$S/rollout.tpl" | grep -q '"role": "user"'; then usermsg "$ask"; fi
  cat "$S/rollout.tpl"
} | if [ -e "$S/noid" ]; then sed 's/"thread_id":"@T@",//'; else cat; fi | sed "s/@N@/$n/g; s/@T@/$id/g" > "$d/rollout-$n.jsonl"
[ -e "$S/oldlog" ] && touch -t 202001010000 "$d/rollout-$n.jsonl"
exit 0
FAKE
chmod +x "$tmp/bin/sleep" "$tmp/bin/herdr" "$tmp/bin/usermsg" "$tmp/bin/writelog"
export PATH="$tmp/bin:$PATH"
export HERDR_ENV=1

proj="$tmp/proj"
tabs="$tmp/state/stratum/codex-tabs"
export tabs
mkdir -p "$proj"
pp=$(cd "$proj" && pwd -P)
pf="$tmp/prompt.txt"
af="$tmp/answer.json"
export PF="$pf"
export PROJ="$proj"

ink=$'\e[38;2;230;240;255m\e[48;2;30;30;30m'
box=$'\e[0m\e[1m'"${ink}›"$'\e[0m'"${ink} "
hint=$'\e[0m\e[2m'"${ink}Ask Codex to do anything"$'\e[0m'"${ink}   "$'\e[0m'
clr='^agent prompt st-codex-t1 /clear$'
req='^agent prompt st-codex-t1 Read '
ans=$'• ST-ADVISOR-BEGIN-@N@\n• {"verdict":"APPROVED","summary":"fine","findings":[]}\n• ST-ADVISOR-END-@N@\n'

new() {
  export HERDR_WORKSPACE_ID="ws$RANDOM$RANDOM"
  rm -rf "$S" "$tabs" "$pf" "$af" "$CODEX_HOME"
  mkdir -p "$S"
  : > "$S/log"
  printf '[]' > "$S/agents"
  screen "$box$hint"
  printf '%s' "$ans" > "$S/screen_prompt"
  rec 'ST-ADVISOR-BEGIN-@N@
{"verdict":"APPROVED","summary":"fine","findings":[]}
ST-ADVISOR-END-@N@' > "$S/rollout.tpl"
  printf 'REQUEST BODY\n' > "$pf"
  repo
}
go() {
  out=$(cd "$proj" && bash "$root/scripts/st-codex-agent.sh" st-codex-t1 "$pf" "$af" "$tabs" "$@" 2>&1)
  rc=$?
  tr '\t' ' ' < "$S/log" > "$S/log.txt"
  if [ -e "$tabs/st-codex-t1.review" ]; then left=1; fi
}
screen() { { printf '  \e[0m\e[1mOpenAI Codex\e[0m\e[2m (v0.180.0)\e[0m\r\n'; printf '%s\r\n' "$@"; printf '  \e[0m\e[38;2;246;226;183mGPT-6.3 Astra low\e[0m\r\n'; } > "$S/screen"; }
opened() { new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; }
nomark() { [ "$(stat -c %y "$tabs")" = "$m0" ]; }
cnt() { grep -c -- "$1" "$S/log.txt"; }
at() { grep -n -- "$1" "$S/log.txt" | cut -d: -f1; }
sleeps() { cat "$S/sleeps" 2>/dev/null | wc -l | tr -d ' '; }
rec() { python3 -I -c 'import json, sys; print(json.dumps({"timestamp": "2026-11-09T10:00:00.000Z", "type": "event_msg", "payload": {"type": "task_complete", "last_agent_message": sys.argv[1]}}))' "$1"; }
user() { python3 -I -c 'import json, sys; print(json.dumps({"timestamp": "2026-11-09T10:00:00.000Z", "type": "response_item", "payload": {"type": "message", "role": "user", "content": [{"type": "input_text", "text": "Read the review request in " + sys.argv[1] + " and follow it. Change no file."}]}}))' "$1"; }
aborted() { printf '%s\n' '{"timestamp": "2026-11-09T10:00:01.000Z", "type": "event_msg", "payload": {"type": "turn_aborted", "reason": "interrupted"}}'; }
outhas() { printf '%s\n' "$out" | grep -qF -- "$1"; }
outline() { printf '%s\n' "$out" | grep -qxF -- "$1"; }
agent_json() { printf '[{"name":"%s","workspace_id":"%s","tab_id":"%s:t3","pane_id":"p9","cwd":"%s"}]' "$1" "$2" "$2" "${3:-$pp}" > "$S/agents"; }
settings() { mkdir -p "$tabs" && printf '%s\n' "$HERDR_WORKSPACE_ID:t3" "$@" > "$tabs/st-codex-t1"; m0=$(stat -c %y "$tabs"); }
repo() {
  rm -rf "$proj"
  mkdir -p "$proj/specs/010-demo"
  git -C "$proj" init -q
  printf 'old\n' > "$proj/a.txt"
  git -C "$proj" add a.txt
  git -C "$proj" -c user.name=t -c user.email=t@t commit -qm init
}
nested() {
  git init -q "$proj/sub"
  printf 'old\n' > "$proj/sub/a.txt"
  git -C "$proj/sub" add a.txt
  git -C "$proj/sub" -c user.name=t -c user.email=t@t commit -qm s
  git -C "$proj" add --no-warn-embedded-repo sub
  git -C "$proj" -c user.name=t -c user.email=t@t commit -qm sub
  printf dirty > "$proj/sub/a.txt"
}
{ usermsg "Read the review request in $tmp/earlier-prompt.txt and follow it. Change no file."; rec 'ST-ADVISOR-BEGIN-aaaaaaaaaaaa
{"verdict":"REVISE","summary":"old X","findings":[]}
ST-ADVISOR-END-aaaaaaaaaaaa'; } > "$EARLIER"

new; go -m m1 -c 'model_reasoning_effort="high"'
pane=$(cat "$S/pane" 2>/dev/null)
check "C1 no tab: tab create without --env, agent start with -- --no-alt-screen and the options, exit 0" '[ $rc -eq 0 ] && [ "$(cnt "^tab create --workspace $HERDR_WORKSPACE_ID --cwd $pp --label Codex --no-focus\$")" = 1 ] && [ "$(cnt "^agent start st-codex-t1 --kind codex --pane $pane --timeout 120000 -- --no-alt-screen -m m1 -c model_reasoning_effort=\"high\"\$")" = 1 ]'
check "C1 settings record: tab id and options, folder 700, file 600" '[ "$(cat "$tabs/st-codex-t1")" = "$(printf "%s\n" "$(cat "$S/tab")" -m m1 -c "model_reasoning_effort=\"high\"")" ] && [ "$(stat -c %a "$tabs")" = 700 ] && [ "$(stat -c %a "$tabs/st-codex-t1")" = 600 ]'
check "C1-log tab create log: one line, file 600, ws, landed and tab set, a reply, no tab close" '[ "$(grep -c "" "$tabs/st-codex-t1.log" 2>/dev/null)" = 1 ] && [ "$(stat -c %a "$tabs/st-codex-t1.log")" = 600 ] && grep -qF "ws=$HERDR_WORKSPACE_ID landed=$HERDR_WORKSPACE_ID tab=$(cat "$S/tab")" "$tabs/st-codex-t1.log" && grep -qF "reply=" "$tabs/st-codex-t1.log" && [ "$(cnt "^tab close")" = 0 ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; go
check "C2 tab idle, record matches: no create, start or close, one prompt, no settings line" '[ $rc -eq 0 ] && [ "$(cnt "^tab create")" = 0 ] && [ "$(cnt "^agent start")" = 0 ] && [ "$(cnt "^tab close")" = 0 ] && [ "$(cnt "$req")" = 1 ] && ! outhas "codex: the Codex tab runs with"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings -m m1; go -m m2
check "C3 record -m m1, run -m m2: no close, create or start, prompt sent, exact settings line, exit 0" '[ $rc -eq 0 ] && [ "$(cnt "^tab close")" = 0 ] && [ "$(cnt "^tab create")" = 0 ] && [ "$(cnt "^agent start")" = 0 ] && [ "$(cnt "$req")" = 1 ] && outline "codex: the Codex tab runs with -m m1, advisor.json asks for -m m2. Close the tab to apply."'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; go -m m1
check "C3b tab with no record: settings line says unknown settings" '[ $rc -eq 0 ] && outline "codex: the Codex tab runs with unknown settings, advisor.json asks for -m m1. Close the tab to apply."'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; echo working > "$S/status"; go
check "C4 tab working: exit 3, codex: tab in use, no prompt, no send-keys, no marker" '[ $rc -eq 3 ] && outline "codex: tab in use" && [ "$(cnt "^agent prompt")" = 0 ] && [ "$(cnt "^agent send-keys")" = 0 ] && [ ! -e "$tabs/st-codex-t1.review" ]'
check "C22 C4 marker not written before the in-use check" '[ ! -e "$S/marker_at_get" ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; echo blocked > "$S/status"; go
check "C5 tab blocked: exit 3, codex: tab in use, no prompt, no send-keys, no marker" '[ $rc -eq 3 ] && outline "codex: tab in use" && [ "$(cnt "^agent prompt")" = 0 ] && [ "$(cnt "^agent send-keys")" = 0 ] && [ ! -e "$tabs/st-codex-t1.review" ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; echo done > "$S/status"; go
check "C6 tab done: prompt sent, exit 0" '[ $rc -eq 0 ] && [ "$(cnt "$req")" = 1 ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; echo unknown > "$S/status"; go
check "C6 tab unknown: prompt sent, exit 0" '[ $rc -eq 0 ] && [ "$(cnt "$req")" = 1 ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; echo agent_blocked > "$S/prompt_err"; go
check "C7 prompt returns agent_blocked: exit 3, codex: tab in use" '[ $rc -eq 3 ] && outline "codex: tab in use"'

new; agent_json st-codex-t1 "wsOTHER$RANDOM"; go
check "C9 name live in another workspace: exit 5, in use elsewhere, no create, start, prompt, send-keys or close" '[ $rc -eq 5 ] && outline "codex: tab name st-codex-t1 in use elsewhere" && [ "$(cnt "^tab create")" = 0 ] && [ "$(cnt "^agent start")" = 0 ] && [ "$(cnt "^agent prompt")" = 0 ] && [ "$(cnt "^agent send-keys")" = 0 ] && [ "$(cnt "^tab close")" = 0 ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID" /elsewhere; go
check "C9 name live in this workspace with another cwd: exit 5, in use elsewhere, no create, start, prompt, send-keys or close" '[ $rc -eq 5 ] && outline "codex: tab name st-codex-t1 in use elsewhere" && [ "$(cnt "^tab create")" = 0 ] && [ "$(cnt "^agent start")" = 0 ] && [ "$(cnt "^agent prompt")" = 0 ] && [ "$(cnt "^agent send-keys")" = 0 ] && [ "$(cnt "^tab close")" = 0 ]'

new; echo wsOTHER > "$S/tab_ws"; go
check "C27 new tab in another workspace: exit 1, ERROR names it and the closed tab, one tab close of that tab, no start or prompt, no record or marker, log has landed=wsOTHER" '[ $rc -eq 1 ] && outline "ERROR: Codex tab made in workspace wsOTHER, not $HERDR_WORKSPACE_ID (tab $(cat "$S/tab") closed)" && [ "$(grep -cxF -- "tab close $(cat "$S/tab")" "$S/log.txt")" = 1 ] && [ "$(cnt "^agent start")" = 0 ] && [ "$(cnt "^agent prompt")" = 0 ] && [ ! -e "$tabs/st-codex-t1" ] && [ ! -e "$tabs/st-codex-t1.review" ] && grep -qF "landed=wsOTHER" "$tabs/st-codex-t1.log"'

new; echo wsOTHER > "$S/tab_ws"; touch "$S/close_fail"; go
check "C28 new tab in another workspace and its close fails: exit 1, ERROR says to close it by hand, no start" '[ $rc -eq 1 ] && outline "ERROR: Codex tab made in workspace wsOTHER, not $HERDR_WORKSPACE_ID (close of tab $(cat "$S/tab") failed, close it by hand)" && [ "$(cnt "^agent start")" = 0 ]'

new; echo wsOTHER > "$S/tab_ws"; touch "$S/nopane"; go
check "C29 new tab in another workspace with no pane: exit 1, ERROR names it and the closed tab, one tab close, log has landed=wsOTHER" '[ $rc -eq 1 ] && outline "ERROR: Codex tab made in workspace wsOTHER, not $HERDR_WORKSPACE_ID (tab $(cat "$S/tab") closed)" && [ "$(cnt "^tab close")" = 1 ] && grep -qF "landed=wsOTHER" "$tabs/st-codex-t1.log"'

new; echo 'bad;id' > "$S/tab_id"; echo wsOTHER > "$S/tab_ws"; go
check "C30 bad tab id from herdr in another workspace: exit 1, ERROR names it, no tab close, no agent start" '[ $rc -eq 1 ] && outline "ERROR: bad tab id from herdr: bad;id" && [ "$(cnt "^tab close")" = 0 ] && [ "$(cnt "^agent start")" = 0 ]'

new; echo '--help' > "$S/tab_id"; echo wsOTHER > "$S/tab_ws"; go
check "C31 tab id that starts with a hyphen in another workspace: exit 1, ERROR names it, no tab close" '[ $rc -eq 1 ] && outline "ERROR: bad tab id from herdr: --help" && [ "$(cnt "^tab close")" = 0 ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; echo 'printf changed > a.txt' > "$S/on_prompt"; go
check "C10 Codex changes a tracked file: exit 4, BLOCKED names it, new content kept" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: a.txt" && [ "$(cat "$proj/a.txt")" = changed ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; echo 'printf x > b.txt' > "$S/on_prompt"; go
check "C11 Codex adds an untracked file: exit 4, BLOCKED names it" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: b.txt"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; printf old > "$proj/u.txt"; echo 'printf new > u.txt' > "$S/on_prompt"; go
check "C12 Codex changes an untracked file that was there: exit 4, BLOCKED names it" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: u.txt"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; printf old > "$proj/u.txt"; echo 'rm u.txt' > "$S/on_prompt"; go
check "C13 Codex removes an untracked file: exit 4, BLOCKED names it" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: u.txt"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; echo 'printf x > c.txt; git add c.txt; git -c user.name=t -c user.email=t@t commit -qm c' > "$S/on_prompt"; go
check "C14 Codex commits: exit 4, BLOCKED names HEAD" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: HEAD"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; go
check "C15 no change: exit 0, answer written, no BLOCKED line" '[ $rc -eq 0 ] && [ -s "$af" ] && ! outhas "BLOCKED:"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; printf dirty > "$proj/a.txt"; go
check "C16 tree dirty before and the same after: exit 0, no BLOCKED line" '[ $rc -eq 0 ] && ! outhas "BLOCKED:"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; echo 'rm a.txt; printf x > b.txt' > "$S/on_prompt"; go
check "C10b Codex deletes a tracked file and adds one: exit 4, BLOCKED names both" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: a.txt, b.txt"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; (cd "$proj" && printf X > a.txt && git add a.txt && printf Y > a.txt); echo 'printf Z > a.txt; git add a.txt; printf Y > a.txt' > "$S/on_prompt"; go
check "C16b Codex restages a file that was MM: exit 4, BLOCKED names it" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: a.txt"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; printf dirty > "$proj/a.txt"; echo 'chmod +x a.txt' > "$S/on_prompt"; go
check "C16e Codex sets the x bit on a dirty tracked file: exit 4, BLOCKED names it" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: a.txt"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; (cd "$proj" && printf same > x.txt && printf same > y.txt && ln -s x.txt l); echo 'ln -sfn y.txt l' > "$S/on_prompt"; go
check "C16f Codex retargets an untracked symlink to a file with the same bytes: exit 4, BLOCKED names it" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: l"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; nested; echo 'printf again > sub/a.txt' > "$S/on_prompt"; go
check "C16g Codex changes a file in an already-dirty nested repo: exit 4, BLOCKED names sub/a.txt" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: sub/a.txt"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; nested; echo 'printf x > sub/c.txt; git -C sub add c.txt; git -C sub -c user.name=t -c user.email=t@t commit -qm c' > "$S/on_prompt"; go
check "C16h Codex commits in an already-dirty nested repo: exit 4, BLOCKED names sub/HEAD" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: sub/HEAD"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; nested; go
check "C16i nested repo dirty before and the same after: exit 0, no BLOCKED line" '[ $rc -eq 0 ] && ! outhas "BLOCKED:"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; ln -s . "$proj/self"; FUNCNEST=40 go
check "C16j untracked symlink to . and no change: exit 0, prompt sent" '[ $rc -eq 0 ] && [ "$(cnt "$req")" = 1 ] && ! outhas "BLOCKED:"'

ext() {
  rm -rf "$tmp/ext" "$tmp/ext2"
  git init -q "$tmp/ext"
  printf 'old\n' > "$tmp/ext/a.txt"
  git -C "$tmp/ext" add a.txt
  git -C "$tmp/ext" -c user.name=t -c user.email=t@t commit -qm e
  printf dirty > "$tmp/ext/a.txt"
  ln -s "$tmp/ext" "$proj/external"
}
new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; ext; echo "printf again > '$tmp/ext/a.txt'" > "$S/on_prompt"; go
check "C16k Codex changes a file in a dirty repo behind an untracked symlink outside the project: exit 0, no BLOCKED line" '[ $rc -eq 0 ] && ! outhas "BLOCKED:"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; ext; mkdir -p "$tmp/ext2"; echo "ln -sfn '$tmp/ext2' external" > "$S/on_prompt"; go
check "C16l Codex retargets that symlink: exit 4, BLOCKED names external" '[ $rc -eq 4 ] && outline "BLOCKED: Codex changed files during the review: external"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; GIT_DIR="$tmp/nowhere" go
check "C16c git status fails before the prompt: ERROR, exit 1, no prompt" '[ $rc -eq 1 ] && outline "ERROR: cannot read git status in $pp" && [ "$(cnt "^agent prompt")" = 0 ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; repo; echo 'mv .git .git.x' > "$S/on_prompt"; go
check "C16d git status fails after the prompt: exit 4, BLOCKED cannot read git status" '[ $rc -eq 4 ] && outline "BLOCKED: cannot read git status in $pp"'

new; echo 2 > "$S/start_busy"; go
check "e busy twice then ok: 3 start calls" '[ $rc -eq 0 ] && [ "$(cnt "^agent start")" = 3 ]'
new; echo 999 > "$S/start_busy"; go
check "e busy always: 10 start calls, ERROR, exit 1" '[ $rc -eq 1 ] && [ "$(cnt "^agent start")" = 10 ] && outhas "ERROR:" && [ "$(cnt "^agent prompt")" = 0 ]'

new; echo 2 > "$S/start_sleep"; go
check "g prompt file ends with the three step-4 lines" '[ "$(tail -3 "$pf" | head -1)" = "The project root is $pp. Read every path above relative to it." ] && tail -1 "$pf" | grep -Eq "^Print the line ST-ADVISOR-BEGIN-([0-9a-f]{12}) alone, then the JSON object on one line, then the line ST-ADVISOR-END-\1 alone\. Print nothing after the end line\.\$"'
check "C17 prompt argv ends --wait --until done --until idle, no --until blocked, no --timeout" '[[ $(grep "$req" "$S/log.txt") == *" --wait --until done --until idle" ]] && [[ $(grep "$req" "$S/log.txt") != *"--until blocked"* ]] && [[ $(grep "$req" "$S/log.txt") != *"--timeout"* ]]'
new; go
check "C17 plain run: prompt argv ends --wait --until done --until idle, no --until blocked, no --timeout" '[[ $(grep "$req" "$S/log.txt") == *" --wait --until done --until idle" ]] && [[ $(grep "$req" "$S/log.txt") != *"--until blocked"* ]] && [[ $(grep "$req" "$S/log.txt") != *"--timeout"* ]]'
check "g prompt names the request file" 'grep "^agent prompt st-codex-t1 " "$S/log.txt" | grep -qF "Read the review request in $pf and follow it. Change no file."'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; touch "$S/prompt_gone"; echo agent_not_found > "$S/prompt_err"; go
check "C18 prompt fails, agent get says agent_not_found: exit 4, the tab ended, no close, no ERROR line" '[ $rc -eq 4 ] && outline "BLOCKED: the Codex tab ended during the review" && [ "$(cnt "^tab close")" = 0 ] && ! outhas "ERROR:"'
new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; echo agent_prompt_stalled > "$S/prompt_err"; go
check "C19 prompt fails, agent still there: exit 4, the tab failed, no close" '[ $rc -eq 4 ] && outhas "BLOCKED: the Codex tab failed during the review: " && [ "$(cnt "^tab close")" = 0 ]'
new; touch "$S/notready"; go
check "C20 agent_not_ready at start: agent wait with no --timeout before the prompt, prompt runs, exit 0" '[ $rc -eq 0 ] && grep -qxF "agent wait st-codex-t1 --until idle --until done" "$S/log.txt" && [ "$(cnt "$req")" = 1 ] && [ "$(at "^agent wait")" -lt "$(at "$req")" ]'
check "C22 marker exists when agent wait runs in C20" '[ -e "$S/marker_at_wait" ]'
new; touch "$S/notready" "$S/wait_gone"; go
check "C21 agent_not_ready, wait fails, agent gone: exit 4, the tab ended, no prompt, no close" '[ $rc -eq 4 ] && outline "BLOCKED: the Codex tab ended during the review" && [ "$(cnt "^agent prompt")" = 0 ] && [ "$(cnt "^tab close")" = 0 ]'
new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; touch "$S/prompt_hang"; t0=$SECONDS; go
check "C25 prompt never returns, tab gone: exit 4 within 5 s, the tab ended, no answer file, no ERROR line, one agent read" '[ $rc -eq 4 ] && [ $((SECONDS - t0)) -lt 5 ] && outline "BLOCKED: the Codex tab ended during the review" && [ ! -s "$af" ] && ! outhas "ERROR:" && [ "$(cnt "^agent read")" = 1 ]'
new; touch "$S/notready" "$S/wait_hang"; t0=$SECONDS; go
check "C26 agent wait never returns, tab gone: exit 4 within 5 s, the tab ended, no prompt" '[ $rc -eq 4 ] && [ $((SECONDS - t0)) -lt 5 ] && outline "BLOCKED: the Codex tab ended during the review" && [ "$(cnt "^agent prompt")" = 0 ] && [ ! -s "$af" ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
rec 'ST-ADVISOR-BEGIN-@N@
{"verdict":"APPROVED","summary":"use `x` and \"y\" and \\z","findings":[]}
ST-ADVISOR-END-@N@' > "$S/rollout.tpl"
go
l1want='{"verdict":"APPROVED","summary":"use `x` and \"y\" and \\z","findings":[]}'
check "L1 answer with backticks, quotes and a backslash: exit 0, codex: tab st-codex-t1, answer file equals the middle line byte for byte, parses as JSON" '[ $rc -eq 0 ] && outline "codex: tab st-codex-t1" && printf "%s" "$l1want" | cmp -s - "$af" && python3 -I -c "import json,sys; json.load(open(sys.argv[1]))" "$af"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
{ rec 'ST-ADVISOR-BEGIN-@N@
{"verdict":"APPROVED","summary":"this review Y","findings":[]}
ST-ADVISOR-END-@N@'; usermsg "Read the review request in $tmp/later-prompt.txt and follow it. Change no file."; rec 'ST-ADVISOR-BEGIN-bbbbbbbbbbbb
{"verdict":"REVISE","summary":"other Z","findings":[]}
ST-ADVISOR-END-bbbbbbbbbbbb'; } > "$S/rollout.tpl"
go
l2want='{"verdict":"APPROVED","summary":"this review Y","findings":[]}'
check "L2 T-A9 a later request and answer (nonce bbbbbbbbbbbb) after this review's in one log: exit 0, answer file is this review's answer Y" '[ $rc -eq 0 ] && printf "%s" "$l2want" | cmp -s - "$af"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
rec 'ST-ADVISOR-BEGIN-@N@
{"verdict":"APPROVED",
"summary":"fine","findings":
[]}
ST-ADVISOR-END-@N@' > "$S/rollout.tpl"
go
l3want=$'{"verdict":"APPROVED",\n"summary":"fine","findings":\n[]}'
check "L3 answer JSON on 3 lines between the markers: exit 0, answer file holds the 3 lines joined with newlines, unchanged" '[ $rc -eq 0 ] && printf "%s" "$l3want" | cmp -s - "$af"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
rec 'ST-ADVISOR-BEGIN-@N@
{"verdict":"REVISE","summary":"plain","findings":[]}
ST-ADVISOR-END-@N@' > "$S/rollout.tpl"
go
l3p='{"verdict":"REVISE","summary":"plain","findings":[]}'
check "L3 one-line answer between the markers: exit 0, answer file equals the line byte for byte, parses as JSON" '[ $rc -eq 0 ] && printf "%s" "$l3p" | cmp -s - "$af" && python3 -I -c "import json,sys; json.load(open(sys.argv[1]))" "$af"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; touch "$S/nolog"; go
check "L4 no session log: exit 6, codex: no session log, no answer file, 15 sleep 1 calls" '[ $rc -eq 6 ] && outline "codex: no session log" && [ ! -e "$af" ] && [ "$(sleeps)" = 15 ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings; touch "$S/oldlog"; go
check "L5 log older than the prompt file: exit 6, codex: no session log, no answer file, 15 sleep 1 calls" '[ $rc -eq 6 ] && outline "codex: no session log" && [ ! -e "$af" ] && [ "$(sleeps)" = 15 ] && [ -n "$(find "$CODEX_HOME" -name "rollout-*.jsonl")" ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
{ rec 'ST-ADVISOR-BEGIN-@N@
{"verdict":"APPROVED","summary":"cut line","findings":[]}
ST-ADVISOR-END-@N@'; printf '%s' '{"type":"event_ms'; } > "$S/rollout.tpl"
go
l6want='{"verdict":"APPROVED","summary":"cut line","findings":[]}'
check "L6 last line of the log cut after this review's record: exit 0, answer read" '[ $rc -eq 0 ] && outline "codex: tab st-codex-t1" && printf "%s" "$l6want" | cmp -s - "$af"'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
rec 'ST-ADVISOR-BEGIN-@N@
{"verdict":"APPROVED","summary":"late","findings":[]}
ST-ADVISOR-END-@N@' > "$S/rollout.tpl"
touch "$S/late"; go
l7want='{"verdict":"APPROVED","summary":"late","findings":[]}'
check "L7 log written by the 2nd sleep 1 call: exit 0, answer read, 2 sleep 1 calls" '[ $rc -eq 0 ] && printf "%s" "$l7want" | cmp -s - "$af" && [ "$(sleeps)" = 2 ]'

new; touch "$S/nolog"; go
check "L8 new tab, marker lines on the screen, no log: exit 6, codex: no session log, no agent read call, no answer file" 'grep -qF "ST-ADVISOR-END-" "$S/screen" && [ $rc -eq 6 ] && outline "codex: no session log" && [ "$(cnt "^agent read")" = 0 ] && [ ! -e "$af" ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
{ user "$pf"; aborted; } > "$S/rollout.tpl"
go
check "L9 this review's prompt then turn_aborted, no answer: exit 4, BLOCKED stopped, no sleep 1 call, no answer file" '[ $rc -eq 4 ] && outline "BLOCKED: the review was stopped in the Codex tab" && [ "$(sleeps)" = 0 ] && [ ! -e "$af" ]'

new; agent_json st-codex-t1 "$HERDR_WORKSPACE_ID"; settings
{ user "$tmp/other-prompt.txt"; aborted; } > "$S/rollout.tpl"
go
check "L10 turn_aborted after another review's prompt: exit 6, codex: no session log, 15 sleep 1 calls" '[ $rc -eq 6 ] && outline "codex: no session log" && [ "$(sleeps)" = 15 ]'

opened; go
check "C22 marker holds a live pid during the prompt and is gone after exit" '[ -e "$S/marker_live" ] && [ ! -e "$tabs/st-codex-t1.review" ]'
check "C24 open tab: one agent read of the input box, before /clear, none after the request" '[ "$(cnt "^agent read")" = 1 ] && [ "$(cnt "^agent read st-codex-t1 --source recent-unwrapped --lines 20 --format ansi\$")" = 1 ] && [ "$(cnt "$clr")" = 1 ] && [ "$(at "^agent read")" -lt "$(at "$clr")" ]'
check "T-A1 open tab with an empty box: one /clear, no --wait, before the request, exit 0" '[ $rc -eq 0 ] && [ "$(cnt "/clear")" = 1 ] && [ "$(cnt "$clr")" = 1 ] && [ "$(cnt "$req")" = 1 ] && [ "$(at "$clr")" -lt "$(at "$req")" ]'
check "T-A10 fresh chat: codex: session with the thread id of the log, then codex: tab last" '[ $rc -eq 0 ] && [ "$(tail -n2 <<<"$out")" = "$(printf "codex: session %s\ncodex: tab st-codex-t1" "$SID")" ]'
good=$out

opened; touch "$S/badid"; go
check "T-A11 thread id that is no UUID: exit 0, codex: tab, no codex: session line (T-A10 has one)" '[ $rc -eq 0 ] && outline "codex: tab st-codex-t1" && ! outhas "codex: session" && grep -q "^codex: session " <<<"$good"'

opened; touch "$S/noid"; go
check "T-A11 record with no thread_id: exit 0, codex: tab, no codex: session line" '[ $rc -eq 0 ] && outline "codex: tab st-codex-t1" && ! outhas "codex: session" && grep -q "\"UserMessage\"" "$CODEX_HOME"/sessions/2026/11/09/rollout-*.jsonl && ! grep -q thread_id "$CODEX_HOME"/sessions/2026/11/09/rollout-*.jsonl'

new; go
check "T-A2 new tab: no /clear, no agent read, exit 0, codex: session line, marker live during the request" '[ $rc -eq 0 ] && [ "$(cnt "/clear")" = 0 ] && [ "$(cnt "^agent read")" = 0 ] && outline "codex: session $SID" && [ -e "$S/marker_live" ]'

opened; touch "$S/clear_err"; go
check "T-A3 /clear fails: exit 1, ERROR, no request sent, no marker" '[ $rc -eq 1 ] && outhas "ERROR:" && [ "$(cnt "$clr")" = 1 ] && [ "$(cnt "$req")" = 0 ] && nomark'

busy() { check "T-A4 open tab, $1: exit 3, codex: tab in use, one agent read, nothing typed, no marker" '[ $rc -eq 3 ] && outline "codex: tab in use" && [ "$(cnt "^agent read")" = 1 ] && ! grep -qvE "^agent (list|get|read)( |\$)" "$S/log.txt" && nomark'; }
opened; screen "${box}please look at this"; go; busy "a draft"
opened; screen "$box "; go; busy "a draft of one blank"
opened; screen "${box}please look at this$hint"; go; busy "a draft with the dim hint after it"
opened; screen "$box"$'\e[2m\e[0m'"${ink}please look at this"; go; busy "a draft after a dim code that ended"
opened; screen "$box"$'\e[2m\e[22m'"${ink}please look at this"; go; busy "a draft after a dim code that ESC[22m ended"
opened; screen "$box"$'\e[2m\e[22;39m'"${ink}please look at this"; go; busy "a draft after a dim code that ESC[22;39m ended"
opened; screen "$box"$'\e[2m\e[39;22m'"${ink}please look at this"; go; busy "a draft after a dim code that ESC[39;22m ended"
opened; screen $'\e[0m\e[1m\e[22;39m'"${ink}› $hint"; go; busy "a marker whose bold code ended"
opened; screen "$box"$'\e[2m\e[4m'"${ink}please look at this"; go; busy "dim text with a style that is no color"
opened; screen $'\e[0m'"${ink}› "$'\e[0m\e[2m'"${ink}Type a name and press Enter"$'\e[0m'; go; busy "an empty text dialog, the marker is not bold"
opened; screen "$box$hint" $'\e[0m'"${ink}› "$'\e[0m\e[2m'"${ink}Type a name and press Enter"$'\e[0m'; go; busy "the empty box above an empty text dialog, the marker is not bold"
opened; screen "  Press $box$hint"; go; busy "a bold › only in the middle of a line"
opened; screen "${box}1. Use current Git worktree"; go; busy "a menu line"
opened; screen ''; go; busy "no › line"
opened; touch "$S/read_err"; go; busy "a failed read"

empty() { check "T-A4b open tab, $1: one /clear, request sent, exit 0" '[ $rc -eq 0 ] && [ "$(cnt "$clr")" = 1 ] && [ "$(cnt "$req")" = 1 ]'; }
opened; screen "${box}⠋ $hint"; go; empty "a braille dot before the hint"
opened; screen "${box}please look at this" '' "$box$hint"; go; empty "an old message line above the empty box"
opened; screen "${box/›/»}$hint"; go; empty "an empty box with » (effort ultra)"

for st in working blocked; do
  opened; echo $st > "$S/status_after_clear"; go
  check "T-A4c tab $st after /clear: one /clear, exit 3, codex: tab in use, no request sent, no marker at any time" '[ $rc -eq 3 ] && outline "codex: tab in use" && [ "$(cnt "$clr")" = 1 ] && [ "$(cnt "$req")" = 0 ] && nomark'
done

old() { check "$1: exit 7, codex: old session, no answer file" '[ $rc -eq 7 ] && outline "codex: old session" && [ ! -e "$af" ]'; }
opened; touch "$S/keep"; go; old "T-A5 /clear starts no new chat"
opened; touch "$S/draft"; go; old "T-A6 a draft sent with /clear comes first, the request second"
opened; touch "$S/glued"; go; old "T-A7 a draft, /clear and the request in one message"
new; touch "$S/tail"; go; old "T-A7 new tab, more text after the request in one message"
new; touch "$S/pieces"; go; old "T-A7 the request and more text as two text pieces of one UserMessage"
opened; touch "$S/noitem"; go; old "T-A8 no UserMessage item in the log"
prior() {
  opened
  mine=$(<"$S/rollout.tpl")
  { user "$tmp/earlier-prompt.txt"; "$@"; usermsg "Read the review request in $pf and follow it. Change no file."; printf '%s\n' "$mine"; } > "$S/rollout.tpl"
  go
}
prior rec "another answer"; old "T-A8b a turn with no UserMessage item ended (task_complete) before this request"
prior aborted; old "T-A8c a turn with no UserMessage item ended (turn_aborted) before this request"
for end in 'rec "no answer yet"' aborted; do
  opened
  mine=$(<"$S/rollout.tpl")
  { eval "$end"; printf '%s\n' "$mine"; } > "$S/rollout.tpl"
  go
  check "T-A8d a turn ended (${end%% *}) after this request's UserMessage and before the answer: exit 0, this answer and session" '[ $rc -eq 0 ] && grep -qF "\"fine\"" "$af" && outline "codex: session $SID"'
done

opened; echo 'for d in "$CODEX_HOME/sessions" "$CODEX_HOME/sessions/2026/11/09/x"; do mkdir -p "$d"; sed "s/@T@/01a2a8ae-0000-7000-8000-00000000000f/" "$EARLIER" > "$d/rollout-old.jsonl"; done' > "$S/on_prompt"; go
check "T-A12 an old log read before this one and one read after it: exit 0, this answer, this session only" '[ $rc -eq 0 ] && grep -qF "\"fine\"" "$af" && [ "$(grep "^codex: session" <<<"$out")" = "codex: session $SID" ]'

check "C8 exactly 3 tab close lines in the whole file run, from C27, C28 and C29" 'grep -q "^agent prompt" "$ALLLOG" && [ "$(grep -c "^tab close" "$ALLLOG")" = 3 ]'
check "C22 marker gone after every case of this file" '[ "$left" = 0 ]'

exit $fail
