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
held=$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)/stratum-test.lock
re='^lock: waited 1 s for test; held by pid [0-9]+ since [0-9TZ:-]+; ran nothing$'
held_wait() { local i=0; while [ ! -s "$held" ] && [ ! -s "$held/pid" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done; [ -s "$held" ] || [ -s "$held/pid" ]; }
fb="$tmp/fb"; mkdir "$fb"
for c in bash sh git cat date sleep find mkdir rmdir rm touch; do ln -s "$(command -v "$c")" "$fb/$c"; done
cd "$repo" || exit 1

mode=both
check "(i) no pgrep, pkill or ps text in the script" '[ -f "$lock" ] && ! grep -Eq "(^|[^A-Za-z])(pgrep|pkill|ps )" "$lock"'
check "(i) fallback PATH hides flock" '! PATH="$fb" command -v flock >/dev/null'

modes=fallback; command -v flock >/dev/null && modes="flock fallback"
for mode in $modes; do
  if [ $mode = flock ]; then R=("$BASH" "$lock"); else R=(env "PATH=$fb" "$BASH" "$lock"); fi
  d="$tmp/$mode"; mkdir "$d"
  rm -rf "$held" "${held%test.lock}codex-w1.lock"

  "${R[@]}" -- sh -c 'touch "$1"; exit 7' sh "$d/free"; arc=$?
  check "(a) free lock: command runs and exit 7 passes through" '[ "$arc" = 7 ] && [ -e "$d/free" ]'
  check "(a) free lock: no folder left" '[ "$arc" = 7 ] && [ ! -d "$held" ]'

  rm -rf "$held"
  "${R[@]}" -- sh -c 'sleep 3; date +%s > "$1"' sh "$d/aend" & apid=$!
  check "(b) held: lock exists with its pid within 5 s" 'held_wait'
  (cd "$wt" && "${R[@]}" -- date +%s > "$d/bdate" 2> "$d/berr"); brc=$?
  wait "$apid"
  check "(b) waiting run prints the holder pid once on stderr" '[ "$(grep -c "^lock: waiting for test (pid $apid)$" "$d/berr")" = 1 ]'
  check "(b) waiting run runs after the holder ends" '[ "$brc" = 0 ] && [ "$(cat "$d/bdate")" -ge "$(cat "$d/aend")" ]'

  rm -rf "$held"
  "${R[@]}" -- sleep 5 & apid=$!
  held_wait
  (cd "$wt" && "${R[@]}" --timeout 1 -- touch "$d/ran" 2> "$d/cerr"); crc=$?
  wait "$apid"
  check "(c) timeout: exit 75, message matches, nothing ran" '[ "$crc" = 75 ] && grep -Eq "$re" "$d/cerr" && [ ! -e "$d/ran" ]'

  sh -c 'exit 0' & dead=$!; wait "$dead"
  rm -rf "$held"; mkdir "$held"; printf '%s\n' "$dead" > "$held/pid"; date -u +%Y-%m-%dT%H:%M:%SZ > "$held/since"
  SECONDS=0; "${R[@]}" -- touch "$d/stale"; drc=$?; dsec=$SECONDS
  check "(d) stale lock folder: runs at once and the folder is gone after" '[ "$drc" = 0 ] && [ -e "$d/stale" ] && [ "$dsec" -lt 2 ] && [ ! -d "$held" ]'

  rm -rf "$held"
  (cd "$wt" && exec "${R[@]}" -- sleep 5) & apid=$!
  check "(e) held from a worktree: lock in the git common dir" 'held_wait'
  if [ $mode = flock ]; then check "(e) flock: the lock is a file" '[ -f "$held" ]'; fi
  wait "$apid"

  rm -rf "$held"
  "${R[@]}" -- sleep 5 & apid=$!
  held_wait; fheld=$?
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

  rm -rf "$held"; mkdir "$held"; touch -t 202001010000 "$held"
  SECONDS=0; "${R[@]}" --timeout 3 -- touch "$d/nopid"; jrc=$?; jsec=$SECONDS
  check "(j) empty lock folder older than 1 min: runs at once and the folder is gone after" '[ "$jrc" = 0 ] && [ -e "$d/nopid" ] && [ "$jsec" -lt 2 ] && [ ! -d "$held" ]'

  rm -rf "$held"; mkdir "$held"
  "${R[@]}" --timeout 1 -- touch "$d/j2ran" 2>/dev/null; j2rc=$?
  check "(j2) fresh empty lock folder: exit 75, nothing ran, folder kept" '[ "$j2rc" = 75 ] && [ ! -e "$d/j2ran" ] && [ -d "$held" ]'

  rm -rf "$held"; printf 'x\n' > "$held"; touch -t 202001010000 "$held"
  "${R[@]}" --timeout 1 -- touch "$d/kran" 2>/dev/null; krc=$?
  if [ $mode = flock ]; then
    check "(k) old file at the lock path is the lock file: runs" '[ "$krc" = 0 ] && [ -e "$d/kran" ]'
  else
    check "(k) old regular file at the lock path: exit 75, nothing ran, file kept" '[ "$krc" = 75 ] && [ ! -e "$d/kran" ] && [ "$(cat "$held")" = x ]'
  fi
  rm -rf "$held"

  "${R[@]}" -- true
  check "(a) a used lock leaves nothing at the lock path" '[ ! -e "$held" ]'
done

command -v flock >/dev/null || exit $fail
mode=flock
rm -rf "$held"; printf '1 2020-01-01T00:00:00Z\n' > "$held"
for i in 1 2 3; do
  for n in 1 2 3 4 5 6; do
    bash "$lock" --timeout 30 -- sh -c 'mkdir "$1/in" 2>/dev/null || echo overlap >> "$1/bad"; echo x >> "$1/runs"; sleep 0.3; rmdir "$1/in" 2>/dev/null' sh "$tmp" 2>/dev/null &
  done
  wait
done
check "(l) three rounds of 6 waiters at once: no overlap" '[ ! -e "$tmp/bad" ]'
check "(l) three rounds of 6 waiters at once: 18 runs" '[ "$(grep -c "" "$tmp/runs" 2>/dev/null)" = 18 ]'

rm -f "$held"
bash "$lock" --timeout 5 -- sh -c 'echo $$ > "$1"; exec sleep 30' sh "$tmp/tpid" & tpid=$!
i=0; while [ ! -s "$tmp/tpid" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done
kill -9 "$tpid"; wait "$tpid" 2>/dev/null
bash "$lock" --timeout 1 -- touch "$tmp/tran1" 2>/dev/null; trc1=$?
kill "$(cat "$tmp/tpid")" 2>/dev/null; sleep 0.2
SECONDS=0; bash "$lock" --timeout 5 -- touch "$tmp/tran"; trc=$?; tsec=$SECONDS
check "(t) wrapper killed with SIGKILL: its command still holds the lock" '[ "$trc1" = 75 ] && [ ! -e "$tmp/tran1" ]'
check "(t) once that command ends, the next run starts at once" '[ "$trc" = 0 ] && [ -e "$tmp/tran" ] && [ "$tsec" -lt 2 ]'

bash "$lock" -- sh -c 'sleep 5 > /dev/null 2>&1 & echo $! > "$1"' sh "$tmp/upid"
SECONDS=0; bash "$lock" --timeout 3 -- touch "$tmp/uran"; urc=$?; usec=$SECONDS
kill "$(cat "$tmp/upid")" 2>/dev/null
check "(u) a background child of the command does not hold the lock" '[ "$urc" = 0 ] && [ -e "$tmp/uran" ] && [ "$usec" -lt 2 ]'

rm -rf "$held"; printf 'keep\n' > "$tmp/target"; ln -s "$tmp/target" "$held"
bash "$lock" --timeout 1 -- touch "$tmp/vran" 2>/dev/null; vrc=$?
check "(v) a symlink at the lock path: exit 2, nothing ran, its target kept" '[ "$vrc" = 2 ] && [ ! -e "$tmp/vran" ] && [ "$(cat "$tmp/target")" = keep ]'
rm -rf "$held"
exit $fail
