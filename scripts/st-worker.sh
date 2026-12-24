#!/usr/bin/env bash
set -euo pipefail
usage() { echo "usage: st-worker.sh start <id> --task <file> --test <cmd> --lane <text> --roster <file> [--machine <m> --repo <path>] [--model <name>] [--autonomous [--push]] [--project <p>] [--env <e>] [--issue <n> [--issue-task]] | adopt <id> --pane <pane id> --roster <file> [--machine <m>] [--autonomous --task <file> --test <cmd>] | goal <id> --test <cmd> [--machine <m>] | resend <id> [--machine <m>] [--record <file>] | followup <id> --task <file> --test <cmd> [--machine <m>] | wait <id> [--machine <m>] [--beat <file>] [--deadline <epoch>] | answer <id> [--machine <m>] [--screen <hash>] [--record <file>] --keys <key>... | --text <text> | result <id> [--machine <m>] | close <id> [--machine <m>] | list [--machine <m>] | headless <id> --task <file> --test <cmd> [--model <name>] | approve <id> --request <rid> --input-hash <hash> --record <file> [--machine <m>] | pass <id> --request <rid> [--record <file>] [--machine <m>] | autonomous-on | autonomous-off [--roster <file>] | watch [--pr] --roster <file> | stale <beat file>..." >&2; exit 2; }
fail() { echo "$1" >&2; exit 1; }
[ $# -gt 0 ] || usage
cmd=$1; shift
case $cmd in
  stale)
    [ $# -gt 0 ] || usage
    bound=660 # ponytail: fixed 660 s stale bound from T001 (550 s longest monitor call plus two 40 s gaps, rounded up to a minute), raise it if a monitor call or gap grows (research.md R6)
    rc=0 now=$(date +%s)
    for f; do
      if a=$(date -r "$f" +%s 2>/dev/null); then
        a=$((now - a))
        [ "$a" -gt "$bound" ] || continue
      else
        a=-
      fi
      printf 'stale\t%s\t%s\n' "$f" "$a"
      rc=4
    done
    exit "$rc"
    ;;
  start | adopt | goal | resend | followup | wait | answer | result | close | headless | approve | pass) [ $# -gt 0 ] || usage; id=$1; shift ;;
  list | autonomous-off | watch) ;;
  autonomous-on) [ $# = 0 ] || usage ;;
  *) usage ;;
esac
m= repo= auto= apush= itask= pr=
unset proj envn issue bf record scr apane dl
while [ $# -gt 0 ]; do
  case "$cmd $1" in
    "start --autonomous" | "adopt --autonomous") auto=1; shift; continue ;;
    "start --issue-task") itask=1; shift; continue ;;
    "start --push") apush=1; shift; continue ;;
    "watch --pr") pr=1; shift; continue ;;
  esac
  [ $# -ge 2 ] || usage
  case "$cmd $1" in
    "start --task" | "followup --task" | "headless --task" | "adopt --task") task=$2 ;;
    "adopt --pane")
      [[ $2 =~ ^[A-Za-z0-9][A-Za-z0-9:_-]{0,63}$ ]] || usage
      apane=$2
      ;;
    "start --test" | "goal --test" | "followup --test" | "headless --test" | "adopt --test") test=$2 ;;
    "start --lane") lane=$2 ;;
    "start --roster" | "adopt --roster" | "autonomous-off --roster" | "watch --roster") roster=$2 ;;
    "approve --request" | "pass --request") rid=$2 ;;
    "approve --record" | "answer --record" | "resend --record" | "pass --record") record=$2 ;;
    "wait --beat") bf=$2 ;;
    "wait --deadline")
      [[ $2 =~ ^[0-9]{1,18}$ ]] || usage
      dl=$2
      ;;
    "approve --input-hash")
      [[ $2 =~ ^[0-9a-f]{64}$ ]] || usage
      ihash=$2
      ;;
    "start --repo") repo=$2 ;;
    "start --project") proj=$2 ;;
    "start --env") envn=$2 ;;
    "start --issue") issue=$2 ;;
    "start --model" | "headless --model")
      [ -z "${model+x}" ] && [ -n "$2" ] || usage
      model=$2
      ;;
    "headless --machine" | "autonomous-off --machine" | "watch --machine") usage ;;
    *" --machine") m=$2 ;;
    "answer --text") text=$2 ;;
    "answer --screen")
      [[ $2 =~ ^[0-9a-f]{12}$ ]] || usage
      scr=$2
      ;;
    "answer --keys")
      keys=("${@:2}")
      break
      ;;
    *) usage ;;
  esac
  shift 2
done
case $cmd in
  start) [ -n "${task+x}" ] && [ -n "${test+x}" ] && [ -n "${lane+x}" ] && [ -n "${roster+x}" ] && { [ -z "$repo" ] || [ -n "$m" ]; } && { [ -z "$itask" ] || [ -n "${issue+x}" ]; } || usage ;;
  adopt) [ -n "${apane+x}" ] && [ -n "${roster+x}" ] && [ "$auto" = "${task+1}" ] && [ "$auto" = "${test+1}" ] || usage ;;
  goal) [ -n "${test+x}" ] || usage ;;
  headless | followup) [ -n "${task+x}" ] && [ -n "${test+x}" ] || usage ;;
  answer) [ "${text+x}${keys+x}" = x ] || usage ;;
  approve) [ -n "${rid+x}" ] && [ -n "${record+x}" ] && [ -n "${ihash+x}" ] || usage ;;
  pass) [ -n "${rid+x}" ] || usage ;;
  watch) [ -n "${roster+x}" ] || usage ;;
esac
[ -z "$apush" ] || [ -n "$auto" ] || fail "--push needs --autonomous."
for v in ${text+"$text"} ${keys+"${keys[@]}"}; do [[ $v != -* ]] || { echo 'Answer values must not start with -.' >&2; exit 2; }; done

N=
if [ "$cmd" != list ] && [ "$cmd" != autonomous-off ] && [ "$cmd" != autonomous-on ] && [ "$cmd" != watch ]; then
  [[ $id =~ ^[A-Za-z0-9][A-Za-z0-9-]{0,24}$ ]] || fail "Task id must be letters, digits or dash, start with a letter or digit, and be at most 25 characters."
  N=worker-${id,,}
fi
if [ "$cmd" = approve ] || [ "$cmd" = pass ] || [ "$cmd" = autonomous-off ] || [ "$cmd" = autonomous-on ] || [ "$cmd" = adopt ] || [ -n "$auto" ]; then
  python3 "$(cd "$(dirname "$0")/.." && pwd)/hooks/st-approve.py" --worker 2>/dev/null && c=0 || c=$?
  [ "$c" = 3 ] || fail "Run this from the orchestrator's checkout, not a worker worktree."
  d=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) && MAIN=$(dirname "$d") || MAIN=
  SID=${CLAUDE_CODE_SESSION_ID:-}
  D=$MAIN/.stratum/autonomous
  [ "$cmd" = autonomous-on ] || { [ "$cmd" = adopt ] && [ -z "$auto" ]; } || { [[ $SID =~ ^[A-Za-z0-9-]+$ ]] && { [ "$cmd" = autonomous-off ] || { [ -n "$MAIN" ] && [ -d "$D" ] && [ ! -L "$D" ] && [ -f "$D/$SID" ] && [ ! -L "$D/$SID" ]; }; }; } || fail "Autonomous build mode is off for this session."
fi
if [ "$cmd" = approve ] || [ "$cmd" = pass ]; then
  [[ $rid =~ ^[0-9]+-[0-9]+$ ]] || fail "No request $rid for $N."
fi
if [ "$cmd" = start ] || [ "$cmd" = followup ] || [ "$cmd" = headless ] || [ -n "$auto" ]; then
  [ -f "$task" ] && [ -s "$task" ] || fail "Task file not found or empty: $task"
fi
if [ "$cmd" = start ] || [ "$cmd" = goal ] || [ "$cmd" = followup ] || [ "$cmd" = headless ] || { [ "$cmd" = adopt ] && [ -n "$auto" ]; }; then
  [[ -n $test && $test != *$'\n'* && $test != *[\(\)]* ]] || fail "Test command must be one line with no ( or )."
