#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
die() { echo "$1" >&2; exit "${2:-1}"; }
[ $# -ge 4 ] && [[ $1 =~ ^[a-z][a-z0-9_-]{0,31}$ ]] || die "usage: st-codex-agent.sh <tab name> <prompt file> <answer file> <state dir> [-m <model>] [-c <key=value>]" 2
name=$1 pf=$2 af=$3 tabs=$4
shift 4
root=$(pwd -P)
ws=$HERDR_WORKSPACE_ID

jget() {
  python3 -I -c '
import json, sys
for l in sys.stdin:
    try:
        d = json.loads(l)
    except ValueError:
        continue
    if not isinstance(d, dict):
        continue
    for k in sys.argv[1:]:
        d = d.get(k) if isinstance(d, dict) else None
    print(d if isinstance(d, str) else "")
    break' "$@"
}
hd() { out=$(herdr "$@" 2>&1) || die "ERROR: $(head -n1 <<<"$out")"; }
idle() {
  hd agent get "$name"
  case $(jget result agent agent_status <<<"$out") in working|blocked) die "codex: tab in use" 3 ;; esac
}
# ponytail: polls agent get every 2 s, so a closed tab is seen up to 2 s late; use a herdr event if herdr adds one
hw() {
  local f p r
  f=$(mktemp) || die "ERROR: cannot make a temp file"
  herdr "$@" > "$f" 2>&1 &
  p=$!
  while kill -0 $p 2>/dev/null; do
    sleep 2
    [ "$(herdr agent get "$name" 2>&1 | jget error code)" = agent_not_found ] && kill $p 2>/dev/null && break
  done
  wait $p
  r=$?
  out=$(<"$f")
  rm -f "$f"
  return $r
}
# ponytail: a pid reused after a kill looks like a live review, store the start time too if that bites
mark() {
  trap 'rm -f "$tabs/$name.review"' EXIT
  (umask 077; mkdir -p "$tabs" && echo $$ > "$tabs/$name.review") || die "ERROR: cannot write $tabs/$name.review"
}
ended() {
  herdr agent get "$name" >/dev/null 2>&1 || die "BLOCKED: the Codex tab ended during the review" 4
  die "BLOCKED: the Codex tab failed during the review: $(head -n1 <<<"$out")" 4
}

