#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
export GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$tmp"

lock="$root/scripts/st-lock.sh"
repo="$tmp/repo"
wt="$tmp/wt"
git init -q "$repo"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$repo" worktree add -q --detach "$wt"
held=$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)/stratum-test.lock
re='^lock: waited 1 s for test; held by pid [0-9]+ since [0-9TZ:-]+; ran nothing$'
held_wait() { local i=0; while [ ! -d "$held" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done; [ -d "$held" ]; }
cd "$repo" || exit 1

bash "$lock" -- sh -c 'touch "$1"; exit 7' sh "$tmp/free"; arc=$?
check "(a) free lock: command runs and exit 7 passes through" '[ "$arc" = 7 ] && [ -e "$tmp/free" ]'
check "(a) free lock: folder gone after" '[ "$arc" = 7 ] && [ ! -d "$held" ]'

bash "$lock" -- sh -c 'sleep 3; date +%s > "$1"' sh "$tmp/aend" & apid=$!
check "(b) held: lock folder exists within 5 s" 'held_wait'
(cd "$wt" && bash "$lock" -- date +%s > "$tmp/bdate" 2> "$tmp/berr"); brc=$?
wait "$apid"
check "(b) waiting run prints the holder pid once on stderr" '[ "$(grep -c "^lock: waiting for test (pid $apid)$" "$tmp/berr")" = 1 ]'
check "(b) waiting run runs after the holder ends" '[ "$brc" = 0 ] && [ "$(cat "$tmp/bdate")" -ge "$(cat "$tmp/aend")" ]'

bash "$lock" -- sleep 5 & apid=$!
held_wait
(cd "$wt" && bash "$lock" --timeout 1 -- touch "$tmp/ran" 2> "$tmp/cerr"); crc=$?
wait "$apid"
check "(c) timeout: exit 75, message matches, nothing ran" '[ "$crc" = 75 ] && grep -Eq "$re" "$tmp/cerr" && [ ! -e "$tmp/ran" ]'

sh -c 'exit 0' & dead=$!; wait "$dead"
rm -rf "$held"; mkdir "$held"; printf '%s\n' "$dead" > "$held/pid"; date -u +%Y-%m-%dT%H:%M:%SZ > "$held/since"
SECONDS=0; bash "$lock" -- touch "$tmp/stale"; drc=$?; dsec=$SECONDS
check "(d) stale lock: runs at once and the folder is gone after" '[ "$drc" = 0 ] && [ -e "$tmp/stale" ] && [ "$dsec" -lt 2 ] && [ ! -d "$held" ]'

rm -rf "$held"
(cd "$wt" && exec bash "$lock" -- sleep 5) & apid=$!
check "(e) held from a worktree: lock folder in the git common dir" 'held_wait'
wait "$apid"

bash "$lock" -- sleep 5 & apid=$!
held_wait; fheld=$?
SECONDS=0; (cd "$wt" && bash "$lock" --name codex-w1 -- touch "$tmp/w1"); frc=$?; fsec=$SECONDS
wait "$apid"
check "(f) --name codex-w1 runs while the test lock is held" '[ "$fheld" = 0 ] && [ "$frc" = 0 ] && [ -e "$tmp/w1" ] && [ "$fsec" -lt 2 ]'

mkdir "$tmp/nogit"
out=$(cd "$tmp/nogit" && bash "$lock" -- true 2>&1); grc=$?
check "(g) outside a git repo: message and exit 2" '[ "$grc" = 2 ] && [ "$out" = "lock: not in a git repo" ]'

bash "$lock" --timeout abc -- true > "$tmp/h1" 2>&1; h1=$?
bash "$lock" true > "$tmp/h2" 2>&1; h2=$?
check "(h) --timeout abc: usage line and exit 2" '[ "$h1" = 2 ] && grep -qi usage "$tmp/h1"'
check "(h) missing --: usage line and exit 2" '[ "$h2" = 2 ] && grep -qi usage "$tmp/h2"'

check "(i) no pgrep, flock, pkill or ps text in the script" '[ -f "$lock" ] && ! grep -Eq "(^|[^A-Za-z])(pgrep|flock|pkill|ps )" "$lock"'

rm -rf "$held"; mkdir "$held"; touch -t 202001010000 "$held"
SECONDS=0; bash "$lock" --timeout 3 -- touch "$tmp/nopid"; jrc=$?; jsec=$SECONDS
check "(j) empty lock folder (no pid) older than 10 s: runs at once and the folder is gone after" '[ "$jrc" = 0 ] && [ -e "$tmp/nopid" ] && [ "$jsec" -lt 2 ] && [ ! -d "$held" ]'

rm -rf "$held"; mkdir "$held"
bash "$lock" --timeout 1 -- touch "$tmp/j2ran" 2>/dev/null; j2rc=$?
check "(j2) fresh empty lock folder (an old-version owner before its pid write): exit 75, nothing ran, folder kept" '[ "$j2rc" = 75 ] && [ ! -e "$tmp/j2ran" ] && [ -d "$held" ]'
rm -rf "$held"

rm -rf "$held"; printf 'x\n' > "$held"; touch -t 202001010000 "$held"
bash "$lock" --timeout 1 -- touch "$tmp/kran" 2>/dev/null; krc=$?
check "(k) old regular file at the lock path: exit 75, nothing ran, file kept" '[ "$krc" = 75 ] && [ ! -e "$tmp/kran" ] && [ -f "$held" ] && [ "$(cat "$held")" = x ]'
rm -f "$held"

rm -rf "$held" "$held.reap"
for i in 1 2 3; do
  sh -c 'exit 0' & dead=$!; wait "$dead"
  rm -rf "$held"; mkdir "$held"; printf '%s\n' "$dead" > "$held/pid"; date -u +%Y-%m-%dT%H:%M:%SZ > "$held/since"
  for n in 1 2 3 4 5 6; do
    bash "$lock" --timeout 30 -- sh -c 'mkdir "$1/in" 2>/dev/null || echo overlap >> "$1/bad"; echo x >> "$1/runs"; sleep 0.3; rmdir "$1/in" 2>/dev/null' sh "$tmp" 2>/dev/null &
  done
  wait
done
check "(l) three rounds of 6 waiters on one dead lock: no overlap" '[ ! -e "$tmp/bad" ]'
check "(l) three rounds of 6 waiters on one dead lock: 18 runs" '[ "$(grep -c "" "$tmp/runs" 2>/dev/null)" = 18 ]'

rm -rf "$held" "$held.reap"
sh -c 'exit 0' & dead=$!; wait "$dead"
mkdir -p "$held/reap"; printf '%s\n' "$dead" > "$held/pid"; printf '%s\n' "$dead" > "$held/reap/pid"
SECONDS=0; bash "$lock" --timeout 5 -- touch "$tmp/guarded"; mrc=$?; msec=$SECONDS
check "(m) dead lock plus a guard of a dead waiter: runs at once, folder gone after" '[ "$mrc" = 0 ] && [ -e "$tmp/guarded" ] && [ "$msec" -lt 2 ] && [ ! -e "$held" ]'

rm -rf "$held" "$held.reap"
mkdir -p "$held/reap"; printf '%s\n' "$dead" > "$held/pid"; printf '%s\n' "$$" > "$held/reap/pid"
bash "$lock" --timeout 1 -- touch "$tmp/nran" 2>/dev/null; nrc=$?
check "(n) dead lock while a live waiter holds the guard: exit 75, nothing ran, lock and guard kept" '[ "$nrc" = 75 ] && [ ! -e "$tmp/nran" ] && [ -d "$held" ] && [ -d "$held/reap" ]'

ovl='mkdir "$1/in" 2>/dev/null || echo overlap >> "$1/$2bad"; echo x >> "$1/$2runs"; sleep 3; rmdir "$1/in" 2>/dev/null'
stub() { mkdir -p "$tmp/$1"; printf '#!/bin/sh\n%s\nexec "%s" "$@"\n' "$3" "$(command -v "$2")" > "$tmp/$1/$2"; chmod +x "$tmp/$1/$2"; }
upto() { local i=0; while [ ! -e "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done; }

rm -rf "$held" "$held.reap"; mkdir "$held"; printf '%s\n' "$dead" > "$held/pid"
stub rbin rm "if [ \"\$*\" = \"-rf $held\" ] && [ ! -e \"$tmp/rmslept\" ]; then touch \"$tmp/rmslept\"; sleep 2; fi"
PATH="$tmp/rbin:$PATH" bash "$lock" --timeout 30 -- sh -c "$ovl" sh "$tmp" p 2>/dev/null & pa=$!
upto "$tmp/rmslept"
for g in "$held.reap" "$held/reap"; do [ -e "$g" ] && touch -t 202001010000 "$g"; done
bash "$lock" --timeout 30 -- sh -c "$ovl" sh "$tmp" p 2>/dev/null & pb=$!
wait "$pa" "$pb"
check "(p) reaper paused before it removes a dead lock: no overlap, 2 runs" '[ -e "$tmp/rmslept" ] && [ ! -e "$tmp/pbad" ] && [ "$(grep -c "" "$tmp/pruns" 2>/dev/null)" = 2 ]'
rm -rf "$held" "$held.reap"

stub mbin mv "[ -e \"$tmp/mvslept\" ] || { touch \"$tmp/mvslept\"; sleep 2; }"
PATH="$tmp/mbin:$PATH" bash "$lock" --timeout 30 -- sh -c "$ovl" sh "$tmp" q 2>/dev/null & qa=$!
upto "$tmp/mvslept"
bash "$lock" --timeout 30 -- sh -c "$ovl" sh "$tmp" q 2>/dev/null & qb=$!
wait "$qa" "$qb"
check "(q) owner paused while it takes the lock: no overlap, 2 runs" '[ -e "$tmp/mvslept" ] && [ ! -e "$tmp/qbad" ] && [ "$(grep -c "" "$tmp/qruns" 2>/dev/null)" = 2 ]'
rm -rf "$held" "$held.reap"

mkdir "$held"; printf '%s\n' "$dead" > "$held/pid"
sleep 30 & live=$!
stub sbin mv "if [ \"\$2\" = \"$held/reap\" ] && [ ! -e \"$tmp/swapped\" ]; then touch \"$tmp/swapped\"; \"$(command -v rm)\" -rf \"$held\"; mkdir \"$held\"; echo $live > \"$held/pid\"; fi"
PATH="$tmp/sbin:$PATH" bash "$lock" --timeout 10 -- touch "$tmp/rran" 2>/dev/null & ra=$!
upto "$tmp/swapped"; sleep 1.5
kill "$live"; wait "$live" 2>/dev/null
wait "$ra"; rrc=$?
check "(r) a live owner takes the lock while a waiter takes its guard, then dies: the waiter runs" '[ -e "$tmp/swapped" ] && [ "$rrc" = 0 ] && [ -e "$tmp/rran" ]'
rm -rf "$held" "$held.reap"

stub pbin mv "if [ \"\$2\" = \"$held\" ] && [ ! -e \"$tmp/samepid\" ]; then touch \"$tmp/samepid\"; mkdir \"$held\"; echo \$PPID > \"$held/pid\"; fi"
PATH="$tmp/pbin:$PATH" bash "$lock" --timeout 1 -- touch "$tmp/sran" 2>/dev/null; src=$?
check "(s) lock taken under the same pid number (another container) just before the rename: exit 75, nothing ran, lock kept" '[ -e "$tmp/samepid" ] && [ "$src" = 75 ] && [ ! -e "$tmp/sran" ] && [ -d "$held" ]'
rm -rf "$held"
exit $fail