fi
[ "$cmd" != headless ] || [[ $test != *\** ]] || fail "Test command must not contain * for headless."
# ponytail: the token rule does not check git ref rules (a part ending in "." or ".lock"), git refuses those at worktree add before anything is made, check with git check-ref-format if a refusal confuses users
for v in ${proj+"$proj"} ${envn+"$envn"} ${issue+"$issue"}; do [[ ${v,,} =~ ^[a-z0-9][a-z0-9._-]*$ && $v != *..* ]] || fail "Name part $v must be letters, digits, dot, underscore or dash, start with a letter or digit, and have no \"..\"."; done
if [ "$cmd" = start ] || [ "$cmd" = headless ]; then
  [ -n "${model+x}" ] || { top=$(git rev-parse --show-toplevel 2>/dev/null) && model=$(jq -r '."st-worker".model // empty' "$top/.stratum/models.json" 2>/dev/null); } || model=
  [ -z "$model" ] || [[ $model =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || fail "Model must be one token of letters, digits, dot, underscore or dash, starting with a letter or digit."
fi
if [ "$cmd" = start ] || [ "$cmd" = adopt ]; then
  [ "$cmd" = adopt ] || [[ -n $lane && $lane != *$'\n'* ]] || fail "Lane must be one line."
  [ -f "$roster" ] || fail "Roster has no line for $N."
  R=() n=0 own= orepo= obr= omach=
  while IFS= read -r l || [ -n "$l" ]; do
    n=$((n + 1))
    [ -n "$l" ] || continue
    t=${l//[!$'\t']/}
    IFS=$'\t' read -r -a f <<<"$l"
    { { [ ${#t} = 3 ] && [ ${#f[@]} = 4 ]; } || { [ ${#t} = 4 ] && [ ${#f[@]} = 5 ]; }; } && [[ ${f[0]} == worker-* ]] || fail "Roster line $n must be: name, machine, branch, task, split by TAB."
    [ "${f[0]}" != "$N" ] || { own=1; orepo=${f[4]:-}; obr=${f[2]}; omach=${f[1]}; }
    R+=("${f[@]:0:4}")
  done <"$roster"
  [ -n "$own" ] || fail "Roster has no line for $N."
  [ "$cmd" = start ] || [ "$omach" = "${m:-local}" ] || fail "Roster row for $N names machine $omach."
  [ "$cmd" = start ] || repo=$orepo
  [ -z "$auto" ] || [ -z "$m" ] || { [ -n "$orepo" ] && [ "$orepo" = "$repo" ]; } || fail "Roster row for $N needs the repo path as a fifth field."
fi
goalp() {
  P="/goal Condition, judged only on what this conversation shows after this /goal was set: \`$test\` exits 0, the change is committed on branch $1, result.md is written, and each task of the newest round of brief.md is done or is named on the Open line of result.md as given to the orchestrator by brief.md. The newest round runs from the first line of brief.md to the next line that starts with \`## Round \` or \`# Brief:\`, or to the end of the file; tasks of earlier rounds do not count. Start step, not part of the condition: read brief.md in this folder first and follow it."
  [ ${#P} -le 4000 ] || fail "The /goal prompt is over 4000 characters."
}
[ "$cmd" = headless ] || [ "$cmd" = autonomous-off ] || [ "$cmd" = autonomous-on ] || [ -n "$m" ] || { [ "${HERDR_ENV:-}" = 1 ] && { [ "$cmd" != start ] || [ -n "${HERDR_WORKSPACE_ID:-}" ]; }; } || fail "Not inside a herdr pane. Run it from a herdr pane, or name a --machine."
[ "$cmd" != start ] || [ -z "$m" ] || [[ $repo == [/~]* ]] || fail "A saved machine needs --repo <path> starting with / or ~."

beat() { [ -z "${bf+x}" ] || touch -- "$bf" 2>/dev/null || fail "Cannot write the beat file $bf."; }
beat
H=(herdr)
WS= TAB= PANE= BR= WT= S= Q=
e=$(mktemp)
t=$(mktemp)
exec 4>&1
trap 'rm -f "$e" "$t"' EXIT
if [ -n "$m" ]; then
  ms=$(herdr machine list --json 2>"$e") || { msg=$(head -1 "$e"); fail "${msg:-herdr machine list failed.}"; }
  target=$(jq -r --arg m "$m" 'first(.[] | select(.label == $m or .id == $m) | .target) // empty' <<<"$ms" 2>/dev/null) || fail "herdr machine list gave no machine list."
  [ -n "$target" ] || fail "Unknown machine: $m. Saved: $(jq -r 'map(.label) | join(", ")' <<<"$ms")."
  H+=(--machine "$m")
  "${H[@]}" workspace list >/dev/null 2>"$e" || fail "Machine $m does not answer: $(head -1 "$e")"
fi

worker() { printf 'worker\t%s\t%s\t%s\t%s\t%s\t%s\n' "$N" "${m:-local}" "${TAB:--}" "${PANE:--}" "${BR:--}" "${WT:--}"; }
stop() {
  echo "stopped: $1"
  [ "$cmd" != start ] || worker
  exit 1
}
h() { r=$("${H[@]}" "$@" 2>"$e") || stop "$(head -1 "$e")"; }
sshq() { ssh -o BatchMode=yes -- "$target" "$*" 2>"$e"; }
rsh() {
  sshq "$@" && return
  local c=$?
  [ $c != 255 ] || stop "ssh to $target failed: $(head -1 "$e")" >&4
  return $c
}
rx() { if [ -n "$m" ]; then rsh "$1"; else bash -c "$1" 2>"$e"; fi; }
quote() {
  Q=$(printf %q "$1")
  Q=${Q/#\\~/\~}
}
guardjson() {
  G=$(jq -c --arg b "$1" '.commit="auto" | .branch=$b | del(.push, .pane, .url)' <(cat "$top/.stratum/git-guard.json" 2>/dev/null || echo '{}') 2>/dev/null) || stop "cannot read $top/.stratum/git-guard.json"
  [ -n "$G" ] || G=$(jq -nc --arg b "$1" '{commit:"auto",branch:$b}')
  [ -z "${2:-}" ] || G=$(jq -c '.push="auto"' <<<"$G")
}
autoentry() {
  quote "$repo"
  sshq "[ ! -L $Q/.stratum ] || { echo \"$Q/.stratum is a symlink\" >&2; exit 3; }; [ ! -L $Q/.stratum/autonomous ] || { echo \"$Q/.stratum/autonomous is a symlink\" >&2; exit 3; }; [ ! -f $Q/.stratum/autonomous ] || rm -f -- $Q/.stratum/autonomous || :; mkdir -p $Q/.stratum/autonomous 2>/dev/null; [ -d $Q/.stratum/autonomous ] || { echo \"$Q/.stratum/autonomous is not a folder\" >&2; exit 3; }; [ ! -L $Q/.stratum/autonomous/$SID ] || { echo \"$Q/.stratum/autonomous/$SID is a symlink\" >&2; exit 3; }; [ -f $Q/.stratum/autonomous/$SID ] || : > $Q/.stratum/autonomous/$SID" </dev/null || { rc=$? msg=$(head -1 "$e"); fail "cannot write .stratum/autonomous on $m: ${msg:-exit $rc}"; }
}
get() { local v; v=$(jq -er "$2" <<<"$r") || stop "no $2 in the herdr answer"; printf -v "$1" %s "$v"; }
code() { jq -r '.error.code // empty' "$e" 2>/dev/null || true; }
look() {
  h agent get "$N"
  get S .result.agent.agent_status
  get PANE .result.agent.pane_id
}
panetext() {
  echo 'pane text:'
  ! paneread || [ -z "$PT" ] || printf '%s\n' "$PT"
}
st() {
  printf 'state\t%s\t%s\t%s\n' "$1" "$N" "$PANE"
  case $1 in
    blocked)
      local d
      if [ -n "$m" ]; then d=$Q/.stratum/approve/dropped; sshq "[ -f $d ] && [ ! -L $d ] && head -c 4096 -- $d | head -n 1" >"$t"; else d=$WT/.stratum/approve/dropped; [ -f "$d" ] && [ ! -L "$d" ] && head -c 4096 -- "$d" | head -n 1 >"$t"; fi && { DL=$(LC_ALL=C tr -cd '[:print:]\t' <"$t"); printf 'dropped\t%s\n' "${DL:0:400}"; }
      ! screen || [ -n "$VIS" ] || if perm; then block; [ -z "$BM" ] || printf 'screen\t%s\n' "$SH"; elif qblock; then printf 'screen\t%s\n' "$SH"; fi
      echo 'pane text:'
      [ -z "$SC" ] || printf '%s\n' "$SC"
      ;;
    stopped | unsent | budget) panetext ;;
    stalled)
      echo 'pane text:'
      [ -z "$PT" ] || printf '%s\n' "$PT"
      ;;
  esac
}
HEAD='^([[:space:]]|│)*Do you want to (proceed|make this edit|create|allow|run)'
PERM="$HEAD|don.t ask again|tell Claude what to do differently"
paneread() { PT=$("${H[@]}" agent read "$N" --source recent-unwrapped --lines 40 2>/dev/null) && VIS= || { PT=$("${H[@]}" agent read "$N" --source visible 2>/dev/null | tail -n 40) && VIS=1; }; }
screen() { SC=; paneread || return; SC=$(sed $'s/\e\\[[0-9;]*[A-Za-z]//g' <<<"$PT"); }
digest() {
  screen || PT=
  rx "git --no-optional-locks -C $Q rev-parse HEAD; git --no-optional-locks -C $Q status --porcelain --untracked-files=all; git --no-optional-locks -C $Q diff HEAD | git hash-object --stdin; { cd $Q && git --no-optional-locks ls-files -o --exclude-standard -z | xargs -0 -r sha256sum -- 2>/dev/null; }" >"$t" || :
  D=$(printf '%s\n' "$(LC_ALL=C.UTF-8 grep -avE 'esc to interrupt|^[[:space:]]*[·✢✳*✶✻✽] [^(]*… \(([^)]* )?[0-9]+[hms]' <<<"$SC" | tr -d 0-9 | sed -E 's/^(●|⏺)/ /')" "$(cat -- "$t")" | sha256sum)
  D=${D:0:16}
}
count() { [ -f "$bf.progress" ] && [ ! -L "$bf.progress" ] && CC=$(cat -- "$bf.progress" 2>/dev/null) && [[ $CC =~ ^([0-9a-f]{16})\ ([0-9]+)$ ]]; }
putcount() {
  rm -f -- "$bf.progress" 2>/dev/null || :
  { printf '%s %s\n' "$D" "$1" >"$bf.progress"; } 2>/dev/null || fail "Cannot write the stall count file $bf.progress."
}
# ponytail: a process id that the system gave to another process counts as live, write the start time in the marker too if a worker looks held for no reason
held() { rx "g=\$(git -C $Q rev-parse --absolute-git-dir) && [ -f \"\$g/st-pr-wait\" ] && p=\$(cat -- \"\$g/st-pr-wait\") && case \$p in '' | 0* | *[!0-9]*) false ;; *) ps -p \"\$p\" >/dev/null ;; esac"; }
now() {
  local n a
  n=$(grep -aoE '/pull/[0-9]+' -- "$1" | tail -n 1) || return 0
  a=$(rx "cd $Q && bash -s -- look ${n##*/}" <"$(dirname "$0")/st-pr-loop.sh" 4>/dev/null | head -n 1) || :
  printf 'now\t%s\n' "${a:-no answer}"
}
perm() { tail -n 15 <<<"$SC" | grep -qaE "$PERM"; }
block() {
  local n w en tr
  BM= SH=
  n=$(wc -l <<<"$SC")
  w=$((n > 15 ? n - 14 : 1))
  HD=$(tail -n "+$w" <<<"$SC" | grep -naE "$HEAD" | cut -d: -f1) || :
  [[ $HD =~ ^[0-9]+$ ]] || return 0
  HD=$((HD + w - 1))
  en=$(tail -n "+$((HD + 1))" <<<"$SC" | grep -naE '^([[:space:]]|│)*(❯[[:space:]]*)?[0-9]+\.[[:space:]]' | tail -n 1 | cut -d: -f1) || :
  [ -n "$en" ] || return 0
  en=$((en + HD))
  while [ "$en" -lt "$n" ] && sed -n "$((en + 1))p" <<<"$SC" | grep -qav '^[[:space:]]*$'; do en=$((en + 1)); done
  tr=$(head -n "$((HD - 1))" <<<"$SC" | grep -naE '^(─)+[[:space:]]*$' | tail -n 1 | cut -d: -f1) || :
  if [ -n "$tr" ]; then BM=block BT=$(sed -n "$tr,${en}p" <<<"$SC"); else BM=cut BT=$SC; fi
  SH=$(sha256sum <<<"$BT")
  SH=${SH:0:12}
}
RS='^[[:space:]]*(Review your answers|Ready to submit your answers\?)[[:space:]]*$|^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$'
rsign() { grep -qaE "$RS" <<<"$1"; }
anchor() {
  awk '{ l[NR] = $0 }
    /^[[:space:]]*Review your answers[[:space:]]*$/ { h = NR; c++ }
    /Enter to select/ { a = NR }
    /^[[:space:]]*↑\/↓ to navigate( · ←\/→ to switch)? · enter to select · esc to cancel[[:space:]]*$/ && !d { a = u = NR }
    /^[[:space:]]*Ask[[:space:]].*[[:space:]]Submit[[:space:]]*$/ && l[NR - 1] ~ /^(─)+[[:space:]]*$/ { g = NR; b++ }
    /^[[:space:]]*Ready to submit your answers\?[[:space:]]*$/ { a = NR; d++ }
    END {
      if (c > 1 || d > 1) exit 1
      for (f = h + 1; h && f <= NR && l[f] !~ /^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$/; f++);
      ok = h && f < NR && l[f + 1] ~ /^([[:space:]]|❯)*2\. Cancel[[:space:]]*$/
      for (i = h + 1; ok && i <= NR; i++)
        if (l[i] ~ /^[[:space:]]*Ready to submit your answers\?[[:space:]]*$/ || i > f + 1 && l[i] ~ /^([[:space:]]|│)*(❯[[:space:]]*)?[0-9]+\.[[:space:]]/ || i < f && l[i] ~ /^([[:space:]]|│)*❯/ && l[i] !~ /^([[:space:]]|│)*❯[[:space:]]*[0-9]+\.[[:space:]]/) ok = 0
      if (ok) { print f, "review", h; exit }
      if (!a) exit 1
      r = l[a] ~ /^[[:space:]]*Ready to submit your answers\?[[:space:]]*$/
      for (i = a + 1; r && i <= NR && l[i] ~ /^[[:space:]]*$/; i++);
      if (r && l[i] !~ /^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$/) exit 1
      for (i = a + 1; !r && i <= NR; i++) if (l[i] ~ /^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$/) exit 1
      for (i = a - 1; !r && i > 1 && l[i] !~ /^([[:space:]]|│)*(❯[[:space:]]*)?[0-9]+\.[[:space:]]/; i--);
      if (!r && i > 1 && l[i] ~ /^([[:space:]]|❯)*2\. Cancel[[:space:]]*$/ && l[i - 1] ~ /^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$/) {
        if (a != u || b != 1 || g > i - 2) exit 1
        for (f = g + 1; f < i - 1; f++) if (l[f] ~ /^([[:space:]]|│)*❯/) exit 1
        print i - 1, "review", g
        exit
      }
      print a, (r ? "ready" : "question")
    }' <<<"$1"
}
qblock() {
  local en o f hd
  o=$(anchor "$SC") || return 1
  read -r en f hd <<<"$o"
  live "$en" "$SC" || return 1
  if [ "$f" = review ]; then BT=$(sed -n "$hd,$((en + 1))p" <<<"$SC"); else BT=$(head -n "$en" <<<"$SC" | tail -n 15); fi
  if [ "$f" = ready ]; then
    o=$(tail -n "+$((en + 1))" <<<"$SC" | awk '!s && /^[[:space:]]*$/ { next } /^([[:space:]]|❯)*[0-9]+\.[[:space:]]/ { s = 1; print; next } { exit }')
    [ -z "$o" ] || BT+=$'\n'$o
  fi
  SH=$(sha256sum <<<"$BT")
  SH=${SH:0:12}
}
live() { awk -v n="$1" 'NR > n && /^([[:space:]]|│)*❯/ && !/^([[:space:]]|│)*❯[[:space:]]*[0-9]+\.[[:space:]]/ { f = 1 } END { exit f }' <<<"$2"; }
field() { awk -v k="$k" '/^[[:space:]]*❯/ { o = $0 ~ ("^[[:space:]]*❯[[:space:]]*" k "[.][[:space:]]") && !/[0-9]\. Type something(\.| else\.?)[[:space:]]*$/; f = 0 } /^[[:space:]]*enter to submit · (ctrl\+g to edit in .+ · )?esc to cancel[[:space:]]*$/ { f = o } END { exit !f }' <<<"$SC"; }
readpane() { "${H[@]}" agent read "$N" --source visible >"$t" 2>/dev/null; }
unsent() { readpane && grep -a '^❯' "$t" | tail -n 1 | grep -qaE '^❯.{0,2}/goal '; }
question() {
  local a
  RV=
  readpane && ! grep -qaE "$PERM" "$t" || return 1
  a=$(anchor "$(<"$t")") || { a=$(grep -naE "$RS" "$t" | tail -n 1 | cut -d: -f1); [ -n "$a" ] && live "$a" "$(<"$t")" && RV=1; return; }
  { [[ $a != *' ready' ]] || grep -qaE '^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$' "$t"; } && live "${a%% *}" "$(<"$t")"
}
shown() {
  BM= SH=
  if screen && perm; then
    block
    [ -n "$BM" ] && live "$HD" "$SC"
  else
    question
  fi
}
push() {
  [ -n "$PANE" ] || look
  h pane send-keys "$PANE" enter
  "${H[@]}" agent wait "$N" --until working --until blocked --timeout 10000 >/dev/null 2>&1 || true # ponytail: fixed 10 s for a resent prompt to leave the input box, raise it if a live run measures a slower start
  ! unsent
}
noresult() {
  echo "no result file: $WT/result.md"
  panetext
  exit 1
}
find_worker() {
  h tab list
  local c C
  c=$(jq -er --arg n "$N" '[.result.tabs[] | select(.label == $n)] | length' <<<"$r") || stop "no .result.tabs in the herdr answer"
  if [ "$c" = 0 ]; then
    [ "$cmd" = close ] && [ -z "$m" ] && bymark || fail "No worker $N on ${m:-local}."
    quote "$WT"
    return
  fi
  [ "$c" = 1 ] || fail "More than one tab is labelled $N."
  TAB=$(jq -er --arg n "$N" 'first(.result.tabs[] | select(.label == $n) | .tab_id)' <<<"$r") && WS=$(jq -er --arg n "$N" 'first(.result.tabs[] | select(.label == $n) | .workspace_id)' <<<"$r") || fail "No worker $N on ${m:-local}."
  h pane list --workspace "$WS" # ponytail: only the first pane's cwd is used, a cd in a stopped worker's pane breaks the find, upgrade by falling back to <repo parent>/<repo name>-N
  C=$(jq -er --arg t "$TAB" 'first(.result.panes[] | select(.tab_id == $t) | .cwd)' <<<"$r") || fail "No worker $N on ${m:-local}."
  h worktree list --cwd "$C"
  pick "$C"
  [ -n "$WT" ] && [ -n "$BR" ] || fail "No worker $N on ${m:-local}."
  quote "$WT"
}
marked() {
  quote "$1/.stratum/worker"
  rx "[ -f $Q ] && [ ! -L $Q ] && head -n 1 -- $Q" >"$t" && [ "worker-$(head -n 1 "$t")" = "$N" ]
}
bymark() { # ponytail: local only, a remote close whose tab is gone is cleaned by hand, upgrade by reading the repo path from the roster
  local p
  h worktree list --cwd "$PWD"
  while IFS=$'\t' read -r -u 3 p BR; do
    marked "$p" && WT=$p && return
  done 3< <(jq -r '.result.worktrees[] | select(.is_linked_worktree == true) | [.path, .branch] | @tsv' <<<"$r" 2>/dev/null)
  BR=
  return 1
}
pick() {
  WT= BR=
  BR=$(jq -er --arg c "$1" 'first(.result.worktrees[] | select(.path == $c and .is_linked_worktree == true) | .branch)' <<<"$r" 2>/dev/null) && WT=$1 || BR=
  [ -z "$WT" ] || marked "$WT" || WT= BR=
  [ -n "$WT" ] || { WT=$(jq -er --arg n "$N" 'first(.result.worktrees[] | select(.branch == $n) | .path)' <<<"$r" 2>/dev/null) && BR=$N; } || WT=
}
ownbr() {
  local g
  rx "[ -f $Q/.stratum/git-guard.json ] && [ ! -L $Q/.stratum/git-guard.json ] && cat -- $Q/.stratum/git-guard.json" >"$t" || :
  g=$(jq -r '.branch | strings' "$t" 2>/dev/null) || g=
  [ -n "$g" ] || fail "Worker $N has no branch in .stratum/git-guard.json. $1 refused."
  [ "$g" = "$BR" ] || fail "Worker $N is on branch $BR, not its branch $g. $1 refused."
}
rec() { [ -z "${record+x}" ] || { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$N" "tab $N" "$@" >>"$record"; } 2>/dev/null || fail "Sent, but cannot write the record file $record."; }
render() { python3 "$(cd "$(dirname "$0")/.." && pwd)/hooks/st-approve.py" --render "$1"; }
owns() { awk 'f && (/^[[:space:]]*$/ || /^[[:space:]]*- \[/) { exit } !f && /^[[:space:]]*Owns:/ { f = 1; sub(/.*Owns:/, "") } f { if (sub(/Test:.*/, "")) { print; exit } print }' "$task" | grep -o '`[^`]*`' | tr -d '`' || true; }
chkowns() {
  local p q l
  mapfile -t O < <(owns)
  [ ${#O[@]} != 0 ] || fail "The task has no Owns: paths. Autonomous mode needs them."
  for p in "${O[@]}"; do
    [[ -n $p && $p != *[[:space:]]* && $p != *[*?[]* && $p != /* && $p != \~* && $p != ./* && /$p/ != */../* && $p != *//* && /$p/ != */./* ]] || fail "Owns path $p must be repo-relative, with no glob."
    case /${p,,}/ in */.git/* | */.stratum/* | */.claude/* | */.githooks/* | */.husky/*) fail "Owns path $p names a protected folder." ;; esac
    q=$p
    while [[ $q == */* ]]; do
      q=${q%/*}
      l=$(git --literal-pathspecs ls-tree --full-tree "$sha" -- "$q" 2>/dev/null) || fail "Owns path $p: cannot read the base commit."
      ! grep -q '^120000 ' <<<"$l" || fail "Owns path $p: a parent folder is a symlink."
    done
  done
}
chklinks() {
  local p q w x
  for p in "${O[@]}"; do
    w= q=$p
    while [[ $q == */* ]]; do q=${q%/*}; printf -v x %q "$WT/$q"; w+=" && [ ! -L $x ]"; done
    [ -z "$w" ] || rx "${w# && }" || fail "Owns path $p: a parent folder is a symlink."
  done
}
reqid() {
  if [ -n "$m" ]; then rsh "ls -1 $Q/.stratum/approve" >"$t" || return 1; else ls -1 "$WT/.stratum/approve/" >"$t" 2>/dev/null || return 1; fi
  rq=$(grep -m1 -xE '[0-9]+-[0-9]+\.req' "$t")
}
approval() {
  local f=$WT/.stratum/approve/ in s
  reqid || return 0
  if [ -n "$m" ]; then rsh "cat -- $Q/.stratum/approve/$rq" >"$t" || return 0; f=$t; else f=$f$rq; fi
  in=$(render "$f") || return 0
  s=$(sha256sum <<<"$in")
  printf 'state\tapproval\t%s\t%s\nrequest\t%s\ntab\ttab %s\ninput\t%s\ninputhash\t%s\n' "$N" "$PANE" "${rq%.req}" "$N" "$in" "${s:0:64}"
  jq -r '(.branch | strings | "branch\t\(gsub("[[:cntrl:]]"; "?"))"), (.staged | arrays | "staged\t\(map(tostring | gsub("[[:cntrl:]]"; "?")) | join(" "))")' "$f" 2>/dev/null || true
  panetext
  exit 6
}
prompt() {
  "${H[@]}" agent prompt "$N" "$P" --wait --until working --until blocked --timeout 30000 >/dev/null 2>"$e" && return
  if [ "$(code)" != agent_blocked ]; then
    unsent || stop "$(head -1 "$e")"
    push && return
    [ "$cmd" != start ] || worker
    look
    st unsent
    exit 7
  fi
  if [ "$cmd" = start ]; then worker; else look; fi
  st blocked
  exit 4
}
brief() {
  printf '%s\n\n' "# Brief: $N" "You are worker $N, started by the Stratum orchestrator. Read this file first and follow it." "## Task $id"
  cat -- "$task"
  printf '\n%s\n\n' '## Facts'
  printf '%s\n' "- Test command: \`$test\`" "- Test lock: if your task is marked [lock], run its test command as \`bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'\`, with the plugin root of the Stratum plugin, as a Bash call with timeout 600000 ms. Never write a wait loop of your own. On \`lock: waited ... ran nothing\` (exit 75), run the same command again, at most 2 more times. A lock timeout is not a try. After the third timeout, stop and report the line." '- Files: change a file only with the Write or Edit tool, never with a shell write in Bash (`<<`, `cat >`, `tee`, `sed -i`, an echo or printf redirect).' "- Lane: $lane. If it names a skill, start it with the Skill tool. Run only task $id; skip every other task, ticked or not." "- Branch: $BR" "- Model: ${model:-default}"
  [ -n "$m" ] || printf '%s\n' "- Plugin root: $(cd "$(dirname "$0")/.." && pwd)"
  printf '%s\n' "- Your machine: ${m:-local}. \`local\` is the orchestrator's machine." "- Result file: $WT/result.md"
  [ -z "$auto" ] || printf '%s\n' "- Test command rule: in autonomous build mode the orchestrator gets only the test command of the round, the one in the /goal condition, word for word or in the test lock form above, with each \`'\` of the test command written as \`'\\''\` inside the lock form. Run it as it is, as one Bash call: add no \`cd\`, pipe, redirect, \`2>&1\` or \`| tail\`. Any other command waits for the user."
  printf '\n%s\n\n%s\n%s\n' '## Roster' '| Name | Machine | Branch | Task |' '|------|---------|--------|------|'
  printf '| %s | %s | %s | %s |\n' "${R[@]}"
  printf '\n%s\n\n' '## Team rules'
  printf '%s\n' \
    '1. Commit each finished unit yourself, exact paths only. Never commit brief.md, result.md, an .env file, a secret, a key, graphify-out/, .stratum/handoff.md, .stratum/git-guard.json, .stratum/worker or .stratum/approve/, and never write in .stratum/approve/.' \
    "2. Before you build on a teammate's work, merge its branch: \`git log <branch>\`, \`git merge <branch>\`. A teammate on another machine shares no commits with you: send it messages only, and do not build on its work." \
    '3. Ask a teammate by name: on your machine, SendMessage to its name; on another machine, `herdr --machine <label> agent prompt <name> "<text>"`, with `<label>` from `herdr machine list` on your machine.' \
    "4. Never merge into the base branch and never push. Merging a teammate's branch into your own (rule 2) is fine. When your task says to run /stratum:st-pr, run it: it pushes your branch, opens the PR, and pushes its own fixes to your branch. Those are the only pushes allowed. The orchestrator reviews every branch and is the only one who merges into the base. Run each push as a Bash command of its own, with nothing before or after it." \
    '5. Commit from the worktree root with `git add <path> <path> && git commit -m '"'"'<subject>'"'"' -m '"'"'<body>'"'"'`. Use no `cd`, no `git -C`, no pipe, no shell variable, no `$(...)`, no heredoc and no `-F` file: the orchestrator approves only this form. The message follows `agents/st-git.md` step 6 in the Stratum plugin, with no `Co-Authored-By`. Run `git status --short` first: if a file outside this commit is already staged, end the command with ` -- <path> <path>`, the same paths, so that file stays out. Only to finish a merge of rule 2, leave that end out: git refuses it there. For a deleted or renamed file, or a path with special characters, follow `skills/st/commit.md` in the plugin. After the commit, check its files with `git log -1 --name-status`.'
  printf '\n%s\n\n%s\n%s\n' '## Questions' 'Ask a question only with the AskUserQuestion tool, then wait for the answer. Do not ask in plain text and do not guess.' 'Do not edit tasks.md or .stratum/state.json. The orchestrator ticks the task after the merge.'
  printf '\n%s\n\n%s\n' '## When done' 'Write the result file with four lines:'
  printf '%s\n' 'Built: <what you built>' 'Tests: <test command> exit <code>' 'Commit: <sha>' 'Open: <open points, or none>'
  printf '\n%s\n' 'When your task runs /stratum:st-pr: write the result file when its report says "safe to merge", or when its loop ends before that. Put the PR URL and "safe at <head commit>", or why it is not safe, on the Open line. Then go on with the watch of the PR. When a later step of the loop is not "safe", first write the file again with why the PR is not safe now, and then do the step. When the loop says to tell the user something and to go on, also write the file, with that line and `not safe yet` on the Open line, but not while a review runs, because a changed file blocks the review. When the PR is safe again, write it again.'
  [ -n "$m" ] || [ ! -f "$(dirname "$0")/st-advisor.sh" ] || printf '\n%s\n\n%s\n' '## Advisor' 'The Codex advisor is installed (`scripts/st-advisor.sh` in the Stratum plugin). At each advisor point your lane names, run it and follow its verdict.'
}

case $cmd in
start)
  top=$(git rev-parse --show-toplevel 2>/dev/null) && sha=$(git rev-parse HEAD 2>/dev/null) || fail "Run start inside a git repo with a commit."
  [ -n "$m" ] || repo=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
  W=$(grep -m1 -E '^#{1,6}[[:space:]]' -- "$task" | LC_ALL=C.UTF-8 sed -E 's/^[#[:space:]]+//; s/[*`[:cntrl:]]//g; s/[[:space:]#]+$//; s/^(.{30}).*/\1/; s/[[:space:]]+$//' || true) # ponytail: task words cut at a fixed 30 characters, make the length an option if users ask for longer workspace names
  pj=${proj:-$(basename "$repo")}
  pj=${pj,,}
  [[ $pj =~ ^[a-z0-9][a-z0-9._-]*$ && $pj != *..* ]] || fail "The repo folder name $pj is not a safe name part. Pass --project <name>."
  if [ -n "${issue+x}" ]; then F=${issue,,}${itask:+_${id,,}}; elif [ -n "$W" ]; then F=$(LC_ALL=C sed -E 's/[^a-z0-9]+/_/g' <<<"${W,,}"); else F=${id,,}; fi
  B=$pj${envn:+-${envn,,}}-$F
  [ "$obr" = "$B" ] || fail "Roster row for $N must name branch $B."
  guardjson "$B" "$apush"
  [ -z "$auto" ] || chkowns
  goalp "$B"
  h tab list
  c=$(jq -er --arg n "$N" '[.result.tabs[] | select(.label == $n)] | length' <<<"$r") || stop "no .result.tabs in the herdr answer"
  [ "$c" = 0 ] || fail "A worker $N already exists."
  if [[ $repo == \~* ]]; then
    quote "$repo"
    rsh "cd $Q && pwd" >"$t" || stop "$(head -1 "$e")"
    repo=$(<"$t")
    [[ $repo == /* && $repo != *$'\n'* ]] || stop "no absolute path for --repo on $m"
  fi
  path="$(dirname "$repo")/$B"
  L=
  [ "${HERDR_ENV:-}" != 1 ] || [ -z "${HERDR_WORKSPACE_ID:-}" ] || L=$(herdr workspace list 2>/dev/null | jq -r --arg w "$HERDR_WORKSPACE_ID" 'first(.result.workspaces[] | select(.workspace_id == $w) | .label | strings) // empty' 2>/dev/null) || L=
  [ -n "$L" ] || L=$(basename "$repo")
  L="$L / $id${W:+: $W}"
  if [ -n "$auto" ]; then
    unset wr wl
    for ((i = 0; i < ${#R[@]}; i += 4)); do
      [ "${R[i]}" != "$N" ] || continue
      if [ "${R[i+1]}" = "${m:-local}" ]; then
        [ -n "${wr+x}" ] || { printf -v x %q "$repo"; rx "git -C $x worktree list --porcelain" >"$t" || fail "Cannot list the worktrees on ${m:-local}."; wr=$(<"$t"); }
        w=$wr
      elif [ "${R[i+1]}" = local ]; then
        [ -n "${wl+x}" ] || wl=$(git -C "$MAIN" worktree list --porcelain 2>/dev/null) || fail "Cannot list the worktrees on local."
        w=$wl
      else
        continue # ponytail: rows on a third machine are not checked, read them over that machine's ssh if two machines share Owns paths
      fi
      wp= c=
      while IFS= read -r l; do
        [[ $l != 'worktree '* ]] || c=${l#worktree }
        [ "$l" != "branch refs/heads/${R[i+2]}" ] || { wp=$c; break; }
      done <<<"$w"
      [ -n "$wp" ] || continue
      if [ "${R[i+1]}" = "${m:-local}" ]; then
        printf -v x %q "$wp/.stratum/approve/owns"
        rx "[ ! -f $x ] || cat -- $x" >"$t" && o=$(<"$t")
      else
        o=$([ ! -f "$wp/.stratum/approve/owns" ] || cat -- "$wp/.stratum/approve/owns" 2>/dev/null)
      fi || fail "Cannot read the Owns list of ${R[i]}."
      for p in "${O[@]}"; do ! grep -qxF -- "$p" <<<"$o" || fail "Owns path $p is owned by ${R[i]}."; done
    done
  fi
  [ -z "$auto" ] || [ -z "$m" ] || autoentry
  quote "$repo"
  qr=$Q
  quote "$path"
  qp=$Q
  rx "[ ! -e $qp ] || { echo \"$qp already exists\" >&2; exit 1; }; git -C $qr worktree add -q -b $B $qp $sha || exit 1" || stop "$(head -1 "$e")"
  BR=$B WT=$path need=
  if ! r=$("${H[@]}" workspace create --cwd "$path" --label "$L" --no-focus 2>"$e") || ! {
    need=.result.workspace.workspace_id && WS=$(jq -er "$need // empty" <<<"$r") &&
    need=.result.tab.tab_id && TAB=$(jq -er "$need // empty" <<<"$r") &&
    need=.result.root_pane.pane_id && PANE=$(jq -er "$need // empty" <<<"$r") &&
    need= && "${H[@]}" tab rename "$TAB" "$N" >/dev/null 2>"$e"
  }; then
    msg=$(head -1 "$e")
    [ -z "$need" ] || msg="no $need in the herdr answer"
    [ -z "$WS" ] || "${H[@]}" workspace close "$WS" >/dev/null 2>&1 || true
    TAB= PANE=
    rx "git -C $qr worktree remove $qp && git -C $qr branch -D $B >/dev/null" || stop "$msg; left $path and branch $B"
    BR= WT=
    stop "$msg"
  fi
  if [ -n "$apush" ]; then
    G=$(jq -c --arg p "$PANE" '.pane=$p' <<<"$G")
    quote "$WT"
    if [ -n "$m" ]; then sshq "cd $Q && git remote get-url --push --all origin" </dev/null; else (cd "$WT" && git remote get-url --push --all origin) 2>/dev/null; fi >"$t" && u=$(sha256sum <"$t") && G=$(jq -c --arg u "${u:0:64}" '.url=$u' <<<"$G") || :
  fi
  if [ -z "$m" ]; then
    [ ! -L "$WT/.stratum" ] || stop "$WT/.stratum is a symlink"
    for p in "$WT/brief.md" "$WT/result.md" "$WT/.stratum/git-guard.json" "$WT/.stratum/worker" ${auto:+"$WT/.stratum/approve"}; do [ ! -L "$p" ] || stop "$p is a symlink"; [ ! -e "$p" ] || stop "$p already exists"; done
    [ ! -L "$WT/.stratum/models.json" ] || stop "$WT/.stratum/models.json is a symlink"
    brief >"$WT/brief.md" || stop "cannot write $WT/brief.md"
    mkdir -p "$WT/.stratum" || stop "cannot make $WT/.stratum"
    printf '%s\n' "$G" >"$WT/.stratum/git-guard.json" || stop "cannot write the commit guard file in $WT/.stratum"
    printf '%s\n' "${id,,}" > "$WT/.stratum/worker" || stop "cannot write $WT/.stratum/worker"
    [ ! -f "$repo/.stratum/models.json" ] || [ -e "$WT/.stratum/models.json" ] || cp -- "$repo/.stratum/models.json" "$WT/.stratum/models.json" || stop "cannot copy .stratum/models.json to $WT"
    [ -z "$auto" ] || { mkdir "$WT/.stratum/approve" && owns >"$WT/.stratum/approve/owns" && printf '%s\n' "$SID" >"$WT/.stratum/approve/session" && printf '%s\n' "$test" >"$WT/.stratum/approve/test"; } || stop "cannot write $WT/.stratum/approve"
  else
    quote "$WT"
    A=
    if [ -n "$auto" ]; then
      mapfile -t O < <(owns)
      A=": >"
      [ ${#O[@]} = 0 ] || A="printf '%s\n'$(printf ' %q' "${O[@]}") >"
      A=" && mkdir $Q/.stratum/approve && $A $Q/.stratum/approve/owns && printf '%s\n' $(printf %q "$SID") > $Q/.stratum/approve/session && printf '%s\n' $(printf %q "$test") > $Q/.stratum/approve/test"
    fi
    qw=$Q
    quote "$repo"
    qr=$Q
    Q=$qw
    U=" && { [ ! -f $qr/.stratum/worker-setup.sh ] || { echo 'setup output:' && cd $Q && bash $qr/.stratum/worker-setup.sh $qr 2>&1 || { echo \"worker-setup.sh exited \$? on $m\" >&2; exit 4; }; }; }"
    rsh "[ ! -L $Q/.stratum ] || { echo \"$Q/.stratum is a symlink\" >&2; exit 3; }; for p in $Q/brief.md $Q/result.md $Q/.stratum/git-guard.json $Q/.stratum/worker${auto:+ $Q/.stratum/approve}; do [ ! -L \"\$p\" ] || { echo \"\$p is a symlink\" >&2; exit 3; }; [ ! -e \"\$p\" ] || { echo \"\$p already exists\" >&2; exit 3; }; done && { [ ! -L $Q/.stratum/models.json ] || { echo \"$Q/.stratum/models.json is a symlink\" >&2; exit 3; }; } && cat > $Q/brief.md && mkdir -p $Q/.stratum && printf '%s\n' $(printf %q "$G") > $Q/.stratum/git-guard.json && printf '%s\n' ${id,,} > $Q/.stratum/worker && { [ ! -f $qr/.stratum/models.json ] || [ -e $Q/.stratum/models.json ] || cp -- $qr/.stratum/models.json $Q/.stratum/models.json; }$A$U" < <(brief) || { rc=$? msg=$(head -1 "$e"); [ "$rc" != 4 ] || stop "$msg"; stop "cannot write brief.md and .stratum/git-guard.json in $WT on $m: ${msg:-exit $rc}"; }
  fi
  [ -n "$m" ] || [ ! -f "$repo/.stratum/worker-setup.sh" ] || { echo 'setup output:' && (cd "$WT" && bash "$repo/.stratum/worker-setup.sh" "$repo" 2>&1); } || stop "worker-setup.sh exited $?"
  h pane split "$PANE" --direction right --cwd "$WT" --no-focus
  get p .result.pane.pane_id
  h pane run "$p" lazygit
  busy=10 # ponytail: fixed 10 s agent_pane_busy retry bound, same shape as D20 in specs/007-herdr-workspace, raise it if a live run measures a slower pane shell
  for ((i = 1; ; i++)); do
    "${H[@]}" agent start "$N" --kind claude --pane "$PANE" --timeout 120000 -- --permission-mode auto -n "$N" ${model:+--model "$model"} >/dev/null 2>"$e" && break
    c=$(code)
    if [ "$c" = agent_pane_busy ] && [ "$i" -lt "$busy" ]; then
      sleep 1
      continue
    fi
    [ "$c" = agent_not_ready ] || stop "$(head -1 "$e")"
    worker
    st blocked
    exit 4
  done
  prompt
  look
  worker
  [ "$S" = blocked ] || S=working
  st "$S"
  [ "$S" != blocked ] || exit 4
  ;;
adopt)
  [ -n "$m" ] || [ -n "${HERDR_PANE_ID:-}" ] || fail "HERDR_PANE_ID is empty, so this session's own pane is not known. Adopt refused."
  [ -n "$m" ] || [ "$apane" != "$HERDR_PANE_ID" ] || fail "Pane $apane is this session's own pane. Adopt refused."
  top=$(git rev-parse --show-toplevel 2>/dev/null) || fail "Run adopt inside a git repo."
  if [ -n "$auto" ]; then
    sha=$(git rev-parse -q --verify "refs/heads/$obr" || git rev-parse HEAD)
    chkowns
  fi
  BR=$obr
  h agent list
  a=$(jq -r --arg p "$apane" 'first(.result.agents[] | select(.pane_id == $p and .agent == "claude") | "\(.tab_id)\t\(.workspace_id)\t\(.name // "")") // ""' <<<"$r") || stop "no .result.agents in the herdr answer"
  [ -n "$a" ] || fail "Pane $apane has no Claude agent. Adopt refused."
  IFS=$'\t' read -r TAB WS an <<<"$a"
  [[ $an != worker-* || $an = "$N" ]] || fail "Pane $apane belongs to $an. Adopt refused."
  ! jq -e --arg p "$apane" --arg n "$N" 'any(.result.agents[]; .name == $n and .pane_id != $p)' <<<"$r" >/dev/null || fail "Another agent or tab is named $N. Adopt refused."
  ! jq -e --arg p "$apane" --arg t "$TAB" 'any(.result.agents[]; .tab_id == $t and .pane_id != $p)' <<<"$r" >/dev/null || fail "Pane $apane shares its tab with another agent. Adopt refused."
  h tab list
  tl=$(jq -r --arg t "$TAB" 'first(.result.tabs[] | select(.tab_id == $t) | .label // "") // ""' <<<"$r") || stop "no .result.tabs in the herdr answer"
  [[ $tl != worker-* || $tl = "$N" ]] || fail "Pane $apane belongs to $tl. Adopt refused."
  ! jq -e --arg t "$TAB" --arg n "$N" 'any(.result.tabs[]; .label == $n and .tab_id != $t)' <<<"$r" >/dev/null || fail "Another agent or tab is named $N. Adopt refused."
  h pane list --workspace "$WS"
  fp=$(jq -r --arg t "$TAB" 'first(.result.panes[] | select(.tab_id == $t) | "\(.pane_id)\t\(.cwd)") // ""' <<<"$r") || stop "no .result.panes in the herdr answer"
  [ "${fp%%$'\t'*}" = "$apane" ] || fail "Pane $apane is not the first pane of its tab. Adopt refused."
  WT=${fp#*$'\t'}
  [ -n "$m" ] || ! jq -e --arg t "$TAB" --arg h "${HERDR_PANE_ID:-}" 'any(.result.panes[]; .tab_id == $t and .pane_id == $h)' <<<"$r" >/dev/null || fail "Pane $apane is in the tab of this session's own pane. Adopt refused."
  [ -n "$m" ] || [ "$WT" != "$top" ] || fail "Pane $apane is in this session's own folder. Adopt refused."
  [ -n "$m" ] || [[ $top/ != "$WT"/* && ${CLAUDE_PROJECT_DIR:-$top}/ != "$WT"/* ]] || fail "Pane $apane holds this session's folder. Adopt refused."
  h worktree list --cwd "$WT"
  mb=$(jq -r 'first(.result.worktrees[] | select(.is_linked_worktree == false) | "\(.branch)\t\(.path)") // ""' <<<"$r") || stop "no .result.worktrees in the herdr answer"
  case $BR in main | master | "${mb%%$'\t'*}") fail "Branch $BR is a default branch. Adopt refused." ;; esac
  mp=${mb#*$'\t'}
  [ -n "$m" ] || [ "$mp" = "$MAIN" ] || fail "$WT is not a worktree of $MAIN. Adopt refused."
  if [ -n "$m" ] && [ -n "$repo" ]; then
    quote "$repo"
    rsh "cd $Q && pwd -P" >"$t" || :
    [ -n "$mp" ] && [ "$mp" = "$(<"$t")" ] || fail "$WT is not a worktree of $repo. Adopt refused."
  fi
  jq -e --arg c "$WT" --arg b "$BR" 'any(.result.worktrees[]; .path == $c and .is_linked_worktree == true and .branch == $b)' <<<"$r" >/dev/null || fail "Pane $apane is not at the root of a linked worktree on branch $BR. Adopt refused."
  quote "$WT"
  L="for p in $Q/.stratum $Q/.stratum/worker $Q/.stratum/git-guard.json $Q/.stratum/approve $Q/.stratum/approve/owns $Q/.stratum/approve/session; do [ ! -L \"\$p\" ] || { echo \"\$p is a symlink. Adopt refused.\" >&2; exit 3; }; done"
  rx "$L" || fail "$(head -1 "$e")"
  [ -z "$auto" ] || chklinks
  rx "[ ! -e $Q/result.md ] && [ ! -L $Q/result.md ]" || fail "$WT holds a result.md. Move it out of the worktree, then run adopt again. Adopt refused."
  rx "[ ! -e $Q/.stratum/worker ] || head -n 1 -- $Q/.stratum/worker" >"$t" || fail "$WT/.stratum/worker cannot be read. Adopt refused."
  o=$(head -n 1 "$t")
  if [ -s "$t" ] && [ "worker-$o" != "$N" ]; then
    for ((i = 0; i < ${#R[@]}; i += 4)); do [ "${R[i]}" != "worker-$o" ] || fail "$WT belongs to worker-$o. Adopt refused."; done
    fail "$WT/.stratum/worker names no worker of the roster. Adopt refused."
  fi
  rx "[ ! -e $Q/.stratum/git-guard.json ] || cat -- $Q/.stratum/git-guard.json" >"$t" || fail "$WT/.stratum/git-guard.json cannot be read. Adopt refused."
  g=$(jq -r 'if type == "object" then .branch | strings else error end' "$t" 2>/dev/null) || fail "$WT/.stratum/git-guard.json is not a JSON object. Adopt refused."
  [ -z "$g" ] || [ "$g" = "$BR" ] || fail "$WT/.stratum/git-guard.json is for branch $g. Adopt refused."
  rx "[ ! -e $Q/.stratum/approve ] || { l=\$(ls -1 -- $Q/.stratum/approve) || exit 4; ! printf '%s\n' \"\$l\" | grep -q '[.]req\$' || exit 3; }; [ ! -f $Q/.stratum/approve/session ] || head -n 1 -- $Q/.stratum/approve/session" >"$t" || {
    c=$?
    [ $c != 3 ] || fail "$WT has approve requests that wait for an answer. Adopt refused."
    [ $c != 4 ] || fail "$WT/.stratum/approve cannot be read. Adopt refused."
    fail "$(head -1 "$e")"
  }
  s=$(head -n 1 "$t")
  if [ -n "$s" ] && [ "$s" != "$SID" ] && [[ $s =~ ^[A-Za-z0-9-]+$ ]]; then
    if [ -n "$m" ]; then quote "$mp/.stratum/autonomous"; else quote "$D"; fi
    { [ -z "$m" ] || [ -n "$mp" ]; } && ! rx "[ -d $Q ] && [ ! -L $Q ] && [ -f $Q/$s ] && [ ! -L $Q/$s ]" || fail "$WT is in the autonomous run of session $s, which is still on. Adopt refused."
  fi
  quote "$WT"
  rx "[ -e $Q/.stratum/git-guard.json ] || [ -e $Q/.stratum/worker ] || [ -e $Q/.stratum/approve ]" && pre=1 || pre=
  guardjson "$BR"
  [ -z "$auto" ] || [ -z "$m" ] || autoentry
  undo() {
    local l=
    [ -z "$ra" ] || "${H[@]}" agent rename "$apane" "${an:---clear}" >/dev/null 2>&1 || l+=", the agent name $N"
    [ -z "$rt" ] || "${H[@]}" tab rename "$TAB" "$tl" >/dev/null 2>&1 || l+=", the tab label $N"
    rx "[ ! -L $Q/.stratum ] && rm -rf $Q/.stratum/approve && rm -f $Q/.stratum/git-guard.json $Q/.stratum/worker" || l+=", the worker files in $WT"
    [ -z "$l" ] || fail "Adopt not undone: $1. Left: ${l#, }. Run adopt again or remove them."
    fail "Adopt undone: $1.${pre:+ The worker files that were in $WT before the adopt were removed too.}"
  }
  ra= rt=
  quote "$WT"
  A=
  [ -z "$auto" ] || A=" && mkdir $Q/.stratum/approve && printf '%s\n'$(printf ' %q' "${O[@]}") > $Q/.stratum/approve/owns && printf '%s\n' $(printf %q "$SID") > $Q/.stratum/approve/session && printf '%s\n' $(printf %q "$test") > $Q/.stratum/approve/test"
  rx "$L && mkdir -p $Q/.stratum && rm -rf $Q/.stratum/approve && rm -f $Q/.stratum/git-guard.json $Q/.stratum/worker && printf '%s\n' $(printf %q "$G") > $Q/.stratum/git-guard.json && printf '%s\n' ${id,,} > $Q/.stratum/worker$A" || { [ $? != 3 ] || fail "$(head -1 "$e")"; undo "$(head -1 "$e")"; }
  [ "$an" = "$N" ] || { "${H[@]}" agent rename "$apane" "$N" >/dev/null 2>"$e" || undo "$(head -1 "$e")"; ra=1; }
  [ "$tl" = "$N" ] || { "${H[@]}" tab rename "$TAB" "$N" >/dev/null 2>"$e" || undo "$(head -1 "$e")"; rt=1; }
  v=$(exec 2>/dev/null; look && find_worker && printf '%s\t%s\t%s' "$PANE" "$WT" "$BR") || :
  [ "$v" = "$apane"$'\t'"$WT"$'\t'"$BR" ] || undo "the lookups did not find pane $apane in $WT"
  PANE=$apane
  worker
  ;;
goal)
  find_worker
  rx "[ ! -e $Q/.stratum/approve ] && [ ! -L $Q/.stratum/approve ]" || [ "$(rx "cat -- $Q/.stratum/approve/test")" = "$test" ] || fail "Test command differs from the one stored for $N. Goal refused."
  goalp "$BR"
  ! unsent || fail "The /goal prompt is still in the input box of $N. Run resend."
  prompt
  look
  [ "$S" = blocked ] || S=working
  st "$S"
  [ "$S" != blocked ] || exit 4
  ;;
resend)
  look
  unsent || fail "No unsent prompt in $N: $S"
  push || { rec resend '/goal prompt' Enter; st unsent; exit 7; }
  rec resend '/goal prompt' Enter
  look
  [ "$S" = blocked ] || S=working
  st "$S"
  [ "$S" != blocked ] || exit 4
  ;;
followup)
  find_worker
  goalp "$BR"
  look
  case $S in idle | done) ;; *) fail "Worker $N is $S, not finished. Followup refused." ;; esac
  ! question || fail "Worker $N has an open question. Answer it first."
  rx "[ -f $Q/result.md ]" || fail "Worker $N has no result.md, not finished. Followup refused."
  rx "[ -f $Q/brief.md ]" || fail "Worker $N has no brief.md, so it cannot take a follow-up round. Followup refused."
  O=()
  if rx "[ -d $Q/.stratum/approve ]"; then
    [ -n "${CLAUDE_CODE_SESSION_ID:-}" ] && [ "$(rx "head -n 1 -- $Q/.stratum/approve/session")" = "$CLAUDE_CODE_SESSION_ID" ] || fail "Worker $N is not in this autonomous run."
    sha=$(git rev-parse -q --verify "refs/heads/$BR" || git rev-parse HEAD)
    chkowns
    chklinks
  fi
  r=$(($(rx "ls -A -- $Q" | grep -c '^result-round[0-9]*\.md$' || :) + 2))
  {
    printf '## Round %s\n\n%s\n\n' "$r" "Round $r: do this task now. The tasks of earlier rounds below are closed and are not part of this round. The facts, team rules and result format below still apply. Write result.md again when done."
    cat -- "$task"
    printf '\n'
  } | rx "[ ! -L $Q/brief.md ] && [ ! -L $Q/result.md ] && [ ! -e $Q/brief.new ] && [ ! -e $Q/result-round$((r - 1)).md ] && mv -- $Q/result.md $Q/result-round$((r - 1)).md && { cat; cat -- $Q/brief.md; } >$Q/brief.new && mv -- $Q/brief.new $Q/brief.md" || stop "cannot write the round $r brief in $WT"
  [ ${#O[@]} = 0 ] || printf '%s\n' "${O[@]}" | rx "[ ! -L $Q/.stratum/approve/owns ] && cat >>$Q/.stratum/approve/owns" || stop "cannot add the Owns paths to $WT/.stratum/approve/owns"
  [ ${#O[@]} = 0 ] || printf '%s\n' "$test" | rx "[ ! -L $Q/.stratum/approve/test ] && cat >$Q/.stratum/approve/test" || stop "cannot write the test command in $WT"
  printf 'round\t%s\t%s\n' "$N" "$r"
  prompt
  look
  [ "$S" = blocked ] || S=working
  st "$S"
  [ "$S" != blocked ] || exit 4
  ;;
wait)
  find_worker
  bound=540 # ponytail: fixed 540 s bound to stay under the Bash tool's 600 s cap, raise it if the cap moves
  resume=10000 # ponytail: fixed 10 s resume check between goal turns, raise it if quickstart section 2 measures a longer idle gap
  slice=10000 # ponytail: fixed 10 s slice between screen reads of a working worker, raise it if the extra reads cost too much
  cut=
  if [ -n "${dl+x}" ]; then
    now=$(date +%s)
    if [ "$now" -ge $((10#$dl)) ]; then
      look
      st budget
      exit 9
    fi
    [ $((10#$dl - now)) -ge "$bound" ] || { bound=$((10#$dl - now)); cut=1; }
  fi
  cap=$(((bound * 1000 + slice - 1) / slice))
  end=$((SECONDS + bound))
  [ -z "${bf+x}" ] || count || { digest; putcount 0; }
  sl=0
  while :; do
    left=$(((end - SECONDS) * 1000))
    if [ "$left" -le 0 ] || [ "$sl" -ge "$cap" ]; then
      look
      if [ -n "$cut" ]; then
        st budget
        exit 9
      fi
      digest
      printf 'progress\t%s\n' "$D"
      if [ -n "${bf+x}" ]; then
        if ! held && count && [ "${BASH_REMATCH[1]}" = "$D" ]; then
          if [ $((10#${BASH_REMATCH[2]} + 1)) -ge 3 ]; then
            rm -f -- "$bf.progress" 2>/dev/null || :
            st stalled
            exit 8
          fi
          putcount $((10#${BASH_REMATCH[2]} + 1))
        else
          putcount 0
        fi
      fi
      st working
      exit 3
    fi
    beat
    if ! "${H[@]}" agent wait "$N" --timeout "$((left < slice ? left : slice))" >/dev/null 2>"$e"; then
      [ "$(code)" = timeout ] || stop "$(head -1 "$e")"
      sl=$((sl + 1))
    fi
    look
    [ "$S" != working ] || ! shown || S=blocked
    case $S in
      blocked)
        approval
        st blocked
        exit 4
        ;;
      idle | done)
        if question; then
          st blocked
          exit 4
        fi
        if { [ -z "$m" ] && [ -f "$WT/result.md" ] && [ ! -L "$WT/result.md" ]; } || { [ -n "$m" ] && rsh "test -f $Q/result.md && test ! -L $Q/result.md"; }; then
          st finished
          exit 0
        fi
        if unsent; then
          st unsent
          exit 7
        fi
        hd=
        ! held || hd=1
        "${H[@]}" agent wait "$N" --until working --until blocked --timeout "$resume" >/dev/null 2>&1 || [ -n "$hd" ] || held || {
          st stopped
          exit 5
        }
        ;;
    esac
  done
  ;;
answer)
  look
  q= dlg=
  ! question || q=1
  [ -z "$RV" ] || fail "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent."
  [ -n "$q" ] || [ "$S" = blocked ] || { [ "$S" = working ] && shown && [ -n "$BM" ] && dlg=1; } || fail "not blocked: $S"
  p="This is a permission prompt. Tell the user the workspace, the tab and the prompt; do not answer it."
  [ -n "$dlg" ] || screen || fail "$p"
  [ -z "$VIS" ] || fail "The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent."
  if perm; then
    [ -n "${keys+x}" ] || fail "$p"
    [ -n "${scr+x}" ] || fail "A permission prompt needs --screen <hash> from the screen line of wait or watch. Nothing sent."
    block
    [ -n "$BM" ] && [ "$SH" = "$scr" ] || fail "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt."
    [ ${#keys[@]} = 1 ] && [[ ${keys[0]} =~ ^[1-9]$ ]] || fail "A permission prompt takes one option number. Nothing sent."
    k=${keys[0]}
    w=$(tail -n 15 <<<"$SC")
    n=$(sed -nE "/$HEAD/=" <<<"$w" | tail -n 1)
    o="^([[:space:]]|│)*(❯[[:space:]]*)?$k\.[[:space:]]"
    y=
    [ -n "$n" ] && [ "$(sed -nE "/$HEAD/=" <<<"$w" | wc -l)" -eq 1 ] && b=$(tail -n "+$((n + 1))" <<<"$w") && [ "$(grep -caE "$o" <<<"$b")" -eq 1 ] && l=$(grep -naE "$o" <<<"$b") && {
      { grep -qaE "^([[:space:]]|│)*(❯[[:space:]]*)?$k\. (Yes|Yes, proceed|Yes, just this once)( \([a-z0-9]\))?[[:space:]]*\$" <<<"${l#*:}" && y=1; } ||
        { grep -qaE "^([[:space:]]|│)*(❯[[:space:]]*)?$k\. No([,[:space:]].*)?\$" <<<"${l#*:}" && ! grep -qaiE "don'?t ask|always|this session|in the future|[a-z0-9-]\.[a-z]{2,}" <<<"${l#*:}"; }
    } && ! sed -n "$((${l%%:*} + 1))p" <<<"$b" | grep -qavE '^[[:space:]]*$|^([[:space:]]|│)*(❯[[:space:]]*)?[0-9]+\.[[:space:]]' || fail "Option $k is not a one-time yes. Nothing sent. Tell the user the workspace, the tab and the prompt."
    [ "$BM" = block ] || [ -z "$y" ] || fail "The top of the dialog is not on the screen, so only its No can be sent. Nothing sent. Tell the user the workspace, the tab and the prompt."
    if [ -n "$y" ]; then
      find_worker
      rx "[ ! -e $Q/.stratum/approve ] && [ ! -L $Q/.stratum/approve ]" || fail "Worker $N is in autonomous build mode: only the user answers its permission prompt. Nothing sent. Tell the user the workspace, the tab and the prompt."
      python3 "$(cd "$(dirname "$0")/.." && pwd)/hooks/st-approve.py" --never <<<"$BT" >/dev/null 2>&1 && c=0 || c=$?
      [ "$c" != 0 ] || fail "The dialog's action is on the never list. Nothing sent. Tell the user the workspace, the tab and the prompt."
      [ "$c" = 4 ] || fail "The never check did not run. Nothing sent. Tell the user the workspace, the tab and the prompt."
    fi
    QT=$BT
  elif [ -n "${scr+x}" ]; then
    qblock && [ "$SH" = "$scr" ] || fail "The pane shows another prompt. Nothing sent. Tell the user the workspace, the tab and the prompt."
    QT=$BT q=1
    [ -z "${keys+x}" ] || [ ${#keys[@]} = 1 ] || fail "A question with --screen takes one key. Nothing sent."
  else
    QT=$(tail -n 15 <<<"$SC")
  fi
  if [ -n "${keys+x}" ]; then
    [ -n "${scr+x}" ] || ! rsign "$SC" || fail "The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent."
    h agent send-keys "$N" "${keys[@]}"
    a="keys ${keys[*]}"
  else
    ! rsign "$SC" || fail "The pane shows the review screen. Answer it with --keys. Nothing sent."
    if [ -n "$q" ]; then
      if [ -n "${scr+x}" ]; then k=$BT; else readpane || fail "Cannot read the pane of $N."; k=$(<"$t"); ! rsign "$k" || fail "The pane shows the review screen. Answer it with --keys. Nothing sent."; fi
      k=$(sed -nE 's/^[^0-9]*([0-9]+)\. Type something(\.| else\.?)[[:space:]]*$/\1/p' <<<"$k" | tail -n 1)
      [ -n "$k" ] || fail "The question has no \"Type something.\" option. Answer with --keys."
      h agent send-keys "$N" "$k"
    fi
    h pane send-text "$PANE" "$text"
    sleep 1 # ponytail: fixed 1 s for pasted text to settle before Enter (live T013 lost the Enter with none), raise it if a live run loses it again
    screen && [ -z "$VIS" ] && ! rsign "$SC" && { [ -z "$q" ] || { ! perm && { qblock || field; }; }; } || fail "Text sent, Enter not sent: the question closed."
    h pane send-keys "$PANE" enter
    a="text $text"
  fi
  if [ -n "${record+x}" ]; then
    QT=$(LC_ALL=C tr -d '[:cntrl:]' <<<"${QT//$'\n'/ | }")
    [ ${#QT} -le 600 ] || QT=${QT: -600}
    rec answer "$QT" "$(LC_ALL=C tr -d '[:cntrl:]' <<<"$a")"
  fi
  settle=5000 # ponytail: fixed 5 s wait for blocked to clear after an answer (live T008 saw about 2 s), raise it if a live run measures a longer lag
  "${H[@]}" agent wait "$N" --until working --timeout "$settle" >/dev/null 2>&1 || true
  look
  [ -z "$dlg" ] || { sleep 2; ! shown || S=blocked; } # ponytail: fixed 2 s for a dialog to close after a key, raise it if a live run needs longer
  [ "$S" = blocked ] || S=working
  printf 'state\t%s\t%s\t%s\n' "$S" "$N" "$PANE"
  [ "$S" != blocked ] || exit 4
  ;;
result)
  find_worker
  if [ -z "$m" ]; then
    [ ! -L "$WT/result.md" ] || fail "result.md in $WT is a symlink. Result refused."
    [ -f "$WT/result.md" ] || noresult
    printf 'result\t%s\t%s/result.md\n' "$N" "$WT"
    now "$WT/result.md"
    cat -- "$WT/result.md"
    exit 0
  fi
  ownbr Result
  rsh "[ ! -L $Q/result.md ] || exit 3; [ ! -e $Q/result.md ] || [ -f $Q/result.md ] || exit 5;" cat -- "$Q/result.md" >"$t" || {
    c=$?
    [ $c != 3 ] || fail "result.md in $WT is a symlink. Result refused."
    [ $c != 5 ] || fail "result.md in $WT is not a regular file. Result refused."
    noresult
  }
  printf 'result\t%s\t%s/result.md\n' "$N" "$WT"
  now "$t"
  cat -- "$t"
  GIT_SSH_COMMAND='ssh -o BatchMode=yes' git fetch -- "$target:$WT" "$BR:$BR" >/dev/null 2>"$e" || stop "$(head -1 "$e")"
  f=$(git rev-parse --verify "$BR" 2>"$e") || stop "$(head -1 "$e")"
  printf 'fetched\t%s\t%s\n' "$N" "$f"
  ;;
close)
  find_worker
  ownbr Close
  if r=$("${H[@]}" agent get "$N" 2>"$e"); then
    S=$(jq -er '.result.agent.agent_status' <<<"$r" 2>/dev/null) || fail "Worker $N: cannot read worker state. Close refused."
    case $S in working | blocked) fail "Worker $N is $S. Close refused." ;; esac
  else
    [ "$(code)" = agent_not_found ] || fail "Worker $N: cannot read worker state. Close refused."
  fi
  # ponytail: GitHub remote found by "github" in a remote URL, use gh's host list if a GitHub Enterprise host lacks the word
  if git remote -v 2>/dev/null | grep -q github; then
    p=$(gh pr list --head "$BR" --state open --json number -q length 2>/dev/null) || fail "Worker $N: cannot read its PRs. Close refused."
    [ "$p" = 0 ] || fail "Worker $N has an open PR. Close refused."
  fi
  rx "[ ! -L $Q/.stratum ]" || fail "Worker $N: .stratum is a symlink. Close refused."
  if [ -n "$TAB" ]; then
    h agent list
    k=st-codex-$N
    k=$(jq -er --arg n "${k:0:32}" --arg w "$WS" '.result.agents | arrays | first(.[] | select(.name == $n and .workspace_id == $w) | .tab_id | strings) // ""' <<<"$r" 2>/dev/null) || stop "no .result.agents in the herdr answer"
    h tab list --workspace "$WS"
    c=0
    jq -e --arg n "$N" --arg k "$k" 'any(.result.tabs[]; .label == $n) and all(.result.tabs[]; .label == $n or .tab_id == $k)' <<<"$r" >/dev/null 2>&1 || c=$?
    [ $c -le 1 ] || stop "no .result.tabs in the herdr answer"
    if [ $c = 0 ] && { [ -n "$m" ] || { [ -n "${HERDR_WORKSPACE_ID:-}" ] && [ "$WS" != "$HERDR_WORKSPACE_ID" ]; }; }; then
      h workspace close "$WS"
    else
      h tab close "$TAB"
    fi
  fi
  for k in agent:name tab:label; do
    h "${k%:*}" list
    c=0
    jq -e --arg n "$N" "any(.result.${k%:*}s[]; .${k#*:} == \$n)" <<<"$r" >/dev/null 2>&1 || c=$?
    [ $c != 0 ] || fail "close left ${k%:*} $N"
    [ $c = 1 ] || fail "close left ${k%:*} $N: cannot read the list"
  done
  rx "[ ! -L $Q/.stratum ] && rm -rf $Q/.stratum/approve && rm -f $Q/.stratum/git-guard.json" || fail "Worker $N: closed, but cannot remove .stratum/git-guard.json."
  rx "rm -f $Q/.stratum/worker" || fail "Worker $N: closed, but cannot remove .stratum/worker."
  printf 'closed\t%s\nfolder\t%s\tready to remove\n' "$N" "$WT"
  ;;
list)
  h tab list
  x=$(jq -er '[.result.tabs[] | select(.label | strings | startswith("worker-")) | "\(.tab_id)\t\(.workspace_id)\t\(.label)"] | join("\n")' <<<"$r") || stop "no .result.tabs in the herdr answer"
  h agent list
  ag=$r
  h workspace list
  ws=$r
  jq -e '.result.workspaces | arrays' <<<"$ws" >/dev/null || stop "no .result.workspaces in the herdr answer"
  n=0
  while IFS=$'\t' read -r -u 3 tb w l; do
    [ -n "$tb" ] || continue
    N=$l WT= BR=
    h pane list --workspace "$w"
    c=$(jq -r --arg t "$tb" 'first(.result.panes[] | select(.tab_id == $t) | .cwd | strings) // empty' <<<"$r")
    if [ -n "$c" ]; then
      h worktree list --cwd "$c"
      pick "$c"
    fi
    a=$(jq -r --arg n "$l" 'first(.result.agents[] | select(.name == $n) | "\(.pane_id // "-")\t\(.agent_status)") // "-\tgone"' <<<"$ag")
    case ${a#*$'\t'} in
      idle | done)
        if question; then a=${a%$'\t'*}$'\tblocked'; elif unsent; then a=${a%$'\t'*}$'\tunsent'; fi
        ;;
    esac
    s=$(jq -r --arg w "$w" 'first(.result.workspaces[] | select(.workspace_id == $w) | .label | strings | select(. != "") | gsub("[[:cntrl:]]"; " ")) // "-"' <<<"$ws")
    printf 'found\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$l" "${m:-local}" "$tb" "$a" "${WT:--}" "$s" "${BR:--}"
    n=$((n + 1))
  done 3<<<"$x"
  [ "$n" != 0 ] || echo "no workers on ${m:-local}"
  ;;
watch)
  [ -f "$roster" ] || fail "Roster not found: $roster"
  sf=$roster.seen
  : >>"$sf" || fail "Cannot write $sf."
  mark() {
    awk -F'\t' -v n="$N" '$1 != n' "$sf" >"$sf.new"
    [ -z "$1" ] || printf '%s\t%s\n' "$N" "$1" >>"$sf.new"
    mv -- "$sf.new" "$sf"
  }
  mapfile -t rows < <(grep -v '^[[:space:]]*$' "$roster")
  [ ${#rows[@]} != 0 ] || fail "Roster $roster has no workers."
  declare -A tg=() wtc=() qc=() idle=() resent=()
  ms=
  for l in "${rows[@]}"; do
    IFS=$'\t' read -r -a f <<<"$l"
    [[ ${f[0]:-} == worker-* ]] && [ -n "${f[1]:-}" ] || fail "Roster lines must be: name, machine, branch, task, split by TAB."
    [ "${f[1]}" = local ] || [ -n "${tg[${f[1]}]:-}" ] || {
      [ -n "$ms" ] || ms=$(herdr machine list --json 2>"$e") || fail "herdr machine list failed."
      tg[${f[1]}]=$(jq -er --arg m "${f[1]}" 'first(.[] | select(.label == $m or .id == $m) | .target)' <<<"$ms" 2>/dev/null) || fail "Unknown machine: ${f[1]}."
    }
  done
  bound=540 # ponytail: fixed 540 s bound to stay under the Bash tool's 600 s cap, raise it if the cap moves
  tick=5    # ponytail: fixed 5 s between polls of all workers, lower it if a live run reacts too slowly
  end=$((SECONDS + bound))
  while :; do
    for l in "${rows[@]}"; do
      IFS=$'\t' read -r -a f <<<"$l"
      N=${f[0]} m= H=(herdr) target=
      [ "${f[1]}" = local ] || { m=${f[1]}; H=(herdr --machine "$m"); target=${tg[$m]}; }
      old=$(awk -F'\t' -v n="$N" '$1 == n { v = $2 } END { print v }' "$sf")
      if ! r=$("${H[@]}" agent get "$N" 2>"$e"); then
        [ "$(code)" = agent_not_found ] || stop "$(head -1 "$e")"
        case $old in gone) continue ;; finished*) [ -n "$pr" ] || continue ;; esac
        mark gone
        printf 'state\tgone\t%s\t-\n' "$N"
        exit 5
      fi
      S=$(jq -er '.result.agent.agent_status' <<<"$r" 2>/dev/null) || stop "no .result.agent.agent_status in the herdr answer"
      PANE=$(jq -r '.result.agent.pane_id // "-"' <<<"$r")
      key= dlg=
      [ "$S" != working ] || ! shown || { S=blocked; dlg=1; }
      case $S in
        blocked | idle | done)
          [ -n "${wtc[$N]:-}" ] || { find_worker; wtc[$N]=$WT; qc[$N]=$Q; }
          WT=${wtc[$N]} Q=${qc[$N]}
          ;;
      esac
      case $S in
        blocked)
          if reqid; then
            [ "approval ${rq%.req}" = "$old" ] && continue
            mark "approval ${rq%.req}"
            approval
          fi
          readpane || :
          key="blocked $(cksum <"$t" | cut -d" " -f1)"
          [ -z "$dlg" ] || [ "$BM" != block ] || key="blocked $SH"
          ;;
        idle | done)
          if question; then
            key="blocked $(cksum <"$t" | cut -d" " -f1)"
          elif ck=$(if [ -n "$m" ]; then rsh "[ -f $Q/result.md ] && [ ! -L $Q/result.md ] && cksum < $Q/result.md"; else [ -f "$WT/result.md" ] && [ ! -L "$WT/result.md" ] && cksum <"$WT/result.md"; fi 2>/dev/null); then
            key="finished $ck"
          elif unsent; then
            if [ -z "${resent[$N]:-}" ]; then
              resent[$N]=1
              ! push || continue
            fi
            key=unsent
          else
            idle[$N]=$((${idle[$N]:-0} + 1))
            ! held || idle[$N]=0
            [ "${idle[$N]}" -lt 3 ] || key=stopped
          fi
          ;;
      esac
      [ "$S" = idle ] || [ "$S" = done ] || unset "idle[$N]"
      if [ -z "$key" ]; then
        [ "$S" != working ] || [ -z "$old" ] || mark ""
        continue
      fi
      [ "$key" != "$old" ] || continue
      mark "$key"
      case $key in
        blocked*) st blocked; exit 4 ;;
        finished*) st finished; exit 0 ;;
        unsent) st unsent; exit 7 ;;
        stopped) st stopped; exit 5 ;;
      esac
    done
    if [ "$SECONDS" -ge "$end" ]; then
      printf 'watch\tno event\t%s workers\n' "${#rows[@]}"
      exit 3
    fi
    sleep "$tick"
  done
  ;;
approve | pass)
  find_worker
  F=$WT/.stratum/approve/$rid.req
  if [ -n "$m" ]; then
    rsh "head -n 1 -- $Q/.stratum/approve/session" >"$t" || :
    ws=$(head -n 1 "$t")
  else
    ws=$(head -n 1 "$WT/.stratum/approve/session" 2>/dev/null) || ws=
  fi
  [ -n "$ws" ] && [ "$ws" = "$SID" ] || fail "Worker $N is not in this autonomous run."
  if [ -n "$m" ]; then
    rsh "cat -- $Q/.stratum/approve/$rid.req" >"$t" || fail "No request $rid for $N."
    F=$t
  else
    [ -f "$F" ] || fail "No request $rid for $N."
  fi
  x=user
  if [ "$cmd" = approve ]; then
    x=ok
    want=$(render "$F") || fail "The input does not match request $rid. Approve nothing."
    [ ${#want} -le 4000 ] || fail "Request $rid is too long to approve. Pass it to the user."
    s=$(sha256sum <<<"$want")
    [ "${s:0:64}" = "$ihash" ] || fail "The input does not match request $rid. Approve nothing."
    printf '%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$N" "tab $N" "${want%%: *}" "${want#*: }" >>"$record" || fail "Cannot write the record file $record. Approve nothing."
  fi
  if [ -n "$m" ]; then
    rsh "[ ! -L $Q/.stratum ] && [ ! -L $Q/.stratum/approve ] && [ ! -L $Q/.stratum/approve/$rid.$x ] && : > $Q/.stratum/approve/$rid.$x" || fail "Cannot write $rid.$x for $N."
  else
    [ ! -L "$WT/.stratum" ] && [ ! -L "$WT/.stratum/approve" ] && [ ! -L "$WT/.stratum/approve/$rid.$x" ] && : >"$WT/.stratum/approve/$rid.$x" || fail "Cannot write $rid.$x for $N."
  fi
  [ "$cmd" != pass ] || rec pass "$rid" -
  if [ "$cmd" = approve ]; then
    "${H[@]}" agent wait "$N" --until working --timeout 5000 >/dev/null 2>&1 || true
    printf 'approved\t%s\t%s\n' "$N" "$rid"
  else
    printf 'passed\t%s\t%s\n' "$N" "$rid"
  fi
  ;;
autonomous-on)
  [ -n "$MAIN" ] || fail "cannot turn on autonomous mode: not in a git repo"
  [[ $SID =~ ^[A-Za-z0-9-]+$ ]] || fail "cannot turn on autonomous mode: session id must be letters, digits or -"
  [ ! -L "$D" ] || fail "cannot turn on autonomous mode: $D is a symlink"
  [ ! -f "$D" ] || rm -f -- "$D" 2>/dev/null || :
  mkdir -p "$D" 2>/dev/null || :
  [ -d "$D" ] && [ ! -L "$D" ] || fail "cannot turn on autonomous mode: $D is not a folder"
  [ ! -L "$D/$SID" ] || fail "cannot turn on autonomous mode: $D/$SID is a symlink"
  [ -f "$D/$SID" ] || : >"$D/$SID" 2>/dev/null || fail "cannot turn on autonomous mode: cannot write $D/$SID"
  printf 'autonomous on\t%s\n' local
  off=${CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS+1}
  top=$(git rev-parse --show-toplevel 2>/dev/null) || top=
  for f in "$top/.claude/settings.json" "$top/.claude/settings.local.json" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"; do
    [ -n "$off" ] || ! jq -e '.includeGitInstructions == false' "$f" >/dev/null 2>&1 || off=1
  done
  [ -n "$off" ] || printf 'hint\t%s\n' "Autonomous build mode works better with Claude Code's built-in git instructions off: add \"includeGitInstructions\": false to .claude/settings.json (this project) or ~/.claude/settings.json (all projects), then start new sessions."
  ;;
autonomous-off)
  [ -z "${roster+x}" ] || [ -f "$roster" ] || fail "Roster not found: $roster"
  declare -A seen=()
  bad=0
  while IFS= read -r l || [ -n "$l" ]; do
    IFS=$'\t' read -r -a f <<<"$l"
    mm=${f[1]:-}
    k=$mm
    [ "$mm" = local ] || k+=$'\t'${f[4]:-}
    [ -n "$mm" ] && [ -z "${seen[$k]:-}" ] || continue
    seen[$k]=1
    msg= skip=
    if [ "$mm" = local ]; then
      if [ -z "$MAIN" ]; then
        msg="not in a git repo"
      elif [ -L "$D" ]; then
        msg="$D is a symlink"
      elif [ -L "$D/$SID" ]; then
        msg="$D/$SID is a symlink"
      elif [ -d "$D" ] && [ -f "$D/$SID" ]; then
        rm -f -- "$D/$SID" 2>"$e" || msg=$(head -1 "$e")
      else
        skip=1
      fi
    elif [ -z "${f[4]:-}" ]; then
      msg="Roster row for ${f[0]} needs the repo path as a fifth field."
    elif ! ms=$(herdr machine list --json 2>"$e"); then
      msg=$(head -1 "$e")
      msg=${msg:-herdr machine list failed.}
    elif ! target=$(jq -er --arg m "$mm" 'first(.[] | select(.label == $m or .id == $m) | .target)' <<<"$ms" 2>/dev/null); then
      msg="Unknown machine: $mm."
    else
      quote "${f[4]}"
      sshq "[ ! -L $Q/.stratum ] || { echo \"$Q/.stratum is a symlink\" >&2; exit 3; }; [ ! -L $Q/.stratum/autonomous ] || { echo \"$Q/.stratum/autonomous is a symlink\" >&2; exit 3; }; [ ! -L $Q/.stratum/autonomous/$SID ] || { echo \"$Q/.stratum/autonomous/$SID is a symlink\" >&2; exit 3; }; if [ -d $Q/.stratum/autonomous ] && [ -f $Q/.stratum/autonomous/$SID ]; then rm -f -- $Q/.stratum/autonomous/$SID; else echo skip; fi" </dev/null >"$t" || { rc=$?; msg=$(head -1 "$e"); msg=${msg:-exit $rc}; }
      [ -n "$msg" ] || [ "$(head -n 1 "$t")" != skip ] || skip=1
    fi
    if [ -n "$msg" ]; then
      printf 'autonomous off failed\t%s\t%s\n' "$mm" "$msg"
      bad=1
    elif [ -n "$skip" ]; then
      printf 'autonomous off skipped\t%s\tnot on for this session\n' "$mm"
    else
      printf 'autonomous off\t%s\n' "$mm"
    fi
  done < <(printf -- '-\tlocal\n'; [ -z "${roster+x}" ] || cat -- "$roster")
  exit "$bad"
  ;;
headless)
  top=$(git rev-parse --show-toplevel 2>/dev/null) && old=$(git rev-parse HEAD 2>/dev/null) || fail "Run headless inside a git repo with a commit."
  {
    printf '%s\n\n' "# Brief: $N (headless)" "## Task $id"
    cat -- "$task"
    printf '\n%s\n\n' '## Facts'
    printf '%s\n' "- Test command: \`$test\`" "- Model: ${model:-default}" '- Work in this folder. Leave the change uncommitted: never commit, never push.' '- Run the test command exactly as written, as one Bash call.' '- The goal needs the output of the test command to end in a line `PASS`.' '- You cannot ask questions. If you need a decision, stop and say in your last reply what is missing.'
  } >"$t"
  cd "$top"
  [ -z "$(git status --porcelain -- . ':(exclude).stratum/state.json')" ] || fail "Working tree is not clean."
  HP="/goal Condition, judged only on what this conversation shows after this /goal was set: a Bash call of exactly \`$test\` exits 0 and its output ends in a line \`PASS\`, and the change is left uncommitted. Start step, not part of the condition: read $t first and follow it."
  bound=540 # ponytail: fixed 540 s bound to stay under the Bash tool's 600 s cap, raise it if the cap moves
  turns=30 # ponytail: fixed 30-turn cap per headless run, raise it if quickstart section 5 measures goal runs that need more
  rc=0
  j=$(timeout -k 10 "$bound" claude -p "$HP" --output-format json --max-turns "$turns" -n "$N" ${model:+--model "$model"} --tools Read,Edit,Write,Glob,Grep,Bash \
    --allowedTools Read Edit Write Glob Grep "Bash($test)" \
    --disallowedTools "Bash(git push:*)" \
    --permission-mode dontAsk --permission-prompts none --strict-mcp-config) || rc=$?
  new=$(git rev-parse HEAD)
  [ "$old" = "$new" ] || fail "worker committed: $old -> $new"
  [ "$rc" != 124 ] && [ "$rc" != 137 ] || fail "timed out after $bound s"
  [ "$rc" = 0 ] || jq -e '.is_error == true or .subtype != "success"' <<<"$j" >/dev/null 2>&1 || fail "claude exited $rc"
  jq -e 'type == "object"' <<<"$j" >/dev/null 2>&1 || fail "claude gave no JSON result."
  printf 'headless\t%s\t%s\n' "$N" "$(jq -r '[.subtype, .num_turns, .total_cost_usd] | @tsv' <<<"$j")"
  echo 'result:'
  jq -r '.result // empty' <<<"$j"
  jq -e '.is_error != true and .subtype == "success"' <<<"$j" >/dev/null || exit 1
  ;;
esac