hd agent list
tab=$(python3 -I -c '
import json, sys
for a in json.loads(sys.stdin.read())["result"]["agents"]:
    if a.get("name") == sys.argv[1]:
        if a.get("workspace_id") != sys.argv[2] or a.get("cwd") != sys.argv[3]:
            sys.exit(5)
        print(a.get("tab_id", ""))' "$name" "$ws" "$root" <<<"$out")
rc=$?
[ $rc = 5 ] && die "codex: tab name $name in use elsewhere" 5
[ $rc = 0 ] || die "ERROR: $(head -n1 <<<"$out")"

if [ -n "$tab" ]; then
  have=$(cat "$tabs/$name" 2>/dev/null)
  if [ "$have" != "$(printf '%s\n' "$tab" "$@")" ]; then
    old="unknown settings"
    [ "$(head -n1 <<<"$have")" = "$tab" ] && { old=$(tail -n +2 <<<"$have" | paste -sd ' '); old=${old:-Codex defaults}; }
    new="$*"
    echo "codex: the Codex tab runs with $old, advisor.json asks for ${new:-Codex defaults}. Close the tab to apply."
  fi
else
  hd tab create --workspace "$ws" --cwd "$root" --label Codex --no-focus
  made=$(jget result tab tab_id <<<"$out")
  [[ $made =~ ^[A-Za-z0-9][A-Za-z0-9:_-]*$ ]] || die "ERROR: bad tab id from herdr: $made"
  pane=$(jget result root_pane pane_id <<<"$out")
  got=$(jget result tab workspace_id <<<"$out")
  # ponytail: the log grows by one line per new Codex tab, cap it if it ever gets large
  (umask 077; mkdir -p "$tabs" && echo "$(date -u +%FT%TZ) ws=$ws landed=$got tab=$made pane=${HERDR_PANE_ID:-} reply=$(head -n1 <<<"$out")" >> "$tabs/$name.log")
  if [ "$got" != "$ws" ]; then
    herdr tab close "$made" >/dev/null 2>&1 || die "ERROR: Codex tab made in workspace ${got:-unknown}, not $ws (close of tab $made failed, close it by hand)"
    die "ERROR: Codex tab made in workspace ${got:-unknown}, not $ws (tab $made closed)"
  fi
  [ -n "$pane" ] || die "ERROR: $(head -n1 <<<"$out")"
  for i in 1 2 3 4 5 6 7 8 9 10; do
    out=$(herdr agent start "$name" --kind codex --pane "$pane" --timeout 120000 -- --no-alt-screen "$@" 2>&1) && break
    code=$(jget error code <<<"$out")
    [ "$code" = agent_not_ready ] && break
    [ "$code" = agent_pane_busy ] && [ $i -lt 10 ] || die "ERROR: $(head -n1 <<<"$out")"
    sleep 1
  done
  (umask 077; mkdir -p "$tabs" && printf '%s\n' "$made" "$@" > "$tabs/$name") || die "ERROR: cannot write $tabs/$name"
  [ "$code" = agent_not_ready ] && { mark; hw agent wait "$name" --until idle --until done || ended; }
fi

before=$(snap) || die "ERROR: cannot read git status in $root"
printf '%s\n' "$before" > "$af.before" || die "ERROR: cannot write $af.before"
idle
# ponytail: a user who types between the input check and the review prompt still mixes into it, the log check then ends it as an old chat; lock the input if herdr adds that
if [ -n "$tab" ]; then
  out=$(herdr agent read "$name" --source recent-unwrapped --lines 20 --format ansi 2>/dev/null) && python3 -I -c '
import re, sys
c, on, b = r"\x1b\[[\d;:]*m", r"\x1b\[[34](?:\d|8;5;\d+|8;2(?:;\d+){3})m", r"\s\u2800-\u28ff"
box = re.findall(rf"(?m)^(?:{c})*[›»].*", sys.stdin.read())
sys.exit(not box or not re.match(rf"(?:{c})*\x1b\[1m(?:{on})*[›»](?:{c}|[{b}])*\x1b\[2m(?:{on}|[{b}])*[^{b}\x1b]", box[-1]))' <<<"$out" || die "codex: tab in use" 3
  hd agent prompt "$name" /clear
  idle
fi
mark

nonce=$(od -An -N6 -tx1 /dev/urandom | tr -d ' \n')
[[ $nonce =~ ^[0-9a-f]{12}$ ]] || die "ERROR: no nonce"
printf '%s\n' "The project root is $root. Read every path above relative to it." \
  'The JSON object has the keys verdict ("APPROVED", "REVISE" or "BLOCKED"), summary (a string) and findings (a list of objects with the string keys claim, evidence, location and severity, severity one of "CRITICAL", "HIGH", "MEDIUM", "LOW").' \
  "Print the line ST-ADVISOR-BEGIN-$nonce alone, then the JSON object on one line, then the line ST-ADVISOR-END-$nonce alone. Print nothing after the end line." >> "$pf" || die "ERROR: cannot write $pf"
hw agent prompt "$name" "Read the review request in $pf and follow it. Change no file." --wait --until done --until idle
prc=$?
rm -f "$tabs/$name.review"
after=$(snap) || die "BLOCKED: cannot read git status in $root" 4
[ "$before" = "$after" ] || die "BLOCKED: Codex changed files during the review: $(snapdiff "$before" "$after")" 4
[ $prc = 0 ] || {
  [ "$(jget error code <<<"$out")" = agent_blocked ] && die "codex: tab in use" 3
  ended
}

# ponytail: fixed 15 tries for the log to show the answer, raise it if quickstart L3 measures a longer lag
for _ in {1..15}; do
  python3 -I -c '
import glob, json, os, re, sys
root, pf, n, af = sys.argv[1:]
t0 = os.stat(pf).st_mtime_ns
ask = "Read the review request in " + pf + " and follow it."
best = None
stop = False
for p in glob.glob(os.path.join(glob.escape(root), "**", "rollout-*.jsonl"), recursive=True):
    asked = False
    first = sid = None
    try:
        if os.stat(p).st_mtime_ns < t0:
            continue
        with open(p, encoding="utf-8", errors="replace") as f:
            for l in f:
                try:
                    d = json.loads(l)
                except (ValueError, RecursionError):
                    continue
                q = d.get("payload") if isinstance(d, dict) else None
                if not isinstance(q, dict):
                    continue
                if first is None and d.get("type") == "event_msg" and q.get("type") in ("task_complete", "turn_aborted"):
                    first = ""
                m = q.get("last_agent_message")
                if d.get("type") == "event_msg" and q.get("type") == "task_complete" and isinstance(m, str):
                    ls = m.split("\n")
                    k = [x.rstrip(" \r") for x in ls]
                    e = max((i for i, x in enumerate(k) if x == "ST-ADVISOR-END-" + n), default=-1)
                    b = max((i for i, x in enumerate(k[:e]) if x == "ST-ADVISOR-BEGIN-" + n), default=-1) if e > 0 else -1
                    if b >= 0:
                        best = "\n".join(ls[b + 1:e]), first, sid
                elif first is None and d.get("type") == "event_msg" and q.get("type") == "item_completed" and isinstance(q.get("item"), dict) and q["item"].get("type") == "UserMessage":
                    c = q["item"].get("content")
                    first = "".join(x["text"] for x in (c if isinstance(c, list) else []) if isinstance(x, dict) and isinstance(x.get("text"), str))
                    sid = q.get("thread_id")
                elif d.get("type") == "response_item" and q.get("type") == "message" and q.get("role") == "user" and isinstance(q.get("content"), list):
                    asked = asked or any(isinstance(c, dict) and isinstance(c.get("text"), str) and ask in c["text"] for c in q["content"])
                elif asked and d.get("type") == "event_msg" and q.get("type") == "turn_aborted":
                    stop = True
    except OSError:
        continue
if best is not None:
    text, first, sid = best
    if first != ask + " Change no file.":
        sys.exit(3)
    with open(af, "w", encoding="utf-8", newline="") as f:
        f.write(text)
    if re.fullmatch("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}", str(sid)):
        print("codex: session " + sid)
    sys.exit(0)
sys.exit(2 if stop else 1)' "${CODEX_HOME:-$HOME/.codex}/sessions" "$pf" "$nonce" "$af"
  case $? in
    0) echo "codex: tab $name"; exit 0 ;;
    2) die "BLOCKED: the review was stopped in the Codex tab" 4 ;;
    3) die "codex: old session" 7 ;;
  esac
  sleep 1
done
die "codex: no session log" 6
