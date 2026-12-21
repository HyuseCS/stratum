#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   [$mode] $1"; else echo "FAIL [$mode] $1"; fail=1; fi; }
export GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp"

lock="$root/scripts/st-lock.sh"
repo="$tmp/repo"
wt="$tmp/wt"
git init -q "$repo"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$repo" worktree add -q --detach "$wt"
gd=$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)
held="$gd/stratum-test.flock"
dl="$gd/stratum-test.lock"
re='^lock: waited [12] s for test; held by pid [0-9]+ since [0-9TZ:-]+; ran nothing$'
upto() { local i=0; while [ ! -e "$1" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done; [ -e "$1" ]; }
fb="$tmp/fb"; mkdir "$fb"
for c in bash sh git cat date sleep find mkdir rmdir rm touch; do ln -s "$(command -v "$c")" "$fb/$c"; done
cd "$repo" || exit 1

mode=both
check "(i) no pgrep, pkill or ps text in the script" '[ -f "$lock" ] && ! grep -Eq "(^|[^A-Za-z])(pgrep|pkill|ps )" "$lock"'
check "(i) fallback PATH hides flock" '! PATH="$fb" command -v flock >/dev/null'
mkdir "$tmp/sf"
printf '#!/bin/sh\necho "$*" >> %s\ncase " $* " in *" -n "*) exit 1 ;; esac\nexit 75\n' "$tmp/sf/log" > "$tmp/sf/flock"; chmod +x "$tmp/sf/flock"
PATH="$tmp/sf:$PATH" "$BASH" "$lock" -- touch "$tmp/wran" 2> "$tmp/werr"; wrc=$?
check "(w) default wait: a stub flock that never frees the lock gets -w 540, exit 75, the \`lock: waited 540 s\` line, nothing ran" '[ "$wrc" = 75 ] && grep -q -- "-w 540 9" "$tmp/sf/log" && grep -q "^lock: waited 540 s for test;" "$tmp/werr" && [ ! -e "$tmp/wran" ]'
check "(w) the ponytail line names the 27 min wait past the deadline" 'grep -q "ponytail: .*27 min" "$lock"'

modes=fallback; command -v flock >/dev/null && modes="flock fallback"
for mode in $modes; do
  if [ $mode = flock ]; then R=("$BASH" "$lock"); else R=(env "PATH=$fb" "$BASH" "$lock"); fi
  d="$tmp/$mode"; mkdir "$d"
  rm -rf "$held" "$dl"

  "${R[@]}" -- sh -c 'touch "$1"; exit 7' sh "$d/free"; arc=$?
  check "(a) free lock: command runs and exit 7 passes through" '[ "$arc" = 7 ] && [ -e "$d/free" ]'
  check "(a) no lock folder left" '[ ! -e "$dl" ]'
  "${R[@]}" -- sh -c 'touch "$1"; exit 75' sh "$d/own75" 2> "$d/own75err"; orc=$?
  check "(a2) a command that runs and exits 75: exit 75 passes through, no lock diagnostic" '[ "$orc" = 75 ] && [ -e "$d/own75" ] && ! grep -q "^lock: waited .*ran nothing$" "$d/own75err"'
  "${R[@]}" -- sh -c 'echo "lock: waited for cache, continuing" >&2; exit 75' 2> "$d/near75err"; nrc=$?
  check "(a2) near-match: a command that prints \`lock: waited for cache, continuing\` and exits 75: exit 75 passes through, and no stderr line is the full lock diagnostic" '[ "$nrc" = 75 ] && grep -qxF "lock: waited for cache, continuing" "$d/near75err" && ! grep -q "^lock: waited .*ran nothing$" "$d/near75err"'

  "${R[@]}" -- sh -c 'touch "$1"; sleep 3; date +%s > "$2"' sh "$d/bin" "$d/aend" & apid=$!
  check "(b) holder started" 'upto "$d/bin"'
  (cd "$wt" && "${R[@]}" -- date +%s > "$d/bdate" 2> "$d/berr"); brc=$?
  wait "$apid"
  check "(b) waiting run prints the holder pid once on stderr" '[ "$(grep -c "^lock: waiting for test (pid $apid)$" "$d/berr")" = 1 ]'
  check "(b) waiting run runs after the holder ends" '[ "$brc" = 0 ] && [ "$(cat "$d/bdate")" -ge "$(cat "$d/aend")" ]'

  "${R[@]}" -- sh -c 'touch "$1"; sleep 5' sh "$d/cin" & apid=$!
  upto "$d/cin"
  SECONDS=0; (cd "$wt" && "${R[@]}" --timeout 2 -- touch "$d/ran" 2> "$d/cerr"); crc=$?; csec=$SECONDS
  wait "$apid"
  check "(c) timeout: exit 75, message matches, nothing ran" '[ "$crc" = 75 ] && grep -Eq "${re/\[12\]/2}" "$d/cerr" && [ ! -e "$d/ran" ]'
  check "(c) one deadline: --timeout 2 ends in 2 to 3 s" '[ "$csec" -ge 2 ] && [ "$csec" -le 3 ]'

  sh -c 'exit 0' & dead=$!; wait "$dead"
  if [ $mode = flock ]; then
    printf '%s 2020-01-01T00:00:00Z\n' "$dead" > "$held"
  else
    mkdir "$dl"; printf '%s\n' "$dead" > "$dl/pid"; date -u +%Y-%m-%dT%H:%M:%SZ > "$dl/since"
  fi
  SECONDS=0; "${R[@]}" -- touch "$d/stale"; drc=$?; dsec=$SECONDS
  check "(d) stale lock: runs at once, no folder left" '[ "$drc" = 0 ] && [ -e "$d/stale" ] && [ "$dsec" -lt 2 ] && [ ! -e "$dl" ]'

  (cd "$wt" && exec "${R[@]}" -- sh -c 'touch "$1"; sleep 2' sh "$d/ein") & apid=$!
  upto "$d/ein"
  if [ $mode = flock ]; then
    check "(e) held from a worktree: the lock file is in the git common dir" '[ -f "$held" ] && [ ! -L "$held" ]'
  else
    check "(e) held from a worktree: the lock folder is in the git common dir" '[ -d "$dl" ] && [ -s "$dl/pid" ]'
  fi
  wait "$apid"

  "${R[@]}" -- sh -c 'touch "$1"; sleep 5' sh "$d/fin" & apid=$!
  upto "$d/fin"; fheld=$?
  SECONDS=0; (cd "$wt" && "${R[@]}" --name codex-w1 -- touch "$d/w1"); frc=$?; fsec=$SECONDS
  wait "$apid"
  check "(f) --name codex-w1 runs while the test lock is held" '[ "$fheld" = 0 ] && [ "$frc" = 0 ] && [ -e "$d/w1" ] && [ "$fsec" -lt 2 ]'

  mkdir "$d/nogit"
  out=$(cd "$d/nogit" && "${R[@]}" -- true 2>&1); grc=$?
  check "(g) outside a git repo: message and exit 2" '[ "$grc" = 2 ] && [ "$out" = "lock: not in a git repo" ]'

  "${R[@]}" --timeout abc -- true > "$d/h1" 2>&1; h1=$?
  "${R[@]}" true > "$d/h2" 2>&1; h2=$?
  check "(h) --timeout abc: usage line and exit 2" '[ "$h1" = 2 ] && grep -qi usage "$d/h1"'
  check "(h) missing --: usage line and exit 2" '[ "$h2" = 2 ] && grep -qi usage "$d/h2"'

  for p in "$held" "$dl"; do
    rm -rf "$held" "$dl" "$d/tgt"; mkdir "$d/tgt"; printf '%s\n' "$dead" > "$d/tgt/pid"; printf 'keep\n' > "$d/tgt/other"
    ln -s "$d/tgt" "$p"
    "${R[@]}" --timeout 1 -- touch "$d/vran" 2> "$d/verr"; vrc=$?
    check "(v) H1: symlink to a folder at ${p##*/}: exit 2 with a lock: line, nothing ran, target kept" '[ "$vrc" = 2 ] && grep -q "^lock: " "$d/verr" && [ ! -e "$d/vran" ] && [ -e "$d/tgt/pid" ] && [ -e "$d/tgt/other" ]'
    rm -f "$p" "$d/vran"
    ln -s "$d/nothere" "$p"
    "${R[@]}" --timeout 1 -- touch "$d/vran" 2>/dev/null; vrc=$?
    check "(v) H2: dangling symlink at ${p##*/}: exit 2, nothing ran, target not made" '[ "$vrc" = 2 ] && [ ! -e "$d/vran" ] && [ ! -e "$d/nothere" ]'
    rm -f "$p" "$d/vran"
  done
  rm -rf "$held" "$dl"
done

mode=fallback
mkdir "$dl"; touch -t 202001010000 "$dl"
SECONDS=0; env "PATH=$fb" "$BASH" "$lock" --timeout 3 -- touch "$tmp/nopid"; jrc=$?; jsec=$SECONDS
check "(j) empty lock folder older than 1 min: runs at once and the folder is gone after" '[ "$jrc" = 0 ] && [ -e "$tmp/nopid" ] && [ "$jsec" -lt 2 ] && [ ! -e "$dl" ]'

mkdir "$dl"
env "PATH=$fb" "$BASH" "$lock" --timeout 1 -- touch "$tmp/j2ran" 2>/dev/null; j2rc=$?
check "(j2) fresh empty lock folder: exit 75, nothing ran, folder kept" '[ "$j2rc" = 75 ] && [ ! -e "$tmp/j2ran" ] && [ -d "$dl" ]'
rm -rf "$dl"

printf 'x\n' > "$dl"; touch -t 202001010000 "$dl"
env "PATH=$fb" "$BASH" "$lock" --timeout 1 -- touch "$tmp/kran" 2>/dev/null; krc=$?
check "(k) old regular file at the folder path: exit 75, nothing ran, file kept" '[ "$krc" = 75 ] && [ ! -e "$tmp/kran" ] && [ "$(cat "$dl")" = x ]'
rm -f "$dl"

if command -v timeout >/dev/null; then
  rm -rf "$held"; mkfifo "$held"
  timeout 10 env "PATH=$fb" "$BASH" "$lock" --timeout 1 -- touch "$tmp/fbfifo" 2> "$tmp/fbfifoerr"; xfrc=$?
  check "(x) R6: a FIFO at the flock path with no flock installed: exit 2 with a lock: line, nothing ran" '[ "$xfrc" = 2 ] && grep -q "^lock: " "$tmp/fbfifoerr" && [ ! -e "$tmp/fbfifo" ]'
  rm -f "$held"; mkdir "$held"
  timeout 10 env "PATH=$fb" "$BASH" "$lock" --timeout 1 -- touch "$tmp/fbdir" 2>/dev/null; xdrc=$?
  check "(x) R6: a folder at the flock path with no flock installed: exit 2, nothing ran" '[ "$xdrc" = 2 ] && [ ! -e "$tmp/fbdir" ]'
  rm -rf "$held" "$dl"
else
  echo "skip [fallback] (x) R6: no timeout command to bound the FIFO cases"
fi

command -v flock >/dev/null || exit $fail
mode=flock
rm -rf "$held"
printf 'x\n' > "$held"
bash "$lock" --timeout 1 -- touch "$tmp/kfran"; kfrc=$?
check "(k) old file at the lock path is the lock file: runs, the file stays" '[ "$kfrc" = 0 ] && [ -e "$tmp/kfran" ] && [ -f "$held" ]'

mkdir "$dl"
SECONDS=0; bash "$lock" --timeout 2 -- touch "$tmp/oldran" 2>/dev/null; orc=$?; osec=$SECONDS
check "(o) R5 H1: a stale folder of the released version at stratum-test.lock: the flock run runs at once and leaves the folder" '[ "$orc" = 0 ] && [ -e "$tmp/oldran" ] && [ "$osec" -lt 2 ] && [ -d "$dl" ]'
rm -rf "$dl"

rm -f "$held"; mkfifo "$held"
timeout 10 bash "$lock" --timeout 1 -- touch "$tmp/fifo" 2> "$tmp/fifoerr"; frc=$?
check "(x) R5 H2: a FIFO at the flock path: exit 2 with a lock: line, nothing ran" '[ "$frc" = 2 ] && grep -q "^lock: " "$tmp/fifoerr" && [ ! -e "$tmp/fifo" ]'
rm -f "$held"; mkdir "$held"
timeout 10 bash "$lock" --timeout 1 -- touch "$tmp/fdir" 2>/dev/null; fdrc=$?
check "(x) R5 H2: a folder at the flock path: exit 2, nothing ran" '[ "$fdrc" = 2 ] && [ ! -e "$tmp/fdir" ]'
rm -rf "$held"

for i in 1 2 3; do
  for n in 1 2 3 4 5 6; do
    bash "$lock" --timeout 30 -- sh -c 'mkdir "$1/in" 2>/dev/null || echo overlap >> "$1/bad"; echo x >> "$1/runs"; sleep 0.3; rmdir "$1/in" 2>/dev/null' sh "$tmp" 2>/dev/null &
  done
  wait
done
check "(l) three rounds of 6 waiters at once: no overlap" '[ ! -e "$tmp/bad" ]'
check "(l) three rounds of 6 waiters at once: 18 runs" '[ "$(grep -c "" "$tmp/runs" 2>/dev/null)" = 18 ]'

bash "$lock" --timeout 5 -- sh -c 'echo $$ > "$1"; exec sleep 30' sh "$tmp/tpid" & tpid=$!
i=0; while [ ! -s "$tmp/tpid" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done
kill -9 "$tpid"; wait "$tpid" 2>/dev/null
bash "$lock" --timeout 1 -- touch "$tmp/tran1" 2>/dev/null; trc1=$?
kill "$(cat "$tmp/tpid")" 2>/dev/null; sleep 0.2
SECONDS=0; env "PATH=$fb" "$BASH" "$lock" --timeout 3 -- touch "$tmp/tfb" 2>/dev/null; tfrc=$?; tfsec=$SECONDS
SECONDS=0; bash "$lock" --timeout 5 -- touch "$tmp/tran"; trc=$?; tsec=$SECONDS
check "(t) wrapper killed with SIGKILL: its command still holds the lock" '[ "$trc1" = 75 ] && [ ! -e "$tmp/tran1" ]'
check "(t) H5: after a killed flock wrapper, a caller without flock runs at once" '[ "$tfrc" = 0 ] && [ -e "$tmp/tfb" ] && [ "$tfsec" -lt 2 ]'
check "(t) once that command ends, the next flock run starts at once" '[ "$trc" = 0 ] && [ -e "$tmp/tran" ] && [ "$tsec" -lt 2 ]'

bash "$lock" -- sh -c 'touch "$1"; sleep 1; sleep 3 > /dev/null 2>&1 &' sh "$tmp/uin" & upid=$!
upto "$tmp/uin"
SECONDS=0; bash "$lock" --timeout 10 -- touch "$tmp/uq" 2>/dev/null & uqpid=$!
wait "$upid"
bash "$lock" --timeout 1 -- touch "$tmp/ulate" 2>/dev/null; ulrc=$?
wait "$uqpid"; uqrc=$?; uqsec=$SECONDS
check "(u) H3: while a background child of the command lives, a later run waits too (exit 75)" '[ "$ulrc" = 75 ] && [ ! -e "$tmp/ulate" ]'
check "(u) H3, H4: the queued run runs once the child ends, inside its one deadline" '[ "$uqrc" = 0 ] && [ -e "$tmp/uq" ] && [ "$uqsec" -ge 3 ] && [ "$uqsec" -le 6 ]'
exit $fail
